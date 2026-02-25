# 测试特定Prompt

## 测试 "猫有两只耳"

### 方法1：在初始化时自动测试

编辑 `RimeContext+RWKV.swift` 文件，取消注释第97行：

```swift
func initializeRWKV() {
    NSLog("[RWKV][init] 开始加载 RWKV 模型...")
    RWKVInferenceManager.shared.loadModelAsync { success in
        if success {
            NSLog("[RWKV][init] ✅ 模型加载成功，准备就绪")
            
            // 取消下面的注释来测试特定prompt
            RWKVInferenceManager.testPrompt("猫有两只耳")  // ← 取消这行注释
        } else {
            NSLog("[RWKV][init] ❌ 模型加载失败: \(RWKVInferenceManager.shared.lastError ?? "未知错误")")
        }
    }
}
```

然后运行键盘应用，模型加载后会自动测试这个prompt。

### 方法2：在代码中手动调用

在任何地方添加以下代码：

```swift
// 确保模型已加载
RWKVInferenceManager.shared.loadModelAsync { success in
    if success {
        // 测试特定prompt
        RWKVInferenceManager.testPrompt("猫有两只耳")
    }
}
```

### 方法3：通过RimeContext调用

```swift
// 在键盘控制器中
self.rimeContext.testRWKVPrompt("猫有两只耳")
```

## 测试输出

测试会输出两种结果：

### 1. Top-K预测（下一个token）
显示模型预测的前50个候选词，例如：
```
[RWKV] 前10个预测:
[RWKV]   [1] '朵'
[RWKV]   [2] '个'
[RWKV]   [3] ','
[RWKV]   [4] '只'
[RWKV]   [5] '和'
...
```

### 2. 文本补全（多个tokens）
生成连续的文本补全，例如：
```
[RWKV] 补全结果: '朵，两只眼睛'
[RWKV] 完整文本: '猫有两只耳朵，两只眼睛'
```

## 测试日志示例

```
[RWKV] ========================================
[RWKV] 测试特定Prompt
[RWKV] ========================================
[RWKV] ✅ 模型加载成功

[RWKV] 📝 测试Prompt: '猫有两只耳'
[RWKV] ----------------------------------------
[RWKV] 1️⃣ 获取Top-K预测（下一个token）:
[RWKV] Getting predictions for: 猫有两只耳
[RWKV] Full prompt with history: 猫有两只耳
[RWKV] Got 50 predictions: [...]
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

## 修改测试参数

可以在 `testPrompt()` 调用中修改参数：

```swift
// 获取更多预测候选
let predictions = manager.getPredictions(for: "猫有两只耳", topK: 100)

// 生成更长的补全
let completion = manager.generateCompletion(for: "猫有两只耳", maxLength: 50)
```

## 查看日志

运行应用后，在Xcode控制台搜索 `[RWKV]` 可以看到所有相关日志输出。
