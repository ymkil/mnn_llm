# MNN LLM Flutter Plugin - Implementation Notes

## Architecture

### Android Implementation
- **Native Layer**: `mnn_llm_native.cpp` - JNI bridge using `LlmSession` from MNN Android demo
- **Kotlin Layer**: `MnnLlmPlugin.kt` - Flutter MethodChannel and EventChannel handler
- **Core Logic**: `llm_core/` - Complete copy from `apps/Android/MnnLlmChat`

### iOS Implementation
- **Native Layer**: `MnnLlmBridge.mm` - Objective-C++ bridge using `LLMInferenceEngineWrapper`
- **Plugin Layer**: `MnnLlmPlugin.m` - Flutter plugin registration
- **Core Logic**: `llm_core/` - Complete copy from `apps/iOS/MNNLLMChat`

## Key Design Decisions

### 1. Configuration Strategy
- **User-provided config**: Only applied if explicitly set by user
- **Model config.json**: Provides default configurations (sampler_type, temperature, etc.)
- **Rationale**: Follows MNN demo pattern - let model define its own defaults

### 2. Streaming Implementation
- **EventChannel**: Used for streaming LLM output
- **EOS Marker**: `<EOS>` signals end of generation
- **Thread Safety**: All native operations run in background threads

### 3. Multi-Instance Support
- **LlmManager**: Manages multiple LLM instances with unique IDs
- **Thread-safe**: Uses mutex for instance map access
- **Memory**: Each instance is independently managed

## Configuration Parameters

### Required
- `modelPath`: Path to model directory containing config.json

### Optional (Override model defaults)
- `maxNewTokens`: Maximum tokens to generate (default: 512)
- `systemPrompt`: System prompt text
- `mmap`: Memory-mapped file directory for faster loading
- `temperature`: Sampling temperature
- `topP`, `topK`, `minP`: Sampling parameters
- `samplerType`: "greedy", "temperature", "topK", "topP", "minP", "mixed"
- `mixedSamplers`: Array of samplers for "mixed" mode
- `threadNum`: CPU threads for inference
- `precision`: "low" or "high"

## Troubleshooting

### SIGSEGV Crash at Response
**Symptom**: Crash with `fault addr 0x38` during `session->Response()`

**Possible Causes**:
1. **Model config.json missing or invalid**
   - Must contain valid sampler configuration
   - Check for `sampler_type` field

2. **libllm.so version mismatch**
   - SO file must match MNN source version
   - Recompile if model format has changed

3. **Model files incomplete**
   - Need: config.json, tokenizer files, weights
   - Verify all files present in model directory

4. **Model format incompatibility**
   - GGUF models may need specific MNN version
   - Try with standard MNN format first

### Solution Steps
1. Test with known-working model from MNN demo
2. Verify all model files are complete
3. Check model's config.json for sampler configuration
4. If needed, recompile libllm.so with current MNN source

## Dependencies

### Android
- MNN Core: libMNN.so
- MNN Express: libMNN_Express.so
- MNN LLM: libllm.so
- Optional: libMNN_CL.so, libMNN_Vulkan.so

### iOS
- MNN.framework (includes all components)

## Build Requirements

### Android
- NDK 26.3+
- CMake 3.22.1+
- Kotlin 1.9.22+
- AGP 7.3.0+
- Min SDK: 24

### iOS
- Xcode 14+
- CocoaPods
- iOS 13.0+

## File Structure
```
mnn_llm/
├── android/
│   ├── src/main/
│   │   ├── cpp/
│   │   │   ├── mnn_llm_native.cpp  # JNI bridge
│   │   │   ├── llm_core/           # Copied from Android demo
│   │   │   └── mnn_deps/           # MNN headers
│   │   ├── jniLibs/                # Prebuilt .so files
│   │   └── kotlin/                 # Plugin implementation
│   └── build.gradle
├── ios/
│   ├── Classes/
│   │   ├── MnnLlmPlugin.m          # Plugin entry
│   │   ├── MnnLlmBridge.mm         # ObjC++ bridge
│   │   └── llm_core/               # Copied from iOS demo
│   └── Frameworks/
│       └── MNN.framework           # Prebuilt framework
├── lib/
│   └── mnn_llm.dart                # Dart API
└── example/                        # Test app
```

## License
Apache 2.0 - See LICENSE file
MNN components copyright Alibaba Group

