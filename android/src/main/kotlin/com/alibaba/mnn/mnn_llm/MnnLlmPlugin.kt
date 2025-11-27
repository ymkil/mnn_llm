package com.alibaba.mnn.mnn_llm

import android.os.Handler
import android.os.Looper
import androidx.annotation.NonNull
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.util.concurrent.ConcurrentHashMap
import org.json.JSONObject

/** MnnLlmPlugin */
class MnnLlmPlugin: FlutterPlugin, MethodCallHandler, EventChannel.StreamHandler {
  private lateinit var channel : MethodChannel
  private lateinit var eventChannel : EventChannel
  
  private val sinks = ConcurrentHashMap<String, EventChannel.EventSink>()
  private val mainHandler = Handler(Looper.getMainLooper())
  private var nativeLibLoaded = false

  override fun onAttachedToEngine(@NonNull flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
    try {
      // Load MNN dependencies first (order matters)
      System.loadLibrary("MNN")
      System.loadLibrary("MNN_Express")
      System.loadLibrary("llm")
      System.loadLibrary("mnn_llm_native")
      nativeInit()
      nativeLibLoaded = true
    } catch (e: UnsatisfiedLinkError) {
      android.util.Log.e("MnnLlmPlugin", "Failed to load native library: ${e.message}", e)
      nativeLibLoaded = false
    } catch (e: Exception) {
      android.util.Log.e("MnnLlmPlugin", "Error during plugin initialization: ${e.message}", e)
      nativeLibLoaded = false
    }
    
    channel = MethodChannel(flutterPluginBinding.binaryMessenger, "mnn_llm")
    channel.setMethodCallHandler(this)

    eventChannel = EventChannel(flutterPluginBinding.binaryMessenger, "mnn_llm/stream")
    eventChannel.setStreamHandler(this)
  }

  override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
    when (call.method) {
      "createInstance" -> {
        if (!nativeLibLoaded) {
          result.error("NATIVE_ERROR", "Native library not loaded", null)
          return
        }
        val path = call.argument<String>("modelPath")
        val configMap = call.argument<Map<String, Any>>("config")
        
        if (path != null) {
           // Run in background to avoid ANR during model loading
           Thread {
             try {
               // Convert config map to JSON string for flexible parameter passing
               val configJson = if (configMap != null) {
                 JSONObject(configMap as Map<*, *>).toString()
               } else {
                 "{}"
               }
               
               val id = nativeCreateInstance(path, configJson)
               mainHandler.post { result.success(id) }
             } catch (e: Exception) {
               mainHandler.post { result.error("CREATE_FAILED", e.message, null) }
             }
           }.start()
        } else {
           result.error("INVALID_ARG", "Model path is required", null)
        }
      }
      "releaseInstance" -> {
        if (!nativeLibLoaded) {
          result.error("NATIVE_ERROR", "Native library not loaded", null)
          return
        }
        val id = call.argument<String>("instanceId")
        if (id != null) {
          Thread {
            nativeReleaseInstance(id)
            mainHandler.post { result.success(null) }
          }.start()
        }
      }
      "chat" -> {
        if (!nativeLibLoaded) {
          result.error("NATIVE_ERROR", "Native library not loaded", null)
          return
        }
        val id = call.argument<String>("instanceId")
        val input = call.argument<String>("input")
        if (id != null && input != null) {
          // Native side already runs in background thread, just call it
          nativeChat(id, input)
          result.success(null)
        }
      }
      else -> result.notImplemented()
    }
  }

  override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
    channel.setMethodCallHandler(null)
    eventChannel.setStreamHandler(null)
  }

  override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
    val instanceId = arguments as? String
    if (instanceId != null && events != null) {
      sinks[instanceId] = events
    }
  }

  override fun onCancel(arguments: Any?) {
    val instanceId = arguments as? String
    if (instanceId != null) {
      sinks.remove(instanceId)
    }
  }

  fun onNativeStream(instanceId: Int, chunk: String) {
    val idStr = instanceId.toString()
    val sink = sinks[idStr]
    if (sink != null) {
       mainHandler.post {
         sink.success(chunk)
       }
    }
  }

  private external fun nativeInit()
  private external fun nativeCreateInstance(modelPath: String, configJson: String): String
  private external fun nativeReleaseInstance(instanceId: String)
  private external fun nativeChat(instanceId: String, input: String)
}

