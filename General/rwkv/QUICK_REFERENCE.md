# RWKV 上下文累积 - 快速参考

## 核心概念

**每次RWKV推理都使用完整的历史上下文**

用户选择的所有词（Rime候选词 + RWKV联想词）都会被拼接成prompt送给模型。

## 示例

```
用户选择: "你好" → "世界" → "今天" → "天气"
下次推理prompt: "你好世界今天天气"
```

## API

### 记录选择的词
```swift
RWKVInferenceManager.shared.recordSelectedWord("你好")
```

### 获取历史
```swift
let history = RWKVInferenceManager.shared.getHistory()
// 返回: ["你好", "世界", ...]
```

### 清除历史
```swift
RWKVInferenceManager.shared.clearHistory()
```

### 基于历史推理
```swift
// 传入空字符串，仅使用历史
let predictions = RWKVInferenceManager.shared.getPredictions(for: "", topK: 50)
```

## 自动管理

✅ **自动记录**：在 `selectCandidateIndex()` 中自动调用  
✅ **自动清除**：在 `rimeContext.reset()` 中自动调用  
✅ **线程安全**：所有操作都是线程安全的

## 完整流程

1. 用户选择候选词 → 自动记录到历史
2. RWKV推理 → 自动使用历史构建prompt
3. 返回联想词 → 用户继续选择
4. 重复步骤1-3，历史不断累积
5. 用户重置输入 → 历史自动清除

## 日志

所有操作都有日志输出，搜索 `[RWKV]` 即可查看：

```
[RWKV] 已记录选择词到历史: ["你好"]
[RWKV] Full prompt with history: 你好
[RWKV] 已记录选择词到历史: ["你好", "世界"]
[RWKV] Full prompt with history: 你好世界
```

## 测试

```swift
RWKVInferenceManager.runTest()
```

查看完整的测试流程和日志输出。

## 相关文件

- `RWKVInferenceManager.swift` - 核心实现
- `KeyboardViewController.swift` - 集成点
- `RimeContext+RWKV.swift` - RWKV扩展
- `CONTEXT_ACCUMULATION.md` - 详细文档
- `CONTEXT_FLOW.md` - 流程验证
- `IMPLEMENTATION_SUMMARY.md` - 实现总结
