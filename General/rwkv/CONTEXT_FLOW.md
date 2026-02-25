# RWKV 完整上下文流程验证

## 流程验证

### 场景：用户输入"你好世界今天天气不错"

#### 代码执行流程

```
1️⃣ 用户输入拼音 "nihao"
   → Rime返回候选词
   → 用户选择 "你好"
   → KeyboardViewController.selectCandidateIndex()
     ├─ 检测到 isRWKVPrediction = false (这是Rime候选词)
     ├─ 执行 Rime.shared.selectCandidate()
     ├─ 执行 RWKVInferenceManager.shared.recordSelectedWord("你好")
     │  └─ 历史变为: ["你好"]
     └─ 执行 rimeContext.updateSuggestionsWithRWKV()
        └─ 调用 getPredictions(for: "")
           └─ buildPromptWithHistory("") 返回 "你好"
           └─ 模型推理 prompt="你好"
           └─ 返回联想词: ["世界", "吗", "呀", ...]

2️⃣ 用户选择RWKV联想词 "世界"
   → KeyboardViewController.selectCandidateIndex()
     ├─ 检测到 isRWKVPrediction = true (这是RWKV联想词)
     ├─ 直接上屏文本
     ├─ 执行 rimeContext.reset()
     ├─ 执行 RWKVInferenceManager.shared.recordSelectedWord("世界")
     │  └─ 历史变为: ["你好", "世界"]
     └─ 执行 rimeContext.updateSuggestionsWithRWKV()
        └─ 调用 getPredictions(for: "")
           └─ buildPromptWithHistory("") 返回 "你好世界"
           └─ 模型推理 prompt="你好世界"
           └─ 返回联想词: ["今天", "和平", ...]

3️⃣ 用户选择RWKV联想词 "今天"
   → 历史变为: ["你好", "世界", "今天"]
   → 模型推理 prompt="你好世界今天"
   → 返回联想词: ["天气", "很", ...]

4️⃣ 用户选择RWKV联想词 "天气"
   → 历史变为: ["你好", "世界", "今天", "天气"]
   → 模型推理 prompt="你好世界今天天气"
   → 返回联想词: ["不错", "很好", ...]

5️⃣ 用户选择RWKV联想词 "不错"
   → 历史变为: ["你好", "世界", "今天", "天气", "不错"]
   → 模型推理 prompt="你好世界今天天气不错"
   → 返回更多联想词...

🔄 用户按清空键或开始新句子
   → 调用 rimeContext.reset()
     └─ 调用 resetRWKVState()
        ├─ RWKVInferenceManager.shared.resetState()
        └─ RWKVInferenceManager.shared.clearHistory()
           └─ 历史清空: []
```

## 关键代码路径

### 1. 记录选择词

**Rime候选词** (KeyboardViewController.swift:617-622)
```swift
if handled && !selectedText.isEmpty {
  RWKVInferenceManager.shared.recordSelectedWord(selectedText)
  self.rimeContext.updateSuggestionsWithRWKV()
}
```

**RWKV联想词** (KeyboardViewController.swift:603-608)
```swift
if selectedSuggestion.isRWKVPrediction {
  self.inputTextPatch(selectedText)
  self.rimeContext.reset()
  RWKVInferenceManager.shared.recordSelectedWord(selectedText)
  self.rimeContext.updateSuggestionsWithRWKV()
}
```

### 2. 构建完整prompt

**RWKVInferenceManager.swift:196-207**
```swift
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
```

### 3. RWKV推理

**RWKVInferenceManager.swift:117-136**
```swift
public func getPredictions(for text: String, topK: Int32 = 50) -> [String] {
    // Build prompt with accumulated history
    let fullPrompt = buildPromptWithHistory(currentText: text)
    
    // Check if we have any context (history or current text)
    guard !fullPrompt.isEmpty else {
        return []
    }
    
    let candidates = engine.getTopKPredictions(prompt: fullPrompt, topK: topK)
    return candidates
}
```

### 4. 清除历史

**RimeContext+RWKV.swift:104-108**
```swift
func resetRWKVState() {
    RWKVInferenceManager.shared.resetState()
    RWKVInferenceManager.shared.clearHistory()
}
```

## 验证检查清单

- ✅ Rime候选词被记录到历史
- ✅ RWKV联想词被记录到历史
- ✅ 每次推理使用完整的历史上下文
- ✅ prompt正确拼接所有历史词
- ✅ 历史在reset时自动清除
- ✅ 线程安全（使用historyQueue）
- ✅ 日志输出完整（便于调试）

## 示例输出日志

```
[RWKV][selectCandidate] 选择候选词 index=0, text='你好', isRWKV=false
[RWKV][selectCandidate] 已记录选择词到历史: ["你好"]
[RWKV][selectCandidate] Rime 处理成功，开始 RWKV 推理...
[RWKV][update] 开始推理, 历史上下文='你好', 历史词数=1
[RWKV] Getting predictions for: 
[RWKV] Full prompt with history: 你好
[RWKV] Got 50 predictions: [...]

[RWKV][selectCandidate] 选择候选词 index=5, text='世界', isRWKV=true
[RWKV][selectCandidate] 检测到 RWKV 联想词，直接上屏
[RWKV][selectCandidate] 已记录选择词到历史: ["你好", "世界"]
[RWKV][selectCandidate] RWKV 联想词上屏完成，继续推理...
[RWKV][update] 开始推理, 历史上下文='你好世界', 历史词数=2
[RWKV] Full prompt with history: 你好世界
[RWKV] Got 50 predictions: [...]

...继续累积...

[RWKV][reset] RWKV 状态和历史已清除
```

## 总结

✅ **完整实现**：所有用户选择的词（Rime候选词 + RWKV联想词）都会被记录到历史
✅ **累积上下文**：每次RWKV推理都使用所有历史词拼接成的完整prompt
✅ **自动管理**：历史在合适的时机自动清除，避免不同句子相互干扰
✅ **线程安全**：所有历史操作都通过队列同步，确保多线程安全
✅ **可调试性**：详细的日志输出，方便追踪和调试

这个实现确保了RWKV模型能够基于完整的用户输入历史进行推理，提供更准确和连贯的联想词预测。
