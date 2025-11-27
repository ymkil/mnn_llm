#include <jni.h>
#include <string>
#include <android/log.h>
#include <unordered_map>
#include <mutex>
#include <memory>
#include <vector>
#include <thread>

// Include from Bridge
#include "llm_session.h"
#include "nlohmann/json.hpp"

#define TAG "MnnLlmNative"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, TAG, __VA_ARGS__)
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, TAG, __VA_ARGS__)

using json = nlohmann::json;
using namespace mls;

// --- Manager ---
class LlmManager {
public:
    static LlmManager& getInstance() {
        static LlmManager instance;
        return instance;
    }

    int createInstance(const std::string& modelPath, const std::string& configJsonStr) {
        std::lock_guard<std::mutex> lock(mutex_);
        int id = nextId_++;
        
        json config;
        json extra_config;
        
        try {
            // Parse JSON config string
            json configJson = json::parse(configJsonStr.empty() ? "{}" : configJsonStr);
            
            // Extract config parameters
            if (configJson.contains("max_new_tokens")) {
                config["max_new_tokens"] = configJson["max_new_tokens"].get<int>();
            } else {
                config["max_new_tokens"] = 512; // default
            }
            
            if (configJson.contains("system_prompt") && !configJson["system_prompt"].is_null()) {
                config["system_prompt"] = configJson["system_prompt"].get<std::string>();
            }
            
            if (configJson.contains("use_template")) {
                config["use_template"] = configJson["use_template"].get<bool>();
            }
            
            // Optional config parameters - only set if user explicitly provides them
            if (configJson.contains("thread_num")) {
                config["thread_num"] = configJson["thread_num"].get<int>();
            }
            
            if (configJson.contains("precision") && !configJson["precision"].is_null()) {
                config["precision"] = configJson["precision"].get<std::string>();
            }
            
            if (configJson.contains("temperature")) {
                config["temperature"] = configJson["temperature"].get<double>();
            }
            
            if (configJson.contains("top_p")) {
                config["topP"] = configJson["top_p"].get<double>();
            }
            
            if (configJson.contains("top_k")) {
                config["topK"] = configJson["top_k"].get<int>();
            }
            
            if (configJson.contains("penalty")) {
                config["penalty"] = configJson["penalty"].get<double>();
            }
            
            if (configJson.contains("min_p")) {
                config["minP"] = configJson["min_p"].get<double>();
            }
            
            if (configJson.contains("sampler_type") && !configJson["sampler_type"].is_null()) {
                config["sampler_type"] = configJson["sampler_type"].get<std::string>();
            }
            
            if (configJson.contains("mixed_samplers")) {
                config["mixedSamplers"] = configJson["mixed_samplers"];
            }
            
            if (configJson.contains("assistant_prompt_template") && !configJson["assistant_prompt_template"].is_null()) {
                config["assistant_prompt_template"] = configJson["assistant_prompt_template"].get<std::string>();
            }
            
            // Extract extra_config parameters
            if (configJson.contains("mmap_dir") && !configJson["mmap_dir"].is_null()) {
                extra_config["mmap_dir"] = configJson["mmap_dir"].get<std::string>();
            } else {
                extra_config["mmap_dir"] = ""; // default empty
            }
            
            std::vector<std::string> history;
            
            auto session = std::make_shared<LlmSession>(modelPath, config, extra_config, history);
            session->Load();
            
            // CRITICAL FIX: Ensure sampler is properly configured after Load()
            // If model's config.json doesn't have sampler_type, set it now
            json post_load_config;
            if (!config.contains("sampler_type") || config["sampler_type"].is_null() || config["sampler_type"].get<std::string>().empty()) {
                post_load_config["sampler_type"] = "mixed";
                post_load_config["temperature"] = config.contains("temperature") ? config["temperature"].get<double>() : 0.6;
                post_load_config["topP"] = config.contains("topP") ? config["topP"].get<double>() : 0.95;
                post_load_config["topK"] = config.contains("topK") ? config["topK"].get<int>() : 20;
                post_load_config["mixedSamplers"] = json::array({"topK", "topP", "temperature"});
                
                session->updateConfig(post_load_config.dump());
                LOGI("Applied default sampler config for instance %d", id);
            }
            
            instances_[id] = session;
            LOGI("Created instance %d for %s", id, modelPath.c_str());
            return id;
        } catch (const json::exception& e) {
            LOGE("Failed to parse config JSON: %s", e.what());
            return -1;
        } catch (const std::exception& e) {
            LOGE("Failed to create instance: %s", e.what());
            return -1;
        }
    }

    void releaseInstance(int id) {
        std::lock_guard<std::mutex> lock(mutex_);
        instances_.erase(id);
    }

    std::shared_ptr<LlmSession> getInstance(int id) {
        std::lock_guard<std::mutex> lock(mutex_);
        auto it = instances_.find(id);
        return (it != instances_.end()) ? it->second : nullptr;
    }

private:
    LlmManager() {}
    int nextId_ = 1;
    std::unordered_map<int, std::shared_ptr<LlmSession>> instances_;
    std::mutex mutex_;
};

// --- JNI ---
JavaVM* g_jvm = nullptr;
jobject g_plugin_obj = nullptr; 
jmethodID g_on_stream_method = nullptr;

extern "C" JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM* vm, void* reserved) {
    g_jvm = vm;
    return JNI_VERSION_1_6;
}

extern "C" JNIEXPORT void JNICALL
Java_com_alibaba_mnn_mnn_1llm_MnnLlmPlugin_nativeInit(JNIEnv* env, jobject thiz) {
    if (g_plugin_obj == nullptr) {
        g_plugin_obj = env->NewGlobalRef(thiz);
        jclass clazz = env->GetObjectClass(thiz);
        g_on_stream_method = env->GetMethodID(clazz, "onNativeStream", "(ILjava/lang/String;)V");
    }
}

void sendStreamChunk(int instanceId, const std::string& chunkStr) {
    if (g_jvm == nullptr || g_plugin_obj == nullptr) return;
    JNIEnv* env;
    bool attached = false;
    if (g_jvm->GetEnv((void**)&env, JNI_VERSION_1_6) == JNI_EDETACHED) {
        g_jvm->AttachCurrentThread(&env, NULL);
        attached = true;
    }
    
    jstring chunk = env->NewStringUTF(chunkStr.c_str());
    env->CallVoidMethod(g_plugin_obj, g_on_stream_method, instanceId, chunk);
    env->DeleteLocalRef(chunk);
    
    if (attached) g_jvm->DetachCurrentThread();
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_alibaba_mnn_mnn_1llm_MnnLlmPlugin_nativeCreateInstance(JNIEnv* env, jobject thiz, jstring model_path, jstring config_json) {
    const char* path = env->GetStringUTFChars(model_path, nullptr);
    const char* configStr = env->GetStringUTFChars(config_json, nullptr);
    
    int id = LlmManager::getInstance().createInstance(path, configStr ? configStr : "");
    
    env->ReleaseStringUTFChars(model_path, path);
    env->ReleaseStringUTFChars(config_json, configStr);
    
    return env->NewStringUTF(std::to_string(id).c_str());
}

extern "C" JNIEXPORT void JNICALL
Java_com_alibaba_mnn_mnn_1llm_MnnLlmPlugin_nativeReleaseInstance(JNIEnv* env, jobject thiz, jstring instance_id) {
    const char* idStr = env->GetStringUTFChars(instance_id, nullptr);
    LlmManager::getInstance().releaseInstance(std::stoi(idStr));
    env->ReleaseStringUTFChars(instance_id, idStr);
}

extern "C" JNIEXPORT void JNICALL
Java_com_alibaba_mnn_mnn_1llm_MnnLlmPlugin_nativeChat(JNIEnv* env, jobject thiz, jstring instance_id, jstring input) {
    const char* idStr = env->GetStringUTFChars(instance_id, nullptr);
    const char* inputStr = env->GetStringUTFChars(input, nullptr);
    int id = std::stoi(idStr);
    std::string query = inputStr;
    
    auto session = LlmManager::getInstance().getInstance(id);
    if (session) {
        std::thread([session, id, query]() {
            session->Response(query, [id](const std::string& res, bool is_eop) {
                sendStreamChunk(id, res);
                if (is_eop) {
                    sendStreamChunk(id, "<EOS>");
                }
                return true;
            });
        }).detach();
    }
    env->ReleaseStringUTFChars(instance_id, idStr);
    env->ReleaseStringUTFChars(input, inputStr);
}

