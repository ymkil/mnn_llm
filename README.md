# MNN LLM Flutter Plugin

A production-ready Flutter plugin providing LLM (Large Language Model) inference capabilities for iOS and Android, powered by [Alibaba MNN](https://github.com/alibaba/MNN).

## Features

- ✅ **Cross-platform**: iOS and Android support
- ✅ **Multiple instances**: Run multiple LLM models simultaneously
- ✅ **Streaming output**: Real-time token generation via EventChannel
- ✅ **Self-contained**: All necessary MNN dependencies bundled
- ✅ **Production-ready**: Clean architecture, optimized for commercial use

## Requirements

### Android
- `minSdkVersion 24` (Android 7.0+)
- `compileSdkVersion 33`
- Supported ABIs: `arm64-v8a`, `armeabi-v7a`
- NDK version: Compatible with NDK 26+

### iOS
- iOS 12.0+
- MNN.framework included (CPU + GPU support)

## Installation

Add this to your `pubspec.yaml`:

```yaml
dependencies:
  mnn_llm:
    path: ../mnn_llm  # Adjust path as needed
```

## Usage

### Basic Example

```dart
import 'package:mnn_llm/mnn_llm.dart';

// Create an LLM instance
final llm = await MnnLlm.createInstance('/path/to/model/directory');

// Streaming chat (real-time response)
await for (final chunk in llm.chat('Hello, how are you?')) {
  print('Received: $chunk');
}

// Or wait for complete response
final response = await llm.chatSync('What is AI?');
print('Complete response: $response');

// Release when done
await llm.release();
```

### Multiple Instances

```dart
final llm1 = await MnnLlm.createInstance('/path/to/model1');
final llm2 = await MnnLlm.createInstance('/path/to/model2');

// Use them independently
final response1 = await llm1.chatSync('Question for model 1');
final response2 = await llm2.chatSync('Question for model 2');
```

## Model Preparation

1. **Export your model to MNN format** using MNN's conversion tools
2. **Organize model directory**:
   ```
   model_directory/
   ├── config.json
   ├── embeddings_bf16.mnn
   ├── llm_config.json
   └── llm.mnn (or blocks_*.mnn)
   ```
3. **Place on device**:
   - **Android**: Push to `/data/local/tmp/` or app's files directory
   - **iOS**: Include in app bundle or copy to documents directory

## Architecture

```
mnn_llm/
├── android/
│   └── src/main/
│       ├── cpp/
│       │   ├── llm_core/          # LLM session logic (from MNN demo)
│       │   ├── mnn_deps/          # MNN headers & 3rd-party deps
│       │   └── mnn_llm_native.cpp # JNI bridge
│       └── jniLibs/               # Prebuilt MNN libraries
├── ios/
│   ├── Classes/
│   │   ├── llm_core/              # LLM wrapper (from MNN demo)
│   │   └── MnnLlm*.{h,m,mm}       # Plugin & bridge
│   └── Frameworks/MNN.framework   # Prebuilt MNN framework
└── lib/
    └── mnn_llm.dart               # Dart API
```

## API Reference

### `MnnLlm.createInstance(String modelPath)`

Creates a new LLM instance.

- **Parameters**:
  - `modelPath`: Absolute path to model directory containing config.json
- **Returns**: `Future<MnnLlm>`

### `llm.chat(String prompt)`

Streams chat response in real-time.

- **Parameters**:
  - `prompt`: User input text
- **Returns**: `Stream<String>` - Emits text chunks as they are generated
- **Usage**:
  ```dart
  await for (final chunk in llm.chat('Hello')) {
    print(chunk);  // Real-time output
  }
  ```

### `llm.chatSync(String prompt)`

Waits for complete response and returns the full text.

- **Parameters**:
  - `prompt`: User input text
- **Returns**: `Future<String>` - Complete response text
- **Usage**:
  ```dart
  final response = await llm.chatSync('Hello');
  print(response);  // Full response at once
  ```

### `llm.release()`

Releases the LLM instance and frees resources.

- **Returns**: `Future<void>`

## Performance Tips

1. **Use mmap**: Enable mmap in model config for faster loading
2. **Quantization**: Use INT4/INT8 quantized models for speed
3. **GPU acceleration**: iOS uses Metal, Android uses OpenCL/Vulkan (depending on .so variant)

## Troubleshooting

### Android

**Issue**: `UnsatisfiedLinkError: couldn't find libmnn_llm_native.so`  
**Solution**: Ensure `jniLibs` contains `.so` files for target ABI

**Issue**: `MNN::Transformer::Llm::createLLM undefined`  
**Solution**: Verify `libMNN.so`, `libMNN_Express.so`, and `libllm.so` are present

### iOS

**Issue**: `dyld: Library not loaded: @rpath/MNN.framework/MNN`  
**Solution**: Ensure `MNN.framework` is in `ios/Frameworks/` and `podspec` references it correctly

## License

Apache License 2.0

This plugin includes components from:
- **MNN** (Apache 2.0) - https://github.com/alibaba/MNN
- **RapidJSON** (MIT)
- **nlohmann/json** (MIT)
- **half** (MIT)
- **Flatbuffers** (Apache 2.0)

See [LICENSE](LICENSE) for full details.

## Contributing

This is a production plugin. For bugs or feature requests, please file an issue.

