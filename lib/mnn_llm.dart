import 'dart:async';
import 'package:flutter/services.dart';

/// Configuration for MNN LLM/Diffusion instance
class MnnConfig {
  /// Maximum number of new tokens to generate (LLM only)
  final int? maxNewTokens;
  
  /// Memory mapping directory for model loading (faster load, saves memory)
  final String? mmap;
  
  /// System prompt (LLM only)
  final String? systemPrompt;
  
  /// Whether to use template formatting (LLM only)
  final bool? useTemplate;
  
  /// Thread number for inference
  final int? threadNum;
  
  /// Precision mode: "low" or "high"
  final String? precision;
  
  /// Backend type: "cpu", "opencl", "vulkan"
  final String? backendType;
  
  /// Sampling parameters (LLM only)
  final double? temperature;
  final double? topP;
  final int? topK;
  final double? minP;
  final double? penalty;
  
  /// Sampler type: "greedy", "temperature", "topK", "topP", "minP", "mixed"
  final String? samplerType;
  
  /// Mixed samplers (e.g., ["topK", "topP", "temperature"])
  final List<String>? mixedSamplers;
  
  /// Additional configuration as JSON map
  final Map<String, dynamic>? extra;
  
  const MnnConfig({
    this.maxNewTokens,
    this.mmap,
    this.systemPrompt,
    this.useTemplate,
    this.threadNum,
    this.precision,
    this.backendType,
    this.temperature,
    this.topP,
    this.topK,
    this.minP,
    this.penalty,
    this.samplerType,
    this.mixedSamplers,
    this.extra,
  });
  
  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    
    // Only add non-null values to avoid JSON parsing errors
    if (maxNewTokens != null) map['max_new_tokens'] = maxNewTokens;
    if (mmap != null) map['mmap'] = mmap;  // Changed key to 'mmap' for consistency
    if (systemPrompt != null) map['system_prompt'] = systemPrompt;
    if (useTemplate != null) map['use_template'] = useTemplate;
    if (threadNum != null) map['thread_num'] = threadNum;
    if (precision != null) map['precision'] = precision;
    if (backendType != null) map['backend_type'] = backendType;
    if (temperature != null) map['temperature'] = temperature;
    if (topP != null) map['topP'] = topP;
    if (topK != null) map['topK'] = topK;
    if (minP != null) map['minP'] = minP;
    if (penalty != null) map['penalty'] = penalty;
    if (samplerType != null) map['sampler_type'] = samplerType;
    if (mixedSamplers != null) map['mixedSamplers'] = mixedSamplers;
    
    // Merge extra config, filtering out null values
    if (extra != null) {
      extra!.forEach((key, value) {
        if (value != null) {
          map[key] = value;
        }
      });
    }
    
    return map;
  }
}

/// MNN LLM Instance for text generation
class MnnLlm {
  static const MethodChannel _channel = MethodChannel('mnn_llm');
  static const EventChannel _eventChannel = EventChannel('mnn_llm/stream');
  
  final String instanceId;
  StreamSubscription? _streamSubscription;
  final _streamController = StreamController<String>.broadcast();
  
  MnnLlm._(this.instanceId) {
    _streamSubscription = _eventChannel
        .receiveBroadcastStream(instanceId)
        .listen(
          (event) {
            if (event is String) {
              _streamController.add(event);
            }
          },
          onError: (error) {
            _streamController.addError(error);
          },
        );
  }
  
  /// Create a new LLM instance
  static Future<MnnLlm> create(
    String modelPath, {
    MnnConfig config = const MnnConfig(),
  }) async {
    final String id = await _channel.invokeMethod('llm.create', {
      'modelPath': modelPath,
      'config': config.toJson(),
    });
    
    if (id.isEmpty) {
      throw Exception("Failed to create LLM instance");
    }
    
    return MnnLlm._(id);
  }
  
  /// Chat with streaming response
  Stream<String> chat(String prompt) {
    final controller = StreamController<String>();
    StreamSubscription? subscription;
    
    subscription = _streamController.stream.listen(
      (chunk) {
        if (chunk == '<EOS>' || chunk.contains('<EOS>')) {
          final cleanChunk = chunk.replaceAll('<EOS>', '');
          if (cleanChunk.isNotEmpty) {
            controller.add(cleanChunk);
          }
          controller.close();
          subscription?.cancel();
        } else {
          controller.add(chunk);
        }
      },
      onError: (error) {
        controller.addError(error);
        controller.close();
        subscription?.cancel();
      },
    );
    
    _channel.invokeMethod('llm.chat', {
      'instanceId': instanceId,
      'input': prompt,
    }).catchError((error) {
      controller.addError(error);
      controller.close();
      subscription?.cancel();
    });
    
    return controller.stream;
  }
  
  /// Chat and wait for complete response
  Future<String> chatSync(String prompt) async {
    final buffer = StringBuffer();
    await for (final chunk in chat(prompt)) {
      buffer.write(chunk);
    }
    return buffer.toString();
  }
  
  /// Reset conversation history
  Future<void> reset() async {
    await _channel.invokeMethod('llm.reset', {'instanceId': instanceId});
  }
  
  /// Update configuration at runtime
  Future<void> updateConfig(MnnConfig config) async {
    await _channel.invokeMethod('llm.updateConfig', {
      'instanceId': instanceId,
      'config': config.toJson(),
    });
  }
  
  /// Set maximum new tokens
  Future<void> setMaxNewTokens(int maxTokens) async {
    await _channel.invokeMethod('llm.setMaxNewTokens', {
      'instanceId': instanceId,
      'maxTokens': maxTokens,
    });
  }
  
  /// Release instance and free resources
  Future<void> release() async {
    await _streamSubscription?.cancel();
    await _streamController.close();
    await _channel.invokeMethod('llm.release', {'instanceId': instanceId});
  }
}

