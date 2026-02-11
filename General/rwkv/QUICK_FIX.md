# RWKV 编译错误快速修复

## 问题描述

编译时出现大量 "Cannot find type 'rwkvmobile_xxx' in scope" 错误。

## 根本原因

C 库的头文件没有正确导入到 Swift 项目中。

## 解决方案（选择其一）

### ✅ 方案 1：配置桥接头文件（推荐 - 最简单）

1. 打开 **Hamster.xcodeproj**
2. 在左侧导航栏选择项目根节点
3. 选择 **HamsterKeyboard** target
4. 点击 **Build Settings** 标签
5. 在搜索框输入：`Bridging`
6. 找到 **Objective-C Bridging Header**
7. 双击输入：
   ```
   $(PROJECT_DIR)/General/rwkv/Hamster-Bridging-Header.h
   ```
8. 按 **Cmd + B** 重新编译

**截图参考位置：**
```
Hamster.xcodeproj
  └─ HamsterKeyboard (target)
       └─ Build Settings
            └─ Objective-C Bridging Header
                 └─ 填入路径
```

### ✅ 方案 2：使用模块映射（更优雅）

如果方案 1 不行，试试这个：

1. 打开 **Hamster.xcodeproj**
2. 选择 **HamsterKeyboard** target
3. 进入 **Build Settings**
4. 搜索 **Import Paths**
5. 在 **Import Paths** 中添加：
   ```
   $(PROJECT_DIR)/General/rwkv
   ```
6. 搜索 **Other Swift Flags**
7. 添加：
   ```
   -Xcc -fmodule-map-file=$(PROJECT_DIR)/General/rwkv/module.modulemap
   ```
8. 重新编译

## 验证步骤

编译后，检查日志中是否还有 "Cannot find" 错误。如果没有，说明配置成功！

## 如果还是报错

### 1. 检查文件是否存在

```bash
# 在终端运行
ls -l General/rwkv/rwkv_mobile.h
ls -l General/rwkv/Hamster-Bridging-Header.h
ls -l General/rwkv/module.modulemap
```

应该都能看到文件。

### 2. 检查库中的符号

```bash
# 检查库是否正确
nm -g General/rwkv/librwkv_mobile.a | grep "rwkvmobile_runtime_init"
```

应该看到类似：`0000000000012345 T _rwkvmobile_runtime_init`

### 3. 清理构建缓存

在 Xcode 中：
1. 按 **Cmd + Shift + K** (Clean Build Folder)
2. 关闭 Xcode
3. 删除 DerivedData：
   ```bash
   rm -rf ~/Library/Developer/Xcode/DerivedData/Hamster-*
   ```
4. 重新打开 Xcode 并编译

### 4. 检查架构问题

**重要：** 当前的静态库是 macOS 架构，可能无法在 iOS 上编译！

检查架构：
```bash
lipo -info General/rwkv/librwkv_mobile.a
```

如果看到 "Mach-O" 但不是 "iOS"，则需要 iOS 版本的库。

## 临时跳过 RWKV 功能

如果暂时想跳过 RWKV 功能，可以注释掉相关代码：

### 文件 1: `KeyboardViewController.swift`

注释掉第 249 行：
```swift
// self.rimeContext.initializeRWKV()
```

### 文件 2: `KeyboardViewController.swift`

注释掉第 586-589 行：
```swift
// if handled && !selectedText.isEmpty {
//   self.rimeContext.updateSuggestionsWithRWKV(after: selectedText)
// }
```

### 文件 3: `RimeContext.swift`

注释掉第 47 行：
```swift
// resetRWKVState()
```

然后从项目中移除这些文件（右键 -> Remove Reference）：
- `RWKVInference.swift`
- `RWKVInferenceManager.swift`
- `RimeContext+RWKV.swift`

## 联系支持

如果以上方法都不行，请提供：
1. Xcode 版本
2. macOS 版本
3. 完整的编译错误日志
4. `lipo -info General/rwkv/librwkv_mobile.a` 的输出

---

**最快解决方案：** 使用方案 1（配置桥接头文件）
