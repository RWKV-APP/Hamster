# 修复链接错误 - 添加系统框架

## 🔴 问题

编译时出现大量 "Undefined symbol" 错误：
- `_BNNSFilterApplyTwoInput`
- `_OBJC_CLASS_$_MLModel`
- `_cblas_sgemm$NEWLAPACK`
- `_vDSP_maxv`
- 等等...

## ✅ 原因

RWKV 静态库依赖 Apple 系统框架，但这些框架还没有链接到项目。

## 🔧 解决步骤

### 步骤 1：打开 Build Phases

1. 在 Xcode 中选择 **HamsterKeyboard** target
2. 点击顶部的 **Build Phases** 标签

### 步骤 2：添加系统框架

1. 展开 **"Link Binary With Libraries"** 部分
2. 点击底部的 **"+"** 按钮
3. 在搜索框中输入框架名称并添加

### 步骤 3：需要添加的框架

**必需的框架（按顺序添加）：**

1. ✅ **Accelerate.framework**
   - 搜索: `Accelerate`
   - 作用: 包含 BNNS、vDSP、BLAS、LAPACK
   - 重要性: ⭐⭐⭐ 最关键

2. ✅ **CoreML.framework**
   - 搜索: `CoreML`
   - 作用: 机器学习模型支持
   - 重要性: ⭐⭐⭐ 最关键

3. ✅ **Foundation.framework**
   - 搜索: `Foundation`
   - 作用: 基础类库
   - 重要性: ⭐⭐（通常已经自动添加）

**可选的框架（如果还有错误再添加）：**

4. **Metal.framework**
   - 搜索: `Metal`
   - 作用: GPU 加速

5. **MetalPerformanceShaders.framework**
   - 搜索: `MetalPerformanceShaders`
   - 作用: GPU 上的性能优化计算

### 步骤 4：验证

添加完成后，"Link Binary With Libraries" 列表应该包含：

```
✓ Accelerate.framework
✓ CoreML.framework
✓ Foundation.framework
✓ librwkv_mobile.a
✓ libncnn.a
✓ libMLXModelFFI.a
```

### 步骤 5：重新编译

1. Clean Build Folder: **Cmd + Shift + K**
2. Build: **Cmd + B**

## 📊 操作示意

```
Xcode 窗口
├─ 左侧：项目导航器
├─ 中间：选择 HamsterKeyboard target
└─ 右侧：
    ├─ General 标签
    ├─ Build Settings 标签
    └─ Build Phases 标签 ← 点击这里
         ├─ Dependencies
         ├─ Compile Sources
         ├─ Link Binary With Libraries ← 展开这个
         │   ├─ [+] ← 点击加号
         │   ├─ Accelerate.framework ← 添加
         │   ├─ CoreML.framework ← 添加
         │   ├─ librwkv_mobile.a
         │   └─ ...
         └─ Copy Bundle Resources
```

## 🎯 预期结果

添加框架后，所有 "Undefined symbol" 错误应该消失，编译成功！

## ⚠️ 常见问题

### Q: 找不到框架

**A:** 确保：
- 选择的是 **HamsterKeyboard** target（不是 Hamster）
- 在搜索框中输入完整的框架名称
- Xcode 版本足够新（支持 iOS 13.0+）

### Q: 添加后还有错误

**A:** 尝试：
1. Clean Build Folder (Cmd + Shift + K)
2. 删除 DerivedData：
   ```bash
   rm -rf ~/Library/Developer/Xcode/DerivedData/Hamster-*
   ```
3. 重启 Xcode
4. 重新编译

### Q: 添加了 Accelerate 还报 BNNS 错误

**A:** Accelerate 框架包含 BNNS，应该能解决。如果不行：
- 检查 Deployment Target 是否设置为 iOS 13.0+
- 确认选择的是正确的 target

## 📚 框架说明

### Accelerate.framework

Apple 的高性能计算框架，包含：
- **BNNS** - Basic Neural Network Subroutines（神经网络）
- **vDSP** - Digital Signal Processing（信号处理）
- **BLAS** - Basic Linear Algebra Subprograms（线性代数）
- **LAPACK** - Linear Algebra Package（线性代数包）

### CoreML.framework

Apple 的机器学习框架：
- 支持训练好的 ML 模型
- 提供 MLModel 类
- 优化的推理性能

---

**完成这些步骤后，编译应该就能通过了！** 🚀
