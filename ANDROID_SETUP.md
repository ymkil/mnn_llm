# Android 配置说明

## MNN 库配置

### 单一 libMNN.so 架构

Android 插件使用**单一的 `libMNN.so`**，包含所有功能：
- ✅ MNN 核心
- ✅ MNN Express
- ✅ MNN LLM
- ✅ 其他模块（如果编译时启用）

### 目录结构

```
android/src/main/jniLibs/
├── arm64-v8a/
│   └── libMNN.so  (~50MB, 包含所有功能)
└── armeabi-v7a/
    └── libMNN.so  (~40MB, 包含所有功能)
```

### 库加载顺序

在 `LlmSession.kt` 中：

```kotlin
System.loadLibrary("MNN")           // MNN 主库（包含所有功能）
System.loadLibrary("mnn_llm_plugin") // 我们的插件
```

### 编译 MNN

如果需要重新编译 MNN，确保启用所有必要功能：

```bash
cd /path/to/MNN
cd project/android

# 编译 arm64-v8a
mkdir build_64 && cd build_64
../build_64.sh \
  -DMNN_BUILD_LLM=ON \
  -DMNN_LOW_MEMORY=ON \
  -DMNN_BUILD_SHARED_LIBS=ON

# 编译 armeabi-v7a  
cd ..
mkdir build_32 && cd build_32
../build_32.sh \
  -DMNN_BUILD_LLM=ON \
  -DMNN_LOW_MEMORY=ON \
  -DMNN_BUILD_SHARED_LIBS=ON
```

生成的 `libMNN.so` 位于：
- `build_64/libMNN.so`
- `build_32/libMNN.so`

### 链接配置

在 `CMakeLists.txt` 中：

```cmake
# 只需要链接 libMNN.so
add_library(MNN SHARED IMPORTED)
set_target_properties(MNN PROPERTIES 
    IMPORTED_LOCATION "${MNN_LIB_DIR}/libMNN.so")

target_link_libraries(${CMAKE_PROJECT_NAME}
    MNN          # 包含所有 MNN 功能
    android
    log
    mediandk
)
```

## 关键优势

### 1. 简化部署
- ✅ 只需管理一个 `.so` 文件
- ✅ 减少 APK 大小（避免重复符号）
- ✅ 避免库依赖冲突

### 2. 性能优化
- ✅ 更好的符号内联
- ✅ 链接时优化（LTO）
- ✅ 减少动态链接开销

### 3. 兼容性
- ✅ 符合 MNN 官方构建方式
- ✅ 避免 `UnsatisfiedLinkError`
- ✅ 更稳定的运行时行为

## 故障排除

### 错误: `symbol not found`
**原因**: `libMNN.so` 没有包含 LLM 功能  
**解决**: 重新编译 MNN，确保 `-DMNN_BUILD_LLM=ON`

### 错误: `libMNN.so not found`
**原因**: 文件路径错误  
**解决**: 检查 `jniLibs/{abi}/libMNN.so` 是否存在

### 检查库是否包含 LLM 符号

```bash
# 检查 arm64-v8a 库
nm -D android/src/main/jniLibs/arm64-v8a/libMNN.so | grep -i "llm"

# 应该看到 LLM 相关符号，例如:
# _ZN3MNN11Transformer3Llm9createLLME...
# _ZN3MNN11Transformer3Llm8responseE...
```

### 检查库大小

```bash
ls -lh android/src/main/jniLibs/arm64-v8a/libMNN.so

# 包含 LLM 的库应该比较大 (通常 40-60MB)
# 如果只有几 MB，说明 LLM 没有编译进去
```

## 与多库方案对比

### 多库方案（不推荐）
```
❌ libMNN.so
❌ libMNN_Express.so
❌ libllm.so
❌ libMNN_CL.so (optional)
❌ libMNN_Vulkan.so (optional)
```
- 缺点: 复杂的依赖管理
- 缺点: 可能的版本不匹配
- 缺点: 更大的 APK 体积

### 单库方案（推荐）✅
```
✅ libMNN.so (all-in-one)
```
- 优点: 简单
- 优点: 稳定
- 优点: 官方推荐

## 参考

- MNN 官方构建文档: [Build for Android](https://mnn-docs.readthedocs.io/en/latest/compile/android.html)
- 示例 Demo: `apps/Android/MnnLlmChat`

