# RWKV 上下文累积功能

## 概述

实现了RWKV推理时的上下文累积功能，每次推理都会将之前所有选择过的联想词拼接在一起作为prompt送到模型里，从而提供更好的上下文理解和更准确的预测。

## 功能说明

### 核心机制

1. **历史记录存储**：维护一个选择词的历史数组
2. **上下文构建**：每次推理时，将历史词汇与当前输入拼接成完整prompt
3. **自动清除**：在输入重置时自动清除历史，避免不同句子之间的干扰

### 详细工作流程

```
【第一步：用户输入并选择Rime候选词】
用户输入拼音 "nihao"
    ↓
Rime返回候选词: ["你好", "泥好", ...]
    ↓
用户选择 "你好" (Rime候选词)
    ↓
记录到历史: ["你好"]
    ↓
RWKV推理(prompt: "你好") → 基于历史返回联想词: ["世界", "吗", "呀", ...]

【第二步：用户选择RWKV联想词】
用户选择联想词 "世界" (RWKV联想词)
    ↓
记录到历史: ["你好", "世界"]
    ↓
RWKV推理(prompt: "你好世界") → 基于累积上下文返回联想词: ["今天", "和平", ...]

【第三步：继续累积】
用户选择联想词 "今天"
    ↓
记录到历史: ["你好", "世界", "今天"]
    ↓
RWKV推理(prompt: "你好世界今天") → 返回联想词: ["天气", "很", ...]

【第四步：继续累积】
用户选择联想词 "天气"
    ↓
记录到历史: ["你好", "世界", "今天", "天气"]
    ↓
RWKV推理(prompt: "你好世界今天天气") → 返回联想词: ["不错", "很好", ...]

【第五步：继续累积】
用户选择联想词 "不错"
    ↓
记录到历史: ["你好", "世界", "今天", "天气", "不错"]
    ↓
RWKV推理(prompt: "你好世界今天天气不错") → 返回更多联想词...

【重置】
用户重置输入（按清空键等）
    ↓
清除历史: []
    ↓
下次从空历史开始
```

### 关键改进

**完整上下文累积**：
- ✅ **记录所有选择**：历史记录包含了用户所有选择过的词
  - Rime候选词：用户通过拼音输入选择的词（如"你好"）
  - RWKV联想词：RWKV模型推荐并被用户选择的词（如"世界"）
- ✅ **连续累积**：每次RWKV推理都基于**完整的历史上下文**
  - 例如：用户依次选择了"你好"、"世界"、"今天"、"天气"
  - 下次推理的prompt就是："你好世界今天天气"
- ✅ **自动管理**：历史在重置/清空时自动清除，避免不同句子之间相互干扰

**为什么需要包含用户输入的词？**
- 模型需要理解完整的语义上下文，不仅是联想词，也包括用户主动输入的词
- 例如用户输入"你好"然后选择联想词"世界"，模型需要知道完整的上下文是"你好世界"而不只是"世界"
- 这样才能提供更准确、更连贯的预测

## 代码修改

### 1. RWKVInferenceManager.swift

#### 新增属性
```swift
// History of selected association words for context accumulation
private var selectedWords: [String] = []
private let historyQueue = DispatchQueue(label: "com.hamster.rwkv.history")
```

#### 新增方法

**recordSelectedWord(_:)** - 记录用户选择的词
```swift
public func recordSelectedWord(_ word: String)
```

**clearHistory()** - 清除历史记录
```swift
public func clearHistory()
```

**getHistory()** - 获取当前历史
```swift
public func getHistory() -> [String]
```

**buildPromptWithHistory(currentText:)** - 构建包含历史的完整prompt（私有方法）
```swift
private func buildPromptWithHistory(currentText: String) -> String
```

#### 修改的方法

**getPredictions(for:topK:)** - 使用完整prompt进行推理
- 在推理前调用 `buildPromptWithHistory()` 构建完整prompt
- 日志输出包含历史的完整prompt

**generateCompletion(for:maxLength:)** - 使用完整prompt生成补全
- 在生成前调用 `buildPromptWithHistory()` 构建完整prompt
- 日志输出包含历史的完整prompt

### 2. KeyboardViewController.swift

在 `selectCandidateIndex(index:)` 方法中添加历史记录逻辑：

#### 选择RWKV联想词时
```swift
// Record the selected word to history for context accumulation
RWKVInferenceManager.shared.recordSelectedWord(selectedText)
NSLog("[RWKV][selectCandidate] 已记录选择词到历史: \(RWKVInferenceManager.shared.getHistory())")
// Continue RWKV inference based on accumulated history
self.rimeContext.updateSuggestionsWithRWKV()
```

#### 选择Rime候选词时
```swift
if handled && !selectedText.isEmpty {
  // Record the selected word to history for context accumulation
  RWKVInferenceManager.shared.recordSelectedWord(selectedText)
  NSLog("[RWKV][selectCandidate] 已记录选择词到历史: \(RWKVInferenceManager.shared.getHistory())")
  // Continue RWKV inference based on accumulated history
  self.rimeContext.updateSuggestionsWithRWKV()
}
```

### 3. RimeContext+RWKV.swift

#### 修改 `updateSuggestionsWithRWKV()` 方法
移除了 `after selectedText` 参数，改为直接使用累积的历史：

```swift
func updateSuggestionsWithRWKV() {
    let history = RWKVInferenceManager.shared.getHistory()
    let historyText = history.joined(separator: "")
    NSLog("[RWKV][update] 开始推理, 历史上下文='\(historyText)', 历史词数=\(history.count)")
    
    // Get RWKV predictions based on accumulated history only
    let rwkvPredictions = RWKVInferenceManager.shared.getPredictions(for: "", topK: 50)
    // ... rest of the code
}
```

#### 在 `resetRWKVState()` 方法中添加历史清除
```swift
func resetRWKVState() {
    RWKVInferenceManager.shared.resetState()
    RWKVInferenceManager.shared.clearHistory()
    NSLog("[RWKV][reset] RWKV 状态和历史已清除")
}
```

## 使用示例

### 完整使用流程

```swift
let manager = RWKVInferenceManager.shared

// === 第1步：用户输入拼音选择Rime候选词 ===
// 用户输入 "nihao"，Rime返回候选词，用户选择"你好"
manager.recordSelectedWord("你好")
// 历史: ["你好"]

// RWKV基于当前历史进行推理
let predictions1 = manager.getPredictions(for: "", topK: 50)
// Prompt: "你好"
// 返回: ["世界", "吗", "呀", ...]

// === 第2步：用户选择RWKV联想词 ===
// 用户点击联想词"世界"
manager.recordSelectedWord("世界")
// 历史: ["你好", "世界"]

// RWKV继续基于累积历史推理
let predictions2 = manager.getPredictions(for: "", topK: 50)
// Prompt: "你好世界"
// 返回: ["今天", "和平", ...]

// === 第3步：继续选择联想词 ===
manager.recordSelectedWord("今天")
// 历史: ["你好", "世界", "今天"]

let predictions3 = manager.getPredictions(for: "", topK: 50)
// Prompt: "你好世界今天"
// 返回: ["天气", "很", ...]

// === 第4步：再次选择 ===
manager.recordSelectedWord("天气")
// 历史: ["你好", "世界", "今天", "天气"]

let predictions4 = manager.getPredictions(for: "", topK: 50)
// Prompt: "你好世界今天天气"
// 返回: ["不错", "很好", ...]

// === 查看当前历史 ===
let history = manager.getHistory()
// ["你好", "世界", "今天", "天气"]

let fullContext = history.joined()
// "你好世界今天天气"

// === 重置时清除历史 ===
manager.clearHistory()
// 历史: []
```

### 测试代码

运行 `RWKVInferenceManager.runTest()` 方法查看完整的测试流程，包括：

1. 模拟用户选择Rime候选词"你好"
2. RWKV推理并返回联想词
3. 模拟用户依次选择联想词"世界"、"今天"、"天气"、"不错"
4. 每次选择后都进行新的RWKV推理，基于累积的完整上下文
5. 验证最终历史包含所有选择的词
6. 测试清除历史功能

测试会输出详细的日志，展示每一步的历史状态和推理prompt。

## 线程安全

所有历史记录操作都通过 `historyQueue` 进行同步，确保多线程环境下的安全性。

## 自动清除时机

历史记录会在以下情况自动清除：

1. 用户按下清空键（deleteInputKey）
2. 输入法重置（rimeContext.reset()）
3. 切换输入方案
4. 输入栏被清空

这确保了不同句子之间不会相互干扰，每个新句子都从干净的上下文开始。

## 优势

1. **更好的上下文理解**：模型能够理解完整的输入历史，提供更相关的预测
2. **提高准确性**：基于累积的上下文，预测结果更符合用户意图
3. **自然的对话流**：适合连续输入场景，如写作、聊天等
4. **自动管理**：历史记录自动清除，无需手动干预

## 注意事项

1. **上下文长度**：随着历史累积，prompt会变长，可能影响推理速度
2. **内存使用**：历史数组会占用一定内存，但在reset时会自动清空
3. **日志输出**：所有操作都有详细的日志，便于调试和追踪

## 未来优化方向

1. **限制历史长度**：可以考虑只保留最近N个词，避免prompt过长
2. **智能清除策略**：根据标点符号或语义边界智能清除历史
3. **历史权重**：对较早的历史词汇施加衰减权重
