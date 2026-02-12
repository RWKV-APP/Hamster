//
//  RimeContext+RWKV.swift
//  Hamster
//
//  RWKV inference integration for RimeContext
//

import Foundation
import Combine

extension RimeContext {
    
    // 过滤无效的 RWKV 候选词
    private func filterRWKVCandidates(_ candidates: [String]) -> [String] {
        return candidates.filter { candidate in
            // 过滤掉包含 � (Unicode替换字符) 的候选词
            if candidate.contains("�") {
                NSLog("[RWKV][filter] 过滤掉包含Unicode替换字符的候选词: '\(candidate)'")
                return false
            }
            // 过滤掉特殊标记
            if candidate.contains("<EOD>") || candidate.contains("<EOS>") || 
               candidate.contains("<PAD>") || candidate.contains("<UNK>") {
                NSLog("[RWKV][filter] 过滤掉包含特殊标记的候选词: '\(candidate)'")
                return false
            }
            // 过滤掉空字符串
            if candidate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                NSLog("[RWKV][filter] 过滤掉空候选词")
                return false
            }
            return true
        }
    }
    
    /// Add RWKV predictions to current suggestions
    /// - Parameter selectedText: The text that was just selected
    func updateSuggestionsWithRWKV(after selectedText: String) {
        NSLog("[RWKV][update] 开始推理, 输入文本='\(selectedText)', 模型状态=\(RWKVInferenceManager.shared.isReady ? "就绪" : "未就绪")")
        
        // Get RWKV predictions based on the selected text
        let startTime = CFAbsoluteTimeGetCurrent()
        let rwkvPredictions = RWKVInferenceManager.shared.getPredictions(for: selectedText, topK: 50)
        let elapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
        
        NSLog("[RWKV][update] 推理完成, 耗时=%.1fms, 原始结果数量=\(rwkvPredictions.count)", elapsed)
        
        guard !rwkvPredictions.isEmpty else {
            NSLog("[RWKV][update] 无预测结果返回")
            return
        }
        
        // Print each raw prediction
        for (i, prediction) in rwkvPredictions.enumerated() {
            NSLog("[RWKV][update] 原始预测[\(i)]: '\(prediction)'")
        }
        
        // Filter invalid candidates
        let filteredPredictions = filterRWKVCandidates(rwkvPredictions)
        NSLog("[RWKV][update] 过滤后结果数量=\(filteredPredictions.count)")
        
        guard !filteredPredictions.isEmpty else {
            NSLog("[RWKV][update] 过滤后无有效预测结果")
            return
        }
        
        // Print filtered predictions
        for (i, prediction) in filteredPredictions.enumerated() {
            NSLog("[RWKV][update] 有效预测[\(i)]: '\(prediction)'")
        }
        
        // Convert RWKV predictions to HamsterSuggestion format
        var rwkvSuggestions: [HamsterSuggestion] = []
        for (index, prediction) in filteredPredictions.enumerated() {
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
            } else {
                NSLog("[RWKV][init] ❌ 模型加载失败: \(RWKVInferenceManager.shared.lastError ?? "未知错误")")
            }
        }
    }
    
    /// Reset RWKV state when starting a new sentence
    func resetRWKVState() {
        RWKVInferenceManager.shared.resetState()
    }
}
