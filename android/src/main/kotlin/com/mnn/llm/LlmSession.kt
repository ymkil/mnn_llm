// Based on MNN Android Demo's LlmSession
// Copyright (c) 2024 Alibaba Group Holding Limited All rights reserved.

package com.mnn.llm

import android.util.Log
import org.json.JSONObject
import kotlin.jvm.Volatile

/**
 * LLM Session - Direct port from MNN Android Demo
 * Removed UI/Database dependencies for Flutter plugin use
 */
class LlmSession(
    private val configPath: String,
    var savedHistory: List<String>? = null
) {
    private var nativePtr: Long = 0

    @Volatile
    private var modelLoading = false

    @Volatile
    private var generating = false

    @Volatile
    private var releaseRequested = false

    private var keepHistory = false

    companion object {
        const val TAG: String = "MnnLlm.LlmSession"

        init {
            // Load MNN library (contains all features: Express, LLM, etc.)
            System.loadLibrary("MNN")
            System.loadLibrary("mnn_llm_plugin")
        }
    }

    /**
     * Load model (from Demo's load() method)
     */
    fun load(extraConfigMap: Map<String, Any> = emptyMap()) {
        Log.d(TAG, "MNN_DEBUG load begin")
        modelLoading = true
        
        var historyStringList: List<String>? = null
        val currentHistory = this.savedHistory
        if (!currentHistory.isNullOrEmpty()) {
            historyStringList = currentHistory.filter { it.isNotEmpty() }
        }
        
        // Build config map (matching demo's structure)
        val configMap = HashMap<String, Any>().apply {
            // CRITICAL: Always provide mmap_dir (even if empty) to avoid JSON null error
            put("mmap_dir", extraConfigMap["mmap_dir"] as? String ?: "")
            put("keep_history", keepHistory)
            // Add other extra configs
            extraConfigMap.forEach { (key, value) ->
                if (key != "mmap_dir" && value != null) {
                    put(key, value)
                }
            }
        }
        
        val mergedConfigStr = "{}" // Empty for plugin (uses model's config.json)
        val configJsonStr = JSONObject(configMap as Map<*, *>).toString()
        
        Log.d(TAG, "MNN_DEBUG load initNative")
        nativePtr = initNative(
            configPath,
            historyStringList,
            mergedConfigStr,
            configJsonStr
        )
        Log.d(TAG, "MNN_DEBUG load initNative end")
        modelLoading = false
        
        if (releaseRequested) {
            release()
        }
    }

    /**
     * Generate response (from Demo's generate() method)
     */
    fun generate(
        prompt: String,
        progressListener: GenerateProgressListener
    ): HashMap<String, Any> {
        Log.d(TAG, "start generate prompt: $prompt")
        synchronized(this) {
            Log.d(TAG, "MNN_DEBUG submit$prompt")
            generating = true
            val result = submitNative(nativePtr, prompt, keepHistory, progressListener)
            generating = false
            if (releaseRequested) {
                release()
            }
            return result
        }
    }

    /**
     * Reset conversation history (from Demo's reset() method)
     */
    fun reset() {
        synchronized(this) {
            resetNative(nativePtr)
        }
    }

    /**
     * Release native resources (from Demo's release() method)
     */
    fun release() {
        synchronized(this) {
            Log.d(TAG, "MNN_DEBUG release nativePtr: $nativePtr mGenerating: $generating")
            if (!generating && !modelLoading) {
                releaseInner()
            } else {
                releaseRequested = true
                while (generating || modelLoading) {
                    try {
                        (this as Object).wait()
                    } catch (e: InterruptedException) {
                        Thread.currentThread().interrupt()
                        Log.e(TAG, "Thread interrupted while waiting for release", e)
                    }
                }
                releaseInner()
            }
        }
    }

    private fun releaseInner() {
        if (nativePtr != 0L) {
            releaseNative(nativePtr)
            nativePtr = 0
            (this as Object).notifyAll()
        }
    }

    fun setKeepHistory(keepHistory: Boolean) {
        this.keepHistory = keepHistory
    }

    val debugInfo: String
        get() = getDebugInfoNative(nativePtr) + "\n"

    fun updateMaxNewTokens(maxNewTokens: Int) {
        updateMaxNewTokensNative(nativePtr, maxNewTokens)
    }

    fun updateSystemPrompt(systemPrompt: String) {
        updateSystemPromptNative(nativePtr, systemPrompt)
    }

    fun updateConfig(configJson: String) {
        Log.d(TAG, "updateConfig: $configJson")
        updateConfigNative(nativePtr, configJson)
    }

    // ========== Native Methods (matching demo) ==========
    
    private external fun initNative(
        configPath: String?,
        history: List<String>?,
        mergedConfigStr: String?,
        configJsonStr: String?
    ): Long

    private external fun submitNative(
        instanceId: Long,
        input: String,
        keepHistory: Boolean,
        listener: GenerateProgressListener
    ): HashMap<String, Any>

    private external fun resetNative(instanceId: Long)

    private external fun getDebugInfoNative(instanceId: Long): String

    private external fun releaseNative(instanceId: Long)

    private external fun updateMaxNewTokensNative(llmPtr: Long, maxNewTokens: Int)

    private external fun updateSystemPromptNative(llmPtr: Long, systemPrompt: String)

    private external fun updateConfigNative(llmPtr: Long, configJson: String)
}

/**
 * Progress listener for streaming LLM output (from Demo)
 */
interface GenerateProgressListener {
    fun onProgress(progress: String?): Boolean
}
