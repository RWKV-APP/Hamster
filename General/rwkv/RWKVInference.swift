//
//  RWKVInference.swift
//  Hamster
//
//  RWKV Mobile inference wrapper for on-device model inference
//

import Foundation

/// RWKV inference engine for on-device text prediction
public class RWKVInference {
    // MARK: - Properties
    
    private var runtime: rwkvmobile_runtime_t?
    private var modelId: Int32 = -1
    private let modelPath: String
    private let vocabPath: String
    private var isModelLoaded = false
    
    // MARK: - Initialization
    
    public init(modelPath: String, vocabPath: String) {
        self.modelPath = modelPath
        self.vocabPath = vocabPath
    }
    
    deinit {
        unloadModel()
    }
    
    // MARK: - Model Management
    
    /// Load the RWKV model
    public func loadModel() -> Bool {
        guard !isModelLoaded else {
            NSLog("[RWKV] Model already loaded")
            return true
        }
        
        // Initialize runtime
        guard let rt = rwkvmobile_runtime_init() else {
            NSLog("[RWKV] Failed to initialize runtime")
            return false
        }
        runtime = rt
        
        // Set log level to INFO
        rwkvmobile_set_loglevel(RWKV_LOG_LEVEL_INFO)
        
        // Check if model file exists
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: modelPath) else {
            NSLog("[RWKV] Model file not found: \(modelPath)")
            return false
        }
        
        guard fileManager.fileExists(atPath: vocabPath) else {
            NSLog("[RWKV] Vocab file not found: \(vocabPath)")
            return false
        }
        
        NSLog("[RWKV] Loading model from: \(modelPath)")
        NSLog("[RWKV] Vocab path: \(vocabPath)")
        
        // Load model with llama.cpp backend
        let backend = "llama.cpp"
        let mid = rwkvmobile_runtime_load_model(runtime, modelPath, backend, vocabPath)
        
        if mid < 0 {
            NSLog("[RWKV] Failed to load model, error code: \(mid)")
            rwkvmobile_runtime_release(runtime)
            runtime = nil
            return false
        }
        
        modelId = mid
        isModelLoaded = true
        
        NSLog("[RWKV] Model loaded successfully, model_id: \(modelId)")
        
        // Set default sampler parameters
        var samplerParams = sampler_params(
            temperature: 1.0,
            top_k: 10,
            top_p: 0.9
        )
        rwkvmobile_runtime_set_sampler_params(runtime, modelId, samplerParams)
        
        // Set penalty parameters
        var penaltyParams = penalty_params(
            presence_penalty: 0.0,
            frequency_penalty: 0.0,
            penalty_decay: 0.996
        )
        rwkvmobile_runtime_set_penalty_params(runtime, modelId, penaltyParams)
        
        return true
    }
    
    /// Unload the model and release resources
    public func unloadModel() {
        guard isModelLoaded, let rt = runtime else { return }
        
        if modelId >= 0 {
            rwkvmobile_runtime_release_model(rt, modelId)
        }
        
        rwkvmobile_runtime_release(rt)
        
        runtime = nil
        modelId = -1
        isModelLoaded = false
        
        NSLog("[RWKV] Model unloaded")
    }
    
    // MARK: - Inference
    
    /// Generate text completion based on input prompt
    /// - Parameters:
    ///   - prompt: Input text
    ///   - maxTokens: Maximum number of tokens to generate
    /// - Returns: Generated text or nil on error
    public func generateCompletion(prompt: String, maxTokens: Int32 = 50) -> String? {
        guard isModelLoaded, let rt = runtime, modelId >= 0 else {
            NSLog("[RWKV] Model not loaded")
            return nil
        }
        
        NSLog("[RWKV] Generating completion for prompt: \(prompt)")
        
        // Start async generation (using polling mode, callback = NULL)
        let stopCode: Int32 = 0  // 0 means use EOS token
        let result = rwkvmobile_runtime_gen_completion_async(
            rt,
            modelId,
            prompt,
            maxTokens,
            stopCode,
            nil
        )
        
        if result < 0 {
            NSLog("[RWKV] Failed to start generation, error: \(result)")
            return nil
        }
        
        // Poll for results
        var generatedText = ""
        var lastLength = 0
        var timeout = 100  // 10 seconds timeout (100 * 100ms)
        
        while timeout > 0 {
            // Check if still generating
            let isGenerating = rwkvmobile_runtime_is_generating(rt, modelId)
            
            // Get response buffer
            let buffer = rwkvmobile_runtime_get_response_buffer_content(rt, modelId)
            
            if let content = buffer.content {
                let currentText = String(cString: content)
                
                // Check if we got new content
                if currentText.count > lastLength {
                    generatedText = currentText
                    lastLength = currentText.count
                }
                
                // Free the buffer
                var bufferCopy = buffer
                rwkvmobile_runtime_free_response_buffer(bufferCopy)
            }
            
            // Check if generation is complete
            if isGenerating == 0 || buffer.eos_found != 0 {
                break
            }
            
            // Sleep for 100ms
            Thread.sleep(forTimeInterval: 0.1)
            timeout -= 1
        }
        
        if timeout == 0 {
            NSLog("[RWKV] Generation timeout")
            rwkvmobile_runtime_stop_generation(rt, modelId)
        }
        
        NSLog("[RWKV] Generated text: \(generatedText)")
        
        // Get performance metrics
        let decodeSpeed = rwkvmobile_runtime_get_avg_decode_speed(rt, modelId)
        let prefillSpeed = rwkvmobile_runtime_get_avg_prefill_speed(rt, modelId)
        NSLog("[RWKV] Decode speed: \(decodeSpeed) tokens/s, Prefill speed: \(prefillSpeed) tokens/s")
        
        return generatedText.isEmpty ? nil : generatedText
    }
    
    /// Get top-k token predictions for a single token
    /// Automatically fixes malformed UTF-8 by inferring next token and combining raw bytes
    /// - Parameters:
    ///   - prompt: Input text
    ///   - topK: Number of top candidates to return
    /// - Returns: Array of candidate strings
    public func getTopKPredictions(prompt: String, topK: Int32 = 5) -> [String] {
        guard isModelLoaded, let rt = runtime, modelId >= 0 else {
            NSLog("[RWKV] Model not loaded")
            return []
        }
        
        NSLog("[RWKV] Getting top-\(topK) predictions for: \(prompt)")
        
        guard let resultsPtr = rwkvmobile_runtime_gen_completion_singletoken_topk(
            rt,
            modelId,
            prompt,
            topK
        ) else {
            NSLog("[RWKV] Failed to get predictions")
            return []
        }
        
        // Step 1: Read RAW bytes for each token (before String conversion)
        var rawTokens: [(bytes: Data, decoded: String?)] = []
        var index = 0
        while let tokenPtr = resultsPtr[index] {
            let len = strlen(tokenPtr)
            let bytes = Data(bytes: tokenPtr, count: len)
            let decoded = String(data: bytes, encoding: .utf8)
            rawTokens.append((bytes: bytes, decoded: decoded))
            index += 1
        }
        
        NSLog("[RWKV] Got \(rawTokens.count) raw tokens")
        
        // Step 2: Process each token
        var candidates: [String] = []
        let promptData = Data(prompt.utf8)
        
        for (i, token) in rawTokens.enumerated() {
            if let str = token.decoded {
                // Case 1: Valid UTF-8, use directly
                candidates.append(str)
            } else {
                // Case 2: Invalid UTF-8, infer next token and combine raw bytes
                let hexStr = token.bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
                NSLog("[RWKV][fix] Token [\(i+1)] invalid UTF-8 (bytes: \(hexStr)), inferring next token...")
                
                // Build: prompt_bytes + malformed_bytes + null_terminator
                var extendedPrompt = promptData
                extendedPrompt.append(token.bytes)
                extendedPrompt.append(0)
                
                let fixed: String? = extendedPrompt.withUnsafeBytes { buf -> String? in
                    guard let ptr = buf.baseAddress?.assumingMemoryBound(to: CChar.self) else { return nil }
                    
                    guard let nextResultsPtr = rwkvmobile_runtime_gen_completion_singletoken_topk(
                        rt, modelId, ptr, 1
                    ) else { return nil }
                    
                    guard let nextTokenPtr = nextResultsPtr[0] else { return nil }
                    let nextLen = strlen(nextTokenPtr)
                    let nextBytes = Data(bytes: nextTokenPtr, count: nextLen)
                    
                    // Combine raw bytes
                    var combined = token.bytes
                    combined.append(nextBytes)
                    
                    let nextHex = nextBytes.map { String(format: "%02X", $0) }.joined(separator: " ")
                    NSLog("[RWKV][fix] Combining: \(hexStr) + \(nextHex)")
                    
                    return String(data: combined, encoding: .utf8)
                }
                
                if let fixedStr = fixed {
                    NSLog("[RWKV][fix] ✓ Fixed: '\(fixedStr)'")
                    candidates.append(fixedStr)
                } else {
                    NSLog("[RWKV][fix] ✗ Cannot fix token [\(i+1)], discarding")
                }
            }
        }
        
        NSLog("[RWKV] Final: \(candidates.count) valid candidates")
        return candidates
    }
    
    /// Clear the model state
    public func clearState() {
        guard isModelLoaded, let rt = runtime, modelId >= 0 else { return }
        
        let result = rwkvmobile_runtime_clear_state(rt, modelId)
        if result == 0 {
            NSLog("[RWKV] State cleared")
        } else {
            NSLog("[RWKV] Failed to clear state, error: \(result)")
        }
    }
    
    /// Set sampler parameters
    public func setSamplerParams(temperature: Float, topK: Int32, topP: Float) {
        guard isModelLoaded, let rt = runtime, modelId >= 0 else { return }
        
        var params = sampler_params(
            temperature: temperature,
            top_k: topK,
            top_p: topP
        )
        rwkvmobile_runtime_set_sampler_params(rt, modelId, params)
        
        NSLog("[RWKV] Sampler params updated: temp=\(temperature), topK=\(topK), topP=\(topP)")
    }
    
    /// Set penalty parameters
    public func setPenaltyParams(presencePenalty: Float, frequencyPenalty: Float, penaltyDecay: Float) {
        guard isModelLoaded, let rt = runtime, modelId >= 0 else { return }
        
        var params = penalty_params(
            presence_penalty: presencePenalty,
            frequency_penalty: frequencyPenalty,
            penalty_decay: penaltyDecay
        )
        rwkvmobile_runtime_set_penalty_params(rt, modelId, params)
        
        NSLog("[RWKV] Penalty params updated")
    }
}

