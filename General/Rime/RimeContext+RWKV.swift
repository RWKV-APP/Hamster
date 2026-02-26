//
//  RimeContext+RWKV.swift
//  Hamster
//
//  RWKV inference integration for RimeContext
//

import Foundation
import Combine

extension RimeContext {
    /// Add RWKV predictions to current suggestions
    /// - Parameter context: The actual text before the cursor, used directly as the RWKV prompt.
    ///   When nil, falls back to the accumulated history.
    func updateSuggestionsWithRWKV(context: String? = nil) {
        let prompt: String
        if let ctx = context, !ctx.isEmpty {
            prompt = ctx
        } else {
            prompt = RWKVInferenceManager.shared.getHistory().joined(separator: "")
        }
        
        NSLog("[RWKV][update] 开始推理, prompt='\(prompt)', 模型状态=\(RWKVInferenceManager.shared.isReady ? "就绪" : "未就绪")")
        
        guard !prompt.isEmpty else {
            NSLog("[RWKV][update] prompt为空, 跳过推理")
            return
        }
        
        let startTime = CFAbsoluteTimeGetCurrent()
        let rwkvPredictions = RWKVInferenceManager.shared.getPredictionsWithPrompt(prompt, topK: 50)
        let elapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
        
        NSLog("[RWKV][update] 推理完成, 耗时=%.1fms, 结果数量=\(rwkvPredictions.count)", elapsed)
        
        guard !rwkvPredictions.isEmpty else {
            NSLog("[RWKV][update] 无预测结果返回")
            return
        }
        
        // Print predictions (already fixed by manager)
        for (i, prediction) in rwkvPredictions.enumerated() {
            NSLog("[RWKV][update] 预测[\(i)]: '\(prediction)'")
        }
        
        // Convert RWKV predictions to HamsterSuggestion format
        var rwkvSuggestions: [HamsterSuggestion] = []
        for (index, prediction) in rwkvPredictions.enumerated() {
            var suggestion = HamsterSuggestion(text: prediction)
            suggestion.index = suggestions.count + index  // Append after existing suggestions
            suggestion.isRWKVPrediction = true  // Mark as RWKV prediction
            suggestion.isAutocomplete = false
            rwkvSuggestions.append(suggestion)
        }
        
        // Append RWKV suggestions to existing suggestions
        let currentCount = suggestions.count
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.suggestions.append(contentsOf: rwkvSuggestions)
            NSLog("[RWKV][update] 候选词已更新: 原有\(currentCount)个 + RWKV \(rwkvSuggestions.count)个 = 共\(self.suggestions.count)个")
        }
    }
    
    /// Initialize RWKV model (call this when keyboard loads)
    func initializeRWKV() {
        NSLog("[RWKV][init] 开始加载 RWKV 模型...")
        RWKVInferenceManager.shared.loadModelAsync { success in
            if success {
                NSLog("[RWKV][init] ✅ 模型加载成功，准备就绪")
                
                // 测试特定prompt
                RWKVInferenceManager.testPrompt("猫有两只耳")
            } else {
                NSLog("[RWKV][init] ❌ 模型加载失败: \(RWKVInferenceManager.shared.lastError ?? "未知错误")")
            }
        }
    }
    
    /// Test a specific prompt
    /// - Parameter prompt: The prompt to test
    func testRWKVPrompt(_ prompt: String) {
        RWKVInferenceManager.testPrompt(prompt)
    }
    
    /// Reset RWKV state when starting a new sentence
    func resetRWKVState() {
        RWKVInferenceManager.shared.resetState()
        RWKVInferenceManager.shared.clearHistory()
        NSLog("[RWKV][reset] RWKV 状态和历史已清除")
    }
}
