# RWKV 推理集成指南

## 概述

本文档说明如何将 RWKV 模型集成到 Hamster 输入法中，实现选择候选词后的智能预测功能。

## 文件说明

### 核心文件

1. **rwkv_mobile.h** - C API 头文件
   - 定义 RWKV 库的 C 接口
   - 包含所有必需的数据结构和函数声明

2. **Hamster-Bridging-Header.h** - Swift 桥接头文件
   - 将 C API 暴露给 Swift 代码
   - 需要在 Xcode 项目中配置

3. **RWKVInference.swift** - RWKV 推理引擎封装
   - 封装底层 C API
   - 提供 Swift 友好的接口

4. **RWKVInferenceManager.swift** - 推理管理器
   - 单例模式管理 RWKV 模型
   - 异步加载模型
   - 提供预测和补全功能

5. **RimeContext+RWKV.swift** - RimeContext 扩展
   - 将 RWKV 集成到 Rime 上下文
   - 管理候选词更新

### 依赖文件

1. **librwkv_mobile.a** - RWKV 主库
2. **libncnn.a** - NCNN 推理库
3. **libMLXModelFFI.a** - MLX 模型 FFI 库
4. **rwkv-ime_L6D512_260107.gguf** - RWKV 模型文件
5. **rwkv_vocab_ime.txt** - 词汇表文件

## Xcode 项目配置步骤

### 1. 添加桥接头文件

1. 打开 **Hamster.xcodeproj**
2. 选择 **Hamster** target（主应用）和 **HamsterKeyboard** target（键盘扩展）
3. 在 **Build Settings** 中搜索 "Bridging Header"
4. 设置 **Objective-C Bridging Header** 为：
   ```
   $(PROJECT_DIR)/General/rwkv/Hamster-Bridging-Header.h
   ```

### 2. 添加静态库

#### 方法 A：通过项目导航器添加

1. 在 Xcode 项目导航器中，右键点击项目根目录
2. 选择 **Add Files to "Hamster"...**
3. 导航到 `General/rwkv/` 目录
4. 选择以下文件（勾选 "Copy items if needed"）：
   - `librwkv_mobile.a`
   - `libncnn.a`
   - `libMLXModelFFI.a`
5. 在 **Add to targets** 中选择：
   - **Hamster** (主应用)
   - **HamsterKeyboard** (键盘扩展)

#### 方法 B：通过 Build Phases 添加

1. 选择 **Hamster** target
2. 进入 **Build Phases** 标签
3. 展开 **Link Binary With Libraries**
4. 点击 **+** 按钮
5. 点击 **Add Other...** -> **Add Files...**
6. 选择三个 `.a` 文件

对 **HamsterKeyboard** target 重复相同步骤。

### 3. 配置 Header Search Paths

1. 选择 target（Hamster 或 HamsterKeyboard）
2. 进入 **Build Settings**
3. 搜索 "Header Search Paths"
4. 添加以下路径（设置为 recursive）：
   ```
   $(PROJECT_DIR)/General/rwkv
   ```

### 4. 配置 Library Search Paths

1. 在 **Build Settings** 中搜索 "Library Search Paths"
2. 添加：
   ```
   $(PROJECT_DIR)/General/rwkv
   ```

### 5. 添加资源文件

1. 在项目导航器中右键点击 **Hamster** 或 **HamsterKeyboard** 组
2. 选择 **Add Files to "Hamster"...**
3. 选择：
   - `rwkv-ime_L6D512_260107.gguf`
   - `rwkv_vocab_ime.txt`
4. **重要**：确保在 **Target Membership** 中勾选：
   - **HamsterKeyboard** (键盘扩展，必须)
   - **Hamster** (主应用，可选)

### 6. 验证资源文件

1. 选择 **HamsterKeyboard** target
2. 进入 **Build Phases**
3. 展开 **Copy Bundle Resources**
4. 确认包含：
   - `rwkv-ime_L6D512_260107.gguf`
   - `rwkv_vocab_ime.txt`

如果没有，手动添加它们。

### 7. 添加 Swift 文件到项目

确保以下文件已添加到项目并勾选正确的 target：

**主应用和键盘扩展都需要：**
- `RWKVInference.swift`
- `RWKVInferenceManager.swift`
- `RimeContext+RWKV.swift`

**检查方法：**
1. 在项目导航器中选择文件
2. 查看右侧的 **File Inspector**
3. 在 **Target Membership** 区域，勾选：
   - **HamsterKeyboard** ✓

### 8. 配置编译器标志（如果需要）

如果遇到链接错误，可能需要添加以下设置：

1. **Build Settings** -> **Other Linker Flags**
   - 添加：`-lstdc++`（如果库使用 C++）
   - 添加：`-lc++`（替代方案）

2. **Build Settings** -> **Enable Bitcode**
   - 设置为 **No**（静态库可能不支持 bitcode）

### 9. iOS 架构检查

**重要提示：** 当前的 `.a` 文件只包含 **macOS arm64** 架构。

检查架构：
```bash
lipo -info General/rwkv/librwkv_mobile.a
# 输出：Non-fat file: ... is architecture: arm64
```

**需要做的：**
1. 从原始项目重新编译，生成 iOS 架构的库：
   - `arm64`（真机）
   - `arm64-simulator`（模拟器，可选）
   
2. 或者创建 universal binary：
   ```bash
   lipo -create \
     librwkv_mobile_ios.a \
     librwkv_mobile_simulator.a \
     -output librwkv_mobile.a
   ```

## 使用说明

### 初始化

RWKV 模型会在键盘加载时自动初始化：

```swift
// 在 KeyboardViewController.swift 的 setupRime() 中
self.rimeContext.initializeRWKV()
```

### 候选词选择后的推理

当用户选择候选词时，系统会自动调用 RWKV 推理：

```swift
// 在 selectCandidateIndex() 中
if handled && !selectedText.isEmpty {
  self.rimeContext.updateSuggestionsWithRWKV(after: selectedText)
}
```

### 手动测试

在主应用中测试 RWKV 功能：

```swift
RWKVInferenceManager.runTest()
```

## 功能特性

1. **异步加载** - 不阻塞键盘启动
2. **单例模式** - 全局共享一个模型实例
3. **智能预测** - 根据选中的候选词预测下一个词
4. **状态管理** - 自动清理和重置状态
5. **标记识别** - RWKV 预测的候选词显示 "AI" 标记

## 工作流程

1. 用户在输入法中输入拼音
2. Rime 引擎返回候选词列表
3. 用户选择一个候选词
4. 触发 `selectCandidateIndex()`
5. 调用 `updateSuggestionsWithRWKV(after: selectedText)`
6. RWKV 引擎基于选中的文字返回预测
7. 预测结果添加到候选词列表末尾
8. UI 自动更新显示新的候选词

## 性能优化

1. **懒加载** - 仅在需要时加载模型
2. **后台队列** - 模型加载在后台线程进行
3. **状态复用** - 保持模型状态，避免重复初始化
4. **缓存策略** - 可以添加预测结果缓存（未实现）

## 故障排除

### 模型文件未找到

**错误：** `[RWKV] Model or vocab file not found in bundle`

**解决方案：**
1. 检查 `rwkv-ime_L6D512_260107.gguf` 是否在 **Copy Bundle Resources** 中
2. 检查 `rwkv_vocab_ime.txt` 是否在 **Copy Bundle Resources** 中
3. 确保文件名正确（包括大小写和扩展名）

### 链接错误

**错误：** `Undefined symbols for architecture arm64`

**解决方案：**
1. 检查静态库是否正确添加到 target
2. 检查 Library Search Paths 是否正确
3. 检查静态库的架构是否匹配（iOS 需要 iOS arm64，不是 macOS arm64）

### 桥接头文件错误

**错误：** `failed to import bridging header`

**解决方案：**
1. 检查桥接头文件路径是否正确
2. 检查 `rwkv_mobile.h` 是否存在
3. 检查 Header Search Paths 是否包含 `General/rwkv`

### 运行时崩溃

**错误：** 键盘启动时崩溃

**解决方案：**
1. 检查模型文件大小是否正确（~53MB）
2. 检查词汇表文件是否完整
3. 查看控制台日志，搜索 `[RWKV]` 标记
4. 确保有足够的内存（模型较大）

## 注意事项

1. **架构兼容性**：当前库仅支持 macOS arm64，需要重新编译 iOS 版本
2. **模型大小**：模型文件约 53MB，会增加应用体积
3. **内存占用**：模型加载后约占用 100-200MB 内存
4. **首次加载**：首次加载模型需要几秒钟时间
5. **权限问题**：确保键盘扩展有权限访问 bundle 资源

## 下一步

1. **重新编译库** - 生成 iOS 平台的静态库
2. **优化性能** - 添加预测缓存
3. **用户设置** - 添加开关控制 RWKV 功能
4. **更多模型** - 支持多个模型切换
5. **在线更新** - 支持模型在线下载和更新

## 参考资源

- [RWKV 项目](https://github.com/BlinkDL/RWKV-LM)
- [RWKV Mobile](https://github.com/daquexian/RWKV-Mobile)
- [iOS 静态库集成指南](https://developer.apple.com/library/archive/technotes/tn2435/)
