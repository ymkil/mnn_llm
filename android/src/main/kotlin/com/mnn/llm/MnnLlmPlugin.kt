package com.mnn.llm

import android.os.Handler
import android.os.Looper
import androidx.annotation.NonNull
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import org.json.JSONObject
import java.util.concurrent.ConcurrentHashMap

/**
 * MNN LLM Flutter Plugin
 * Provides LLM capabilities via MNN framework
 */
class MnnLlmPlugin: FlutterPlugin, MethodCallHandler, EventChannel.StreamHandler {
    private lateinit var channel: MethodChannel
    private lateinit var eventChannel: EventChannel
    
    private val llmSessions = ConcurrentHashMap<String, LlmSession>()
    private val streamSinks = ConcurrentHashMap<String, EventChannel.EventSink>()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var nextId = 1
    
    override fun onAttachedToEngine(@NonNull flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, "mnn_llm")
        channel.setMethodCallHandler(this)
        
        eventChannel = EventChannel(flutterPluginBinding.binaryMessenger, "mnn_llm/stream")
        eventChannel.setStreamHandler(this)
    }
    
    override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
        when (call.method) {
            "llm.create" -> createLlmSession(call, result)
            "llm.chat" -> llmChat(call, result)
            "llm.reset" -> llmReset(call, result)
            "llm.release" -> llmRelease(call, result)
            "llm.setKeepHistory" -> llmSetKeepHistory(call, result)
            
            else -> result.notImplemented()
        }
    }
    
    // ========== LLM Methods ==========
    
    private fun createLlmSession(call: MethodCall, result: Result) {
        val modelPath = call.argument<String>("modelPath")
        val configMap = call.argument<Map<String, Any>>("config")
        
        if (modelPath == null) {
            result.error("INVALID_ARG", "Model path is required", null)
            return
        }
        
        Thread {
            try {
                // Create session
                val session = LlmSession(modelPath, null)
                
                // Build extra config (MUST provide mmap_dir even if empty, matching demo)
                val extraConfig = HashMap<String, Any>().apply {
                    // mmap_dir is REQUIRED by llm_session.cpp Load(), use empty string if not provided
                    val mmapDir = configMap?.get("mmap") as? String ?: ""
                    put("mmap_dir", mmapDir)
                }
                
                // Load model
                session.load(extraConfig)
                
                val instanceId = "llm_${nextId++}"
                llmSessions[instanceId] = session
                
                mainHandler.post { result.success(instanceId) }
            } catch (e: Exception) {
                mainHandler.post { result.error("CREATE_FAILED", e.message, null) }
            }
        }.start()
    }
    
    private fun llmChat(call: MethodCall, result: Result) {
        val instanceId = call.argument<String>("instanceId")
        val input = call.argument<String>("input")
        
        if (instanceId == null || input == null) {
            result.error("INVALID_ARG", "Instance ID and input are required", null)
            return
        }
        
        val session = llmSessions[instanceId]
        if (session == null) {
            result.error("NOT_FOUND", "LLM session not found", null)
            return
        }
        
        // Generate in background
        Thread {
            try {
                session.generate(input, object : GenerateProgressListener {
                    override fun onProgress(progress: String?): Boolean {
                        val sink = streamSinks[instanceId]
                        if (sink != null) {
                            mainHandler.post {
                                if (progress != null) {
                                    sink.success(progress)
                                } else {
                                    // null means end of stream
                                    sink.success("<EOS>")
                                }
                            }
                        }
                        return true // Continue generation
                    }
                })
                
                mainHandler.post { result.success(null) }
            } catch (e: Exception) {
                mainHandler.post { result.error("GENERATE_FAILED", e.message, null) }
            }
        }.start()
    }
    
    private fun llmReset(call: MethodCall, result: Result) {
        val instanceId = call.argument<String>("instanceId")
        val session = llmSessions[instanceId]
        
        if (session != null) {
            session.reset()
            result.success(null)
        } else {
            result.error("NOT_FOUND", "LLM session not found", null)
        }
    }
    
    private fun llmRelease(call: MethodCall, result: Result) {
        val instanceId = call.argument<String>("instanceId")
        val session = llmSessions.remove(instanceId)
        
        if (session != null) {
            Thread {
                session.release()
                mainHandler.post { result.success(null) }
            }.start()
        } else {
            result.success(null)
        }
    }
    
    private fun llmSetKeepHistory(call: MethodCall, result: Result) {
        val instanceId = call.argument<String>("instanceId")
        val keepHistory = call.argument<Boolean>("keepHistory")
        val session = llmSessions[instanceId]
        
        if (session == null) {
            result.error("NOT_FOUND", "LLM session not found", null)
            return
        }
        
        if (keepHistory != null) {
            session.setKeepHistory(keepHistory)
            result.success(null)
        } else {
            result.error("INVALID_ARG", "keepHistory is required", null)
        }
    }
    
    // ========== EventChannel StreamHandler ==========
    
    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        val instanceId = arguments as? String
        if (instanceId != null && events != null) {
            streamSinks[instanceId] = events
        }
    }
    
    override fun onCancel(arguments: Any?) {
        val instanceId = arguments as? String
        if (instanceId != null) {
            streamSinks.remove(instanceId)
        }
    }
    
    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        
        // Clean up all sessions
        llmSessions.values.forEach { it.release() }
        llmSessions.clear()
    }
}
