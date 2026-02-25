# 🧪 如何测试 "猫有两只耳" Prompt

## ✅ 已自动启用测试

测试已经配置好了！当你运行键盘应用时，RWKV模型加载成功后会自动测试 "猫有两只耳" 这个prompt。

## 运行步骤

1. **构建并运行键盘应用**
   - 在Xcode中选择键盘target
   - 点击运行（⌘R）

2. **打开键盘**
   - 在设置中启用你的键盘
   - 在任何应用中打开键盘

3. **查看测试结果**
   - 在Xcode底部的控制台（Console）中查看
   - 搜索 `[RWKV]` 可以过滤相关日志

## ✨ UTF-8 乱码自动修复

新增功能：当检测到乱码字符（� 或 ♦）时，会自动尝试组合下一个token修复。

你可能会看到这样的修复日志：

```
[RWKV][fix] 检测到乱码字符: '�' (hex: efbfbd)，尝试组合修复
[RWKV][fix] ✓ 修复成功: '�' + '朵' → '朵'
```

这样原本会被丢弃的乱码候选词就能正确显示了！

详细说明请查看：`UTF8_FIX.md`

## 预期输出

你会看到类似这样的日志：

```
[RWKV][init] 开始加载 RWKV 模型...
[RWKV] Model loaded successfully
[RWKV][init] ✅ 模型加载成功，准备就绪

[RWKV] ========================================
[RWKV] 测试特定Prompt
[RWKV] ========================================
[RWKV] ✅ 模型加载成功

[RWKV] 📝 测试Prompt: '猫有两只耳'
[RWKV] ----------------------------------------
[RWKV] 1️⃣ 获取Top-K预测（下一个token）:
[RWKV] Getting predictions for: 猫有两只耳
[RWKV] Full prompt with history: 猫有两只耳
[RWKV] Got 50 predictions: ["朵", "个", ",", ...]
[RWKV] 预测数量: 50
[RWKV] 前10个预测:
[RWKV]   [1] '朵'
[RWKV]   [2] '个'
[RWKV]   [3] ','
[RWKV]   [4] '只'
[RWKV]   [5] '和'
[RWKV]   [6] '四'
[RWKV]   [7] '。'
[RWKV]   [8] '一'
[RWKV]   [9] '三'
[RWKV]   [10] '、'

[RWKV] 2️⃣ 生成文本补全（多个tokens）:
[RWKV] 补全结果: '朵，两只眼睛，四条腿'
[RWKV] 完整文本: '猫有两只耳朵，两只眼睛，四条腿'

[RWKV] ========================================
[RWKV] ✅ Prompt测试完成
[RWKV] ========================================
```

## 测试结果解读

### 1️⃣ Top-K预测
显示模型认为 "猫有两只耳" 后面最可能出现的**下一个字**：
- 最可能是 "朵"（完成"耳朵"这个词）
- 其次是 "个"、","、"只" 等

### 2️⃣ 文本补全
显示模型生成的**连续文本**：
- 模型会继续补全整个句子
- 例如："朵，两只眼睛，四条腿"（描述猫的特征）

## 测试其他Prompt

如果想测试其他prompt，编辑 `RimeContext+RWKV.swift` 第97行：

```swift
// 改成你想测试的文本
RWKVInferenceManager.testPrompt("你想测试的文本")
```

例如：
```swift
RWKVInferenceManager.testPrompt("今天天气")
RWKVInferenceManager.testPrompt("我喜欢")
RWKVInferenceManager.testPrompt("人工智能")
```

## 关闭测试

如果不想每次都运行测试，注释掉这一行：

```swift
// RWKVInferenceManager.testPrompt("猫有两只耳")
```

## 提示

- 📱 测试只会在模型加载成功后运行一次
- 🔍 使用Xcode控制台的搜索功能（⌘F）搜索 `[RWKV]` 可以快速找到相关日志
- 📊 如果想看更详细的模型推理信息，可以在代码中增加日志级别
- ⏱️ 第一次运行时模型加载可能需要几秒钟，请耐心等待
