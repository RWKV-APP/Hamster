//
//  RWKVInferenceManager.swift
//  Hamster
//
//  RWKV inference manager for Hamster input method enhancement
//

import Foundation
import Combine

/// RWKV inference manager for input method prediction
public class RWKVInferenceManager: ObservableObject {
    
    // MARK: - Singleton
    
    public static let shared = RWKVInferenceManager()
    
    // MARK: - Properties
    
    private var rwkv: RWKVInference?
    private var isModelLoaded = false
    private let loadQueue = DispatchQueue(label: "com.hamster.rwkv.load", qos: .userInitiated)
    
    @Published public var isReady: Bool = false
    @Published public var lastError: String?
    
    // MARK: - Initialization
    
    private init() {
        // Private initializer for singleton
    }
    
    /// Initialize and load RWKV model asynchronously
    /// - Parameter completion: Callback when loading completes
    public func loadModelAsync(completion: ((Bool) -> Void)? = nil) {
        guard !isModelLoaded else {
            completion?(true)
            return
        }
        
        loadQueue.async { [weak self] in
            guard let self = self else { return }
            
            // Get model paths from app bundle
            guard let modelPath = Bundle.main.path(forResource: "rwkv-ime_L6D512_260107", ofType: "gguf"),
                  let vocabPath = Bundle.main.path(forResource: "rwkv_vocab_ime", ofType: "txt") else {
                NSLog("[RWKV] Model or vocab file not found in bundle")
                DispatchQueue.main.async {
                    self.lastError = "模型文件未找到"
                    completion?(false)
                }
                return
            }
            
            NSLog("[RWKV] Model path: \(modelPath)")
            NSLog("[RWKV] Vocab path: \(vocabPath)")
            
            // Create inference engine
            let engine = RWKVInference(modelPath: modelPath, vocabPath: vocabPath)
            
            // Load model
            let success = engine.loadModel()
            if success {
                // Set optimal parameters for input method prediction
                engine.setSamplerParams(
                    temperature: 0.8,    // Slightly creative
                    topK: 10,            // Consider top 10 tokens
                    topP: 0.9            // Nucleus sampling
                )
                
                engine.setPenaltyParams(
                    presencePenalty: 0.1,     // Slight penalty for repeating
                    frequencyPenalty: 0.1,    // Slight penalty for frequent tokens
                    penaltyDecay: 0.996       // Decay penalty over time
                )
                
                self.rwkv = engine
                self.isModelLoaded = true
                
                NSLog("[RWKV] Model loaded successfully")
                
                DispatchQueue.main.async {
                    self.isReady = true
                    self.lastError = nil
                    completion?(true)
                }
            } else {
                NSLog("[RWKV] Failed to load model")
                DispatchQueue.main.async {
                    self.lastError = "模型加载失败"
                    completion?(false)
                }
            }
        }
    }
    
    /// Unload the model and release resources
    public func unloadModel() {
        rwkv?.unloadModel()
        rwkv = nil
        isModelLoaded = false
        isReady = false
        NSLog("[RWKV] Model unloaded")
    }
    
    // MARK: - Prediction
    
    /// Get RWKV predictions based on current text
    /// - Parameters:
    ///   - text: Current input text
    ///   - topK: Number of predictions to return
    /// - Returns: Array of predicted candidates
    public func getPredictions(for text: String, topK: Int32 = 50) -> [String] {
        guard isModelLoaded, let engine = rwkv else {
            NSLog("[RWKV] Engine not ready")
            return []
        }
        
        guard !text.isEmpty else {
            return []
        }
        
        NSLog("[RWKV] Getting predictions for: \(text)")
        let candidates = engine.getTopKPredictions(prompt: text, topK: topK)
        NSLog("[RWKV] Got \(candidates.count) predictions: \(candidates)")
        
        return candidates
    }
    
    /// Generate longer text completion
    /// - Parameters:
    ///   - text: Current input text
    ///   - maxLength: Maximum tokens to generate
    /// - Returns: Generated text or nil
    public func generateCompletion(for text: String, maxLength: Int32 = 20) -> String? {
        guard isModelLoaded, let engine = rwkv else {
            NSLog("[RWKV] Engine not ready")
            return nil
        }
        
        guard !text.isEmpty else {
            return nil
        }
        
        return engine.generateCompletion(prompt: text, maxTokens: maxLength)
    }
    
    /// Clear model state
    public func resetState() {
        rwkv?.clearState()
        NSLog("[RWKV] State cleared")
    }
    
    // MARK: - Testing
    
    /// Run a test to verify RWKV functionality
    public static func runTest() {
        NSLog("[RWKV] Starting test...")
        
        let manager = RWKVInferenceManager.shared
        
        manager.loadModelAsync { success in
            guard success else {
                NSLog("[RWKV] Test failed: model not loaded")
                return
            }
            
            // Test predictions
            let testInput = "你好"
            let predictions = manager.getPredictions(for: testInput, topK: 50)
            NSLog("[RWKV] Test input: '\(testInput)'")
            NSLog("[RWKV] Test predictions: \(predictions)")
            
            // Test completion
            let testInput2 = "今天天气"
            if let completion = manager.generateCompletion(for: testInput2, maxLength: 10) {
                NSLog("[RWKV] Test completion: '\(testInput2)' -> '\(completion)'")
            }
            
            NSLog("[RWKV] Test completed")
        }
    }
}
