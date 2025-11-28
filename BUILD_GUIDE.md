# MNN LLM Flutter Plugin - Build Guide

## 快速开始

### 1. 准备 MNN 库文件

确保以下文件已复制到 `android/src/main/jniLibs/`:

```
jniLibs/
├── arm64-v8a/
│   └── libMNN.so  (包含所有功能: Express, LLM, etc.)
└── armeabi-v7a/
    └── libMNN.so  (包含所有功能: Express, LLM, etc.)
```

**注意**: Android 使用单一的 `libMNN.so`，所有功能（Express、LLM、Diffusion 等）都编译在内。

### 2. 编译插件

```bash
cd /Users/lnk/home/projects/MNN-3.3.0/apps/mnn_llm
flutter pub get
```

### 3. 运行 Example

```bash
cd example
flutter pub get
flutter run
```

## 准备模型文件

### 1. 下载模型

从 [MNN Model Zoo](https://www.yuque.com/mnn/en/aoi4wn) 下载模型，例如：
- qwen-1.8b-int4
- llama2-7b-int4
- stable-diffusion-v1-5

### 2. 部署到设备

**方法 A: 使用 adb push**
```bash
adb push /path/to/qwen-1.8b-int4 /data/local/tmp/
```

**方法 B: 打包到 assets**
```
android/
└── app/
    └── src/
        └── main/
            └── assets/
                └── models/
                    └── qwen-1.8b-int4/
                        ├── config.json
                        ├── tokenizer.txt
                        └── *.mnn
```

然后在代码中：
```dart
final modelPath = 'assets/models/qwen-1.8b-int4';
```

## 编译选项

### Debug 构建
```bash
flutter build apk --debug
```

### Release 构建
```bash
flutter build apk --release --split-per-abi
```

这会生成两个 APK:
- `app-armeabi-v7a-release.apk` (~30MB)
- `app-arm64-v8a-release.apk` (~35MB)

### 仅编译 arm64
```bash
flutter build apk --target-platform android-arm64
```

## 故障排除

### 编译错误

#### 错误: `libMNN.so not found`
**原因**: jniLibs 中缺少库文件  
**解决**: 检查 `android/src/main/jniLibs/` 目录

#### 错误: `Namespace not specified`
**原因**: AGP 版本要求  
**解决**: 已在 `build.gradle` 中设置 `namespace`

#### 错误: `minSdkVersion 21 cannot be smaller than version 24`
**原因**: 插件要求 Android 7.0+  
**解决**: 在 example 的 `build.gradle.kts` 中设置 `minSdk = 24`

#### 错误: `Unknown Kotlin JVM target: 21`
**原因**: Kotlin 版本不匹配  
**解决**: 已设置 `kotlinOptions { jvmTarget = '1.8' }`

### 运行时错误

#### 错误: `UnsatisfiedLinkError: libmnn_llm_plugin.so`
**原因**: 库依赖顺序错误  
**解决**: 已在 `LlmSession.kt` 中按正确顺序加载：
```kotlin
System.loadLibrary("MNN")  // 包含所有 MNN 功能
System.loadLibrary("mnn_llm_plugin")
```

#### 错误: `SIGSEGV (Segmentation fault)`
**原因**: 通常是配置问题或模型文件损坏  
**解决**:
1. 检查模型文件完整性
2. 确保 config.json 有效
3. 设置合理的采样参数

#### ANR (Application Not Responding)
**原因**: 主线程阻塞  
**解决**: 已在 Kotlin 中使用 `Thread { }.start()` 异步执行

## 高级配置

### 自定义 NDK 版本

在 `android/build.gradle` 中：
```gradle
android {
    ndkVersion "26.3.11579264"  // 或更高版本
}
```

### 启用更多 ABI

在 `android/build.gradle` 中：
```gradle
defaultConfig {
    ndk {
        abiFilters "arm64-v8a", "armeabi-v7a", "x86_64"
    }
}
```

### 自定义 CMake 参数

在 `CMakeLists.txt` 中修改编译选项：
```cmake
target_compile_options(${CMAKE_PROJECT_NAME} PRIVATE
    -O3              # 优化级别
    -ffast-math      # 快速数学运算
    -fvisibility=hidden  # 隐藏符号
)
```

## 性能优化

### 1. 使用 Release 模式
Release APK 比 Debug 快 2-5 倍

### 2. 启用 R8/ProGuard
在 `build.gradle` 中：
```gradle
buildTypes {
    release {
        minifyEnabled true
        shrinkResources true
    }
}
```

### 3. 使用 mmap
```dart
MnnLlm.create(modelPath, config: MnnConfig(
  mmap: '/path/to/tmp',  // 大幅提升加载速度
));
```

### 4. 调整线程数
```dart
MnnConfig(threadNum: 4)  // 根据设备 CPU 核心数
```

## 清理构建

```bash
# 清理 Flutter
flutter clean

# 清理 Gradle
cd android && ./gradlew clean && cd ..

# 清理 CMake 缓存
rm -rf android/.cxx

# 重新构建
flutter pub get
cd example && flutter pub get && flutter run
```

## 验证构建

### 检查 SO 文件
```bash
unzip -l build/app/outputs/flutter-apk/app-release.apk | grep "\.so$"
```

应该看到：
```
lib/arm64-v8a/libMNN.so
lib/arm64-v8a/libmnn_llm_plugin.so
lib/armeabi-v7a/libMNN.so
lib/armeabi-v7a/libmnn_llm_plugin.so
```

### 检查符号
```bash
nm -D android/src/main/jniLibs/arm64-v8a/libmnn_llm_plugin.so | grep Java_com_alibaba_mnn
```

应该看到所有 JNI 函数。

## 获取帮助

- 查看 `ARCHITECTURE.md` 了解架构
- 查看 `IMPLEMENTATION_STATUS.md` 了解实现状态
- 查看 Android Logcat: `adb logcat | grep -E "(MnnLlm|MNN_DEBUG)"`

