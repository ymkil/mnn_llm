# MNN LLM Flutter Plugin - Architecture

## Overview

本插件完全基于 MNN Android/iOS Demo 的核心代码实现，提供 LLM 和 Diffusion 功能。

## Android 架构

### 层次结构

```
┌─────────────────────────────────────┐
│  Dart API (mnn_llm.dart)            │
│  - MnnLlm (LLM)                     │
│  - MnnDiffusion (Image Generation)  │
└──────────────┬──────────────────────┘
               │ MethodChannel/EventChannel
┌──────────────▼──────────────────────┐
│  Kotlin Plugin (MnnLlmPlugin.kt)    │
│  - LlmSession wrapper               │
│  - DiffusionSession wrapper         │
└──────────────┬──────────────────────┘
               │ JNI
┌──────────────▼──────────────────────┐
│  C++ JNI Bridge (mnn_llm_jni.cpp)   │
│  - createNative, submitNative, etc  │
└──────────────┬──────────────────────┘
               │
┌──────────────▼──────────────────────┐
│  Core Logic (llm_core/)             │
│  - llm_session.cpp ← from Android Demo
│  - diffusion_session.cpp            │
│  - processor.cpp (multimodal)       │
│  - video/ (video processing)        │
└──────────────┬──────────────────────┘
               │
┌──────────────▼──────────────────────┐
│  MNN Libraries (jniLibs/)           │
│  - libMNN.so                        │
│  - libMNN_Express.so                │
│  - libllm.so                        │
│  - libMNN_CL.so (optional)          │
│  - libMNN_Vulkan.so (optional)      │
└─────────────────────────────────────┘
```

### 核心组件

#### 1. llm_core/ (完全从 Android Demo 复制)
- `llm_session.cpp/h` - LLM 会话管理
- `diffusion_session.cpp/h` - Diffusion 会话管理
- `processor.cpp/h` - 多模态输入处理
- `utf8_stream_processor.hpp` - UTF-8 流处理
- `llm_stream_buffer.hpp` - 流缓冲
- `video/` - 视频解码和处理
- `third_party/nlohmann/json.hpp` - JSON 解析

#### 2. mnn_deps/ (MNN 头文件和依赖)
- `include/` - MNN 公共头文件
- `llm/include/` - LLM API 头文件
- `diffusion/include/` - Diffusion API 头文件
- `audio/include/` - Audio API 头文件
- `3rd_party/` - 第三方依赖（rapidjson, half, flatbuffers 等）

#### 3. Kotlin 层
- `MnnLlmPlugin.kt` - Flutter 插件入口，处理 MethodChannel/EventChannel
- `LlmSession.kt` - LLM Session Kotlin 封装
- `DiffusionSession.kt` - Diffusion Session Kotlin 封装

## 数据流

### LLM 推理流程

```
User Input (Dart)
    ↓
llm.chat("hello")
    ↓
MethodChannel → llm.chat
    ↓
MnnLlmPlugin.llmChat()
    ↓
LlmSession.submit() [Kotlin]
    ↓
submitNative() [JNI]
    ↓
LlmSession::Response() [C++]
    ↓
Llm::response() [MNN LLM Engine]
    ↓
Streaming callback
    ↓
EventChannel → mnn_llm/stream
    ↓
Stream<String> (Dart)
    ↓
UI Display
```

### 配置加载流程

```
MnnConfig (Dart)
    ↓
toJson() → Map
    ↓
JSONObject.toString() [Kotlin]
    ↓
json::parse() [C++]
    ↓
LlmSession constructor
    ↓
Merge with model's config.json
    ↓
llm_->set_config()
    ↓
llm_->load()
```

## 关键设计决策

### 1. 配置优先级
1. **模型 config.json** (最高优先级) - 提供默认配置
2. **用户传入的 MnnConfig** - 覆盖模型默认值
3. **运行时 updateConfig()** - 动态调整参数

### 2. 线程模型
- **Kotlin**: 在后台线程调用 JNI（避免 ANR）
- **C++ Response()**: 阻塞调用，在 Kotlin 的后台线程中执行
- **Callback**: 通过 JVM 跨线程调用 Java 回调

### 3. 内存管理
- **Native Session**: 通过 `jlong` (指针) 在 Kotlin 中持有
- **Global Ref**: 回调对象使用 Global Reference，避免被 GC
- **释放**: Kotlin `release()` → JNI `releaseNative()` → C++ `delete`

## 与 Android Demo 的差异

### 相同部分（100% 复用）
- ✅ `llm_session.cpp/h` - 完全相同
- ✅ `diffusion_session.cpp/h` - 完全相同
- ✅ `processor.cpp/h` - 完全相同
- ✅ `video/` - 完全相同
- ✅ 核心推理逻辑 - 完全相同

### 不同部分（Flutter 适配）
- ❌ 不使用 Android Activity/Fragment
- ❌ 不使用 Android Room Database
- ❌ 不使用 Jetpack Compose UI
- ✅ 使用 Flutter MethodChannel/EventChannel
- ✅ 简化的 JNI 接口（移除 Java 特定的复杂类型）
- ✅ 多实例管理在 Kotlin 层（不是 C++）

## 构建配置

### CMakeLists.txt
- 编译所有 `llm_core/` 源文件
- 链接预编译的 MNN 库（从 jniLibs）
- 设置 include 路径指向 `mnn_deps/`
- 启用 C++17，RTTI，异常处理

### build.gradle
- NDK version: 26.3+ (向后兼容)
- Min SDK: 24 (Android 7.0)
- ABIs: arm64-v8a, armeabi-v7a
- CMake version: 3.22.1

## 扩展性

### 添加新功能
1. 在 `llm_core/` 中添加实现（或从 demo 复制）
2. 在 `mnn_llm_jni.cpp` 中暴露 JNI 接口
3. 在 Kotlin Session 类中添加方法
4. 在 Dart API 中添加对应方法
5. 更新 Example 应用展示用法

### 示例：添加音频支持
1. 复制 `audio_session.cpp` 到 `llm_core/`
2. 创建 JNI 方法 `Java_..._AudioSession_...`
3. 创建 `AudioSession.kt`
4. 创建 Dart `MnnAudio` 类
5. 更新 README 和 Example

## 调试技巧

### 查看 Native 日志
```bash
adb logcat | grep -E "(MnnLlm|MNN_DEBUG)"
```

### 检查 SO 加载
```bash
adb logcat | grep -E "loadLibrary|UnsatisfiedLinkError"
```

### 检查模型文件
```bash
adb shell ls -la /data/user/0/your.app.id/app_flutter/models/
adb shell cat /data/user/0/your.app.id/app_flutter/models/config.json
```

### 内存分析
```bash
adb shell dumpsys meminfo your.app.id | grep -A 20 "Native Heap"
```

## 性能优化

### 1. 使用 mmap 加速加载
```dart
MnnLlm.create(modelPath, config: MnnConfig(
  mmap: '/path/to/tmp',  // 大幅减少内存占用和加载时间
));
```

### 2. 调整线程数
```dart
MnnConfig(threadNum: 4)  // 根据设备 CPU 核心数调整
```

### 3. 选择合适的精度
```dart
MnnConfig(precision: 'low')   // 更快，内存更少
MnnConfig(precision: 'high')  // 更高质量
```

## 故障排除

参见 README.md 的 Troubleshooting 部分

