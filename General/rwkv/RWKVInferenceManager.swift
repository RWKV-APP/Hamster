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
    
    // History of selected association words for context accumulation
    private var selectedWords: [String] = []
    private let historyQueue = DispatchQueue(label: "com.hamster.rwkv.history")
    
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
                    temperature: 0.6,    // Slightly creative
                    topK: 5,            // Consider top 10 tokens
                    topP: 0.6            // Nucleus sampling
                )
                
                engine.setPenaltyParams(
                    presencePenalty: 0.5,     // Slight penalty for repeating
                    frequencyPenalty: 0.5,    // Slight penalty for frequent tokens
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
    
    /// Get RWKV predictions
    /// UTF-8 fix is handled at the engine level (RWKVInference.getTopKPredictions)
    public func getPredictions(for text: String, topK: Int32 = 50) -> [String] {
        guard isModelLoaded, let engine = rwkv else {
            NSLog("[RWKV] Engine not ready")
            return []
        }
        
        let fullPrompt = buildPromptWithHistory(currentText: text)
        
        guard !fullPrompt.isEmpty else {
            NSLog("[RWKV] No input text or history, skipping prediction")
            return []
        }
        
        let history = getHistory()
        print("[RWKV] ── 推理请求 ──")
        print("[RWKV] 历史词: \(history)")
        print("[RWKV] 当前输入: '\(text)'")
        print("[RWKV] 完整Prompt: '\(fullPrompt)'")
        print("[RWKV] TopK: \(topK)")
        print("[RWKV] ──────────────")
        
        let candidates = engine.getTopKPredictions(prompt: fullPrompt, topK: topK)
        
        // Filter special tokens
        let filtered = candidates.filter { candidate in
            if candidate.contains("<EOD>") || candidate.contains("<EOS>") || 
               candidate.contains("<PAD>") || candidate.contains("<UNK>") ||
               candidate.contains("<|im_start|>") || candidate.contains("<|im_end|>") {
                return false
            }
            if candidate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return false
            }
            return true
        }
        
        NSLog("[RWKV] Predictions: \(filtered.count) valid")
        return filtered
    }
    
    /// Get RWKV predictions using a direct prompt (bypasses history-building)
    public func getPredictionsWithPrompt(_ prompt: String, topK: Int32 = 50) -> [String] {
        guard isModelLoaded, let engine = rwkv else {
            NSLog("[RWKV] Engine not ready")
            return []
        }
        
        guard !prompt.isEmpty else {
            NSLog("[RWKV] Empty prompt, skipping prediction")
            return []
        }
        
        print("[RWKV] ── 推理请求(直接prompt) ──")
        print("[RWKV] Prompt: '\(prompt)'")
        print("[RWKV] TopK: \(topK)")
        print("[RWKV] ──────────────")
        
        let candidates = engine.getTopKPredictions(prompt: prompt, topK: topK)
        
        let filtered = candidates.filter { candidate in
            if candidate.contains("<EOD>") || candidate.contains("<EOS>") ||
               candidate.contains("<PAD>") || candidate.contains("<UNK>") ||
               candidate.contains("<|im_start|>") || candidate.contains("<|im_end|>") {
                return false
            }
            if candidate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return false
            }
            return true
        }
        
        NSLog("[RWKV] Predictions: \(filtered.count) valid")
        return filtered
    }
    
    /// Generate longer text completion
    /// - Parameters:
    ///   - text: Current input text
    ///   - maxLength: Maximum tokens to generate
    /// - Returns: Generated text or nil
    public func generateCompletion(for text: String, maxLength: Int32 = 5) -> String? {
        guard isModelLoaded, let engine = rwkv else {
            NSLog("[RWKV] Engine not ready")
            return nil
        }
        
        guard !text.isEmpty else {
            return nil
        }
        
        // Build prompt with accumulated history
        let fullPrompt = buildPromptWithHistory(currentText: text)
        NSLog("[RWKV] Generating completion with history, full prompt: \(fullPrompt)")
        
        return engine.generateCompletion(prompt: fullPrompt, maxTokens: maxLength)
    }
    
    /// Clear model state
    public func resetState() {
        rwkv?.clearState()
        NSLog("[RWKV] State cleared")
    }
    
    // MARK: - History Management
    
    /// Record a selected association word to history
    /// - Parameter word: The word that was selected by user
    public func recordSelectedWord(_ word: String) {
        historyQueue.sync {
            selectedWords.append(word)
            NSLog("[RWKV] Recorded selected word: \(word), history count: \(selectedWords.count)")
        }
    }
    
    /// Clear the history of selected words
    public func clearHistory() {
        historyQueue.sync {
            selectedWords.removeAll()
            NSLog("[RWKV] History cleared")
        }
    }
    
    /// Get the current history of selected words
    /// - Returns: Array of previously selected words
    public func getHistory() -> [String] {
        historyQueue.sync {
            return selectedWords
        }
    }
    
    /// Build prompt with accumulated history
    /// - Parameter currentText: Current input text
    /// - Returns: Full prompt combining history and current text
    private func buildPromptWithHistory(currentText: String) -> String {
        return historyQueue.sync {
            if selectedWords.isEmpty {
                return currentText
            }
            
            // Combine all selected words with current text
            let historyContext = selectedWords.joined(separator: "")
            let fullPrompt = historyContext + currentText
            return fullPrompt
        }
    }
    
    // MARK: - Testing
    
    /// Internal method to get raw predictions for testing
    private func getRawPredictions(prompt: String, topK: Int32) -> [String] {
        guard isModelLoaded, let engine = rwkv else {
            return []
        }
        return engine.getTopKPredictions(prompt: prompt, topK: topK)
    }
    
    /// Run a test to verify RWKV functionality with context accumulation
    /// This test simulates the complete user flow including both Rime and RWKV selections
    public static func runTest() {
        NSLog("[RWKV] ========================================")
        NSLog("[RWKV] 开始测试完整上下文累积功能")
        NSLog("[RWKV] ========================================")
        
        let manager = RWKVInferenceManager.shared
        
        manager.loadModelAsync { success in
            guard success else {
                NSLog("[RWKV] ❌ 测试失败：模型未加载")
                return
            }
            
            NSLog("[RWKV] ✅ 模型加载成功")
            NSLog("")
            
            // Simulate complete user interaction flow
            
            // Step 1: User types "nihao" and selects Rime candidate "你好"
            NSLog("[RWKV] 【步骤1】用户输入拼音 'nihao'，选择Rime候选词 '你好'")
            manager.recordSelectedWord("你好")
            NSLog("[RWKV] 记录选择 → 历史: \(manager.getHistory())")
            
            // RWKV inference after first selection
            let predictions1 = manager.getPredictions(for: "", topK: 5)
            NSLog("[RWKV] RWKV推理 → prompt='你好', 预测: \(predictions1)")
            NSLog("")
            
            // Step 2: User selects RWKV prediction "世界"
            NSLog("[RWKV] 【步骤2】用户选择RWKV联想词 '世界'")
            manager.recordSelectedWord("世界")
            NSLog("[RWKV] 记录选择 → 历史: \(manager.getHistory())")
            
            // RWKV inference after second selection
            let predictions2 = manager.getPredictions(for: "", topK: 5)
            NSLog("[RWKV] RWKV推理 → prompt='你好世界', 预测: \(predictions2)")
            NSLog("")
            
            // Step 3: User selects RWKV prediction "今天"
            NSLog("[RWKV] 【步骤3】用户选择RWKV联想词 '今天'")
            manager.recordSelectedWord("今天")
            NSLog("[RWKV] 记录选择 → 历史: \(manager.getHistory())")
            
            // RWKV inference after third selection
            let predictions3 = manager.getPredictions(for: "", topK: 5)
            NSLog("[RWKV] RWKV推理 → prompt='你好世界今天', 预测: \(predictions3)")
            NSLog("")
            
            // Step 4: User selects RWKV prediction "天气"
            NSLog("[RWKV] 【步骤4】用户选择RWKV联想词 '天气'")
            manager.recordSelectedWord("天气")
            NSLog("[RWKV] 记录选择 → 历史: \(manager.getHistory())")
            
            // RWKV inference after fourth selection
            let predictions4 = manager.getPredictions(for: "", topK: 5)
            NSLog("[RWKV] RWKV推理 → prompt='你好世界今天天气', 预测: \(predictions4)")
            NSLog("")
            
            // Step 5: User selects RWKV prediction "不错"
            NSLog("[RWKV] 【步骤5】用户选择RWKV联想词 '不错'")
            manager.recordSelectedWord("不错")
            NSLog("[RWKV] 记录选择 → 历史: \(manager.getHistory())")
            
            // Final RWKV inference
            let predictions5 = manager.getPredictions(for: "", topK: 5)
            NSLog("[RWKV] RWKV推理 → prompt='你好世界今天天气不错', 预测: \(predictions5)")
            NSLog("")
            
            // Test completion with full history
            NSLog("[RWKV] 【测试补全】基于完整历史生成补全")
            if let completion = manager.generateCompletion(for: "", maxLength: 5) {
                NSLog("[RWKV] 生成补全 → prompt='你好世界今天天气不错', 结果: '\(completion)'")
            }
            NSLog("")
            
            // Clear history
            NSLog("[RWKV] 【重置】清除历史")
            let finalHistory = manager.getHistory()
            NSLog("[RWKV] 清除前历史: \(finalHistory)")
            manager.clearHistory()
            NSLog("[RWKV] 清除后历史: \(manager.getHistory())")
            NSLog("")
            
            NSLog("[RWKV] ========================================")
            NSLog("[RWKV] ✅ 测试完成")
            NSLog("[RWKV] 总结：用户选择了 \(finalHistory.count) 个词，最终prompt为 '\(finalHistory.joined())'")
            NSLog("[RWKV] ========================================")
        }
    }
    
    /// Test a specific prompt to see RAW model output (no filtering)
    /// - Parameter prompt: The prompt text to test
    public static func testPrompt(_ prompt: String) {
        print("\n[RWKV TEST] 开始测试 prompt: '\(prompt)'")
        
        let manager = RWKVInferenceManager.shared
        
        manager.loadModelAsync { success in
            guard success else {
                print("\n[RWKV TEST] ❌ 测试失败：模型未加载\n")
                return
            }
            
            print("[RWKV TEST] ✅ 模型加载成功")
            
            // Clear any existing history
            manager.clearHistory()
            print("[RWKV TEST] 历史已清除")
            
            // Get RAW predictions - 直接获取原始输出，无任何过滤
            print("[RWKV TEST] ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            print("[RWKV TEST] 开始推理...")
            print("[RWKV TEST] Prompt: '\(prompt)'")
            print("[RWKV TEST] Top-K: 5")
            print("[RWKV TEST] ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            
            let startTime = CFAbsoluteTimeGetCurrent()
            
            let predictions = manager.getRawPredictions(prompt: prompt, topK: 50)
            let elapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
            
            print("[RWKV TEST] ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            print("[RWKV TEST] ✅ 推理完成")
            print("[RWKV TEST] ⏱️  耗时: \(String(format: "%.1f", elapsed)) ms")
            print("[RWKV TEST] 📊 返回数量: \(predictions.count)")
            print("[RWKV TEST] ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            
            // Build result string
            var result = "\n"
            result += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"
            result += "🧪 RWKV 模型测试结果\n"
            result += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"
            result += "\n"
            result += "📝 输入Prompt: '\(prompt)'\n"
            result += "⏱️  推理耗时: \(String(format: "%.1f", elapsed)) ms\n"
            result += "📊 预测数量: \(predictions.count)\n"
            result += "\n"
            
            if predictions.count > 0 {
                result += "🏆 所有预测结果 (Top 5):\n"
                result += "─────────────────────────────────────────────────\n"
                for (i, pred) in predictions.enumerated() {
                    let displayPred = pred.isEmpty ? "(空)" : pred
                    
                    // 检查各种问题
                    var markers: [String] = []
                    if pred.contains("�") { markers.append("�乱码") }
                    if pred.contains("♦") { markers.append("♦") }
                    if pred.contains("<") || pred.contains(">") { markers.append("特殊token") }
                    if pred.isEmpty { markers.append("空") }
                    
                    // 显示十六进制
                    let hexStr = pred.data(using: .utf8)?.map { String(format: "%02X", $0) }.joined(separator: " ") ?? ""
                    
                    let markerStr = markers.isEmpty ? "" : " ⚠️[\(markers.joined(separator: ", "))]"
                    result += "  [\(String(format: "%2d", i+1))] '\(displayPred)' (hex: \(hexStr))\(markerStr)\n"
                }
                result += "\n"
                
                // Analysis
                result += "📈 预测分析:\n"
                result += "─────────────────────────────────────────────────\n"
                let hasMalformed = predictions.contains { $0.contains("�") || $0.unicodeScalars.contains(where: { $0.value == 0xFFFD }) }
                let hasSpecialTokens = predictions.contains { $0.contains("<") || $0.contains(">") || $0.contains("|") }
                let hasEmptyTokens = predictions.contains { $0.isEmpty }
                result += "  • 包含乱码 (�): \(hasMalformed ? "是 ⚠️" : "否 ✓")\n"
                result += "  • 包含特殊token: \(hasSpecialTokens ? "是 ⚠️" : "否 ✓")\n"
                result += "  • 包含空token: \(hasEmptyTokens ? "是 ⚠️" : "否 ✓")\n"
                
                if predictions.count > 0 {
                    let avgLength = predictions.map { $0.count }.reduce(0, +) / predictions.count
                    result += "  • 平均token长度: \(avgLength) 字符\n"
                    
                    // 统计中文字符
                    let chineseCount = predictions.filter { 
                        $0.unicodeScalars.contains(where: { scalar in
                            (0x4E00...0x9FFF).contains(scalar.value)
                        })
                    }.count
                    result += "  • 包含中文的候选: \(chineseCount)/\(predictions.count)\n"
                }
                result += "\n"
                
                // Most likely completion
                if let firstPred = predictions.first {
                    result += "💡 最可能的补全:\n"
                    result += "─────────────────────────────────────────────────\n"
                    result += "  '\(prompt)\(firstPred)'\n"
                    result += "\n"
                }
                
                // Check if "朵" is in the predictions
                if predictions.contains("朵") {
                    let index = predictions.firstIndex(of: "朵")!
                    result += "✅ 找到 '朵' 在第 \(index + 1) 位\n\n"
                } else {
                    result += "⚠️  预测中没有找到 '朵'\n\n"
                }
                
            } else {
                result += "⚠️  没有预测结果\n\n"
            }
            
            result += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"
            result += "✅ 测试完成\n"
            result += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"
            
            // Print as single output to avoid log truncation
            print(result)
        }
    }
    
    /// Quick test method - simplified for debugging
    public static func quickTest() {
        print("\n🚀 RWKV 快速测试开始\n")
        testPrompt("猫有两只耳")
    }
}
