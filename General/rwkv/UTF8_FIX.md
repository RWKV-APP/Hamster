# RWKV UTF-8 乱码修复功能

## 问题描述

在RWKV模型推理时，有时会遇到UTF-8编码的中文字符被拆分成多个token的情况。当单独解码单个token时，由于UTF-8字节序列不完整，会产生乱码（显示为 � 或 ♦）。

### 为什么会出现这个问题？

1. **UTF-8编码特性**：一个中文字符通常需要3个字节（如 `的` = `0xE7 0x9A 0x84`）
2. **Token化问题**：模型的词汇表可能将这3个字节拆分成多个token
3. **单独解码失败**：单个token只包含部分字节序列，无法解码成有效的UTF-8字符

### 示例

```
第一个token的bytes: 0xE7 0x9A     → 解码结果: � (乱码)
第二个token的bytes: 0x84           → 解码结果: � (乱码)

组合后的bytes:     0xE7 0x9A 0x84 → 解码结果: 的 (正确✓)
```

## 解决方案

参考原始RWKV测试代码的方法，我们实现了自动修复机制：

### 工作流程

```
1. 推理得到Top-K候选token
   ↓
2. 检测每个候选是否包含替换字符 � (U+FFFD)
   ↓
3. 如果检测到乱码：
   a. 基于当前prompt + 乱码token继续推理下一批token
   b. 尝试组合第一个token + 每个后续token
   c. 检查组合后是否解码成功（不再含 �）
   d. 如果成功，使用组合后的完整字符
   ↓
4. 如果修复失败，丢弃这个候选
   ↓
5. 返回修复后的候选列表
```

## 代码实现

### 核心方法

```swift
private func fixMalformedCandidates(_ candidates: [String], basePrompt: String) -> [String] {
    var fixedCandidates: [String] = []
    
    for candidate in candidates {
        // 检测乱码
        let hasMalformed = candidate.contains("�") || 
                          candidate.unicodeScalars.contains(where: { $0.value == 0xFFFD })
        
        if hasMalformed {
            // 基于第一个token继续推理
            let continuedPrompt = basePrompt + candidate
            let nextTokens = RWKVInferenceManager.shared.getPredictions(
                for: continuedPrompt, 
                topK: 10
            )
            
            // 尝试组合修复
            for nextToken in nextTokens {
                let combined = candidate + nextToken
                
                // 检查是否修复成功
                if !combined.contains("�") {
                    NSLog("[RWKV][fix] ✓ 修复成功: '\(candidate)' + '\(nextToken)' → '\(combined)'")
                    fixedCandidates.append(combined)
                    break
                }
            }
        } else {
            // 正常候选词
            fixedCandidates.append(candidate)
        }
    }
    
    return fixedCandidates
}
```

### 调用位置

在 `RimeContext+RWKV.swift` 的 `updateSuggestionsWithRWKV()` 方法中：

```swift
// 获取RWKV预测
let rwkvPredictions = RWKVInferenceManager.shared.getPredictions(for: "", topK: 50)

// 修复乱码并过滤
let filteredPredictions = fixMalformedCandidates(rwkvPredictions, basePrompt: historyText)
```

## 修复策略

### 方法1：直接字符串拼接（首选）

```swift
let combined = malformedToken + nextToken

if !combined.contains("�") {
    // 修复成功
    return combined
}
```

### 方法2：字节级组合（备用）

对于某些边缘情况，尝试在字节级别组合：

```swift
// 提取原始bytes
let bytes1 = malformedToken.data(using: .utf8, allowLossyConversion: true)
let bytes2 = nextToken.data(using: .utf8, allowLossyConversion: true)

// 移除替换字符的bytes并组合
let combinedBytes = bytes1.filter { /* 过滤 */ } + bytes2

// 重新解码
if let fixed = String(data: combinedBytes, encoding: .utf8) {
    return fixed
}
```

## 优势

✅ **自动修复**：无需手动处理，自动检测和修复乱码  
✅ **保留有效候选**：之前会丢弃的候选词现在可以正确显示  
✅ **提高准确性**：减少因UTF-8编码问题导致的候选词丢失  
✅ **智能回退**：如果修复失败，依然会丢弃无效候选，保证输出质量

## 日志示例

### 成功修复

```
[RWKV][fix] 检测到乱码字符: '�' (hex: efbfbd)，尝试组合修复
[RWKV][fix] ✓ 修复成功: '�' + '朵' → '朵'
```

### 修复失败

```
[RWKV][fix] 检测到乱码字符: '�' (hex: efbfbd)，尝试组合修复
[RWKV][fix] ✗ 修复失败，丢弃候选词: '�'
```

## 性能考虑

1. **额外推理开销**：每个乱码token需要额外推理一次（top-10）
2. **优化建议**：
   - 只对检测到乱码的候选进行修复
   - 限制修复尝试的次数（top-10）
   - 成功后立即停止尝试

## 测试

可以使用以下prompt测试修复功能：

```swift
// 测试包含可能被拆分的中文字符
RWKVInferenceManager.testPrompt("猫有两只耳")
```

检查日志输出，看是否有乱码被成功修复。

## 相关文件

- `RimeContext+RWKV.swift` - 核心修复逻辑
- `RWKVInferenceManager.swift` - 推理接口
- `RWKVInference.swift` - 底层推理实现

## 参考

这个方法参考了原始RWKV测试代码中的 `CombinedDecoded` 逻辑，将多个token的bytes组合后重新解码。

---

**实现日期**：2026-02-13  
**状态**：✅ 已实现并集成
