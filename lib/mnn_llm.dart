
import 'dart:async';
import 'package:flutter/services.dart';

/// Configuration for MNN LLM instance
class MnnLlmConfig {
  /// Maximum number of new tokens to generate
  final int maxNewTokens;
  
  /// Memory mapping directory for model loading (saves memory and faster load)
  /// If provided, this should be a writable directory path for temporary files
  final String? mmap;
  
  /// System prompt to use
  final String? systemPrompt;

  /// Whether to use template formatting
  final bool useTemplate;

  /// Thread number for inference
  final int? threadNum;

  /// Precision mode: "low" or "high"
  final String? precision;

  /// Temperature for sampling (0.0-2.0)
  final double? temperature;

  /// Top-p (nucleus) sampling threshold (0.0-1.0)
  final double? topP;

  /// Top-k sampling: number of highest probability tokens to consider
  final int? topK;

  /// Repetition penalty factor (>1.0 to reduce repetition)
  final double? penalty;

  /// Min-p sampling threshold (0.0-1.0)
  final double? minP;

  /// Sampler type: "greedy", "temperature", "topK", "topP", "minP", "mixed", etc.
  /// Defaults to "mixed" for best quality
  final String? samplerType;

  /// Mixed samplers to use (e.g., ["topK", "topP", "temperature"])
  /// Only used when samplerType is "mixed"
  /// If not provided, defaults to ["topK", "topP", "temperature"]
  final List<String>? mixedSamplers;

  /// Assistant prompt template
  final String? assistantPromptTemplate;

  const MnnLlmConfig({
    this.maxNewTokens = 512,
    this.mmap,
    this.systemPrompt,
    this.useTemplate = true,
    this.threadNum,
    this.precision,
    this.temperature,
    this.topP,
    this.topK,
    this.penalty,
    this.minP,
    this.samplerType,
    this.mixedSamplers,
    this.assistantPromptTemplate,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'max_new_tokens': maxNewTokens,
      'mmap_dir': mmap, // For extra_config
      'system_prompt': systemPrompt,
      'use_template': useTemplate,
    };
    
    // Add optional parameters only if provided
    if (threadNum != null) map['thread_num'] = threadNum;
    if (precision != null) map['precision'] = precision;
    if (temperature != null) map['temperature'] = temperature;
    if (topP != null) map['top_p'] = topP;
    if (topK != null) map['top_k'] = topK;
    if (penalty != null) map['penalty'] = penalty;
    if (minP != null) map['min_p'] = minP;
    if (samplerType != null) map['sampler_type'] = samplerType;
    if (mixedSamplers != null) map['mixed_samplers'] = mixedSamplers;
    if (assistantPromptTemplate != null) {
      map['assistant_prompt_template'] = assistantPromptTemplate;
    }
    
    return map;
  }
}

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
  static Future<MnnLlm> createInstance(
    String modelPath, {
    MnnLlmConfig config = const MnnLlmConfig(),
  }) async {
    final String id = await _channel.invokeMethod('createInstance', {
      'modelPath': modelPath,
      'config': config.toJson(),
    });
    if (id == "-1") {
      throw Exception("Failed to create LLM instance. Check logs for details.");
    }
    return MnnLlm._(id);
  }

  /// Release the LLM instance and free resources
  Future<void> release() async {
    await _streamSubscription?.cancel();
    await _streamController.close();
    await _channel.invokeMethod('releaseInstance', {'instanceId': instanceId});
  }

  /// Chat with the LLM and get streaming response
  /// Returns a Stream that emits text chunks as they are generated
  Stream<String> chat(String prompt) {
    final controller = StreamController<String>();
    
    // Subscribe to the shared stream for this specific generation
    StreamSubscription? subscription;
    subscription = _streamController.stream.listen(
      (chunk) {
        // Check for end-of-stream marker
        if (chunk == '<EOS>' || chunk.contains('<EOS>')) {
          // Remove the marker from the chunk if it's mixed with content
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

    // Trigger generation in background
    _channel.invokeMethod('chat', {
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
  /// This method waits for all chunks and returns the full response
  Future<String> chatSync(String prompt) async {
    final buffer = StringBuffer();
    await for (final chunk in chat(prompt)) {
      buffer.write(chunk);
    }
    return buffer.toString();
  }
}

