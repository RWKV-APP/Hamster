# 修复 Swift 并发链接错误

## 🔴 错误信息

```
Undefined symbol: _swift_coroFrameAlloc
Linker command failed with exit code 1
```

## ✅ 原因

静态库 `librwkv_mobile.a` 使用了 Swift 并发特性（async/await），但链接器没有正确链接 Swift 并发运行时库。

## 🔧 解决方案（按顺序尝试）

### 方案 1：添加链接器标志（最简单）

**在 Xcode 中：**

1. 选择 **HamsterKeyboard** target
2. 点击 **Build Settings** 标签
3. 在搜索框输入：`Other Linker Flags`
4. 找到 **Other Linker Flags** 行
5. 双击该行的值列
6. 点击 **+** 按钮添加以下标志（逐个添加）：

```
-Xlinker
-no_warn_duplicate_libraries
```

或者添加：

```
-lswift_Concurrency
```

7. 按 **Done**
8. 重新编译：**Cmd + Shift + K** → **Cmd + B**

### 方案 2：更新部署目标

Swift 并发在 iOS 15.0+ 有更好的支持。

1. 选择 **HamsterKeyboard** target
2. 进入 **Build Settings**
3. 搜索：`iOS Deployment Target`
4. 将值改为：**15.0** 或更高
5. 重新编译

### 方案 3：添加 C++ 标准库

有时候需要 C++ 运行时库：

**在 Build Settings → Other Linker Flags 添加：**

```
-lc++
```

或者：

```
-lstdc++
```

### 方案 4：检查并添加 Swift 库

确保在 **Build Phases → Link Binary With Libraries** 中有：

```
✓ libswift_Concurrency.tbd (系统库)
✓ libswiftCore.tbd (系统库)
```

添加方法：
1. 点击 **+**
2. 搜索 `libswift_Concurrency.tbd`
3. 添加（如果列表中有的话）

### 方案 5：禁用 Library Evolution

有时候 Library Evolution 会导致链接问题：

1. 进入 **Build Settings**
2. 搜索：`Library Evolution`
3. 将 **Build Libraries for Distribution** 设置为 **No**

## 📋 完整的链接器标志示例

如果需要手动添加多个标志，完整列表应该类似：

```
Other Linker Flags:
  -Xlinker
  -no_warn_duplicate_libraries
  -lc++
```

## 🎯 验证步骤

1. Clean Build Folder: **Cmd + Shift + K**
2. 删除 DerivedData:
   ```bash
   rm -rf ~/Library/Developer/Xcode/DerivedData/Hamster-*
   ```
3. 重新打开 Xcode
4. Build: **Cmd + B**

## ⚠️ 如果所有方案都不行

### 最后的选择：检查库的架构

静态库可能是用不兼容的 Swift 版本编译的。

检查库的详细信息：

```bash
cd /Users/chenqi/Hamster
nm -g General/rwkv/librwkv_mobile.a | grep swift | head -20
```

如果看到很多 `swift` 相关的符号，说明库确实使用了 Swift。

### 联系库的作者

如果库是从 macOS 端复制过来的，可能需要：
1. 用 iOS 目标重新编译
2. 确保编译时使用的 Swift 版本匹配
3. 确保没有启用不兼容的 Swift 特性

## 💡 临时解决方案：使用 Objective-C 包装

如果链接问题无法解决，可以创建一个 Objective-C 包装层来调用 C API，避免 Swift 并发问题。

---

**推荐先尝试方案 1 和方案 2！** 🚀
