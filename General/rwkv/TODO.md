# RWKV 集成 TODO 清单

## ⚠️ 关键步骤（必须完成）

### 1. 获取 iOS 版本的静态库 🔴 **最高优先级**

当前的 `.a` 文件是 macOS 架构，无法在 iOS 上使用。

**选项 A：自行编译**
```bash
# 克隆项目
git clone https://github.com/daquexian/RWKV-Mobile.git
cd RWKV-Mobile

# 编译 iOS arm64 版本
# （具体步骤请参考项目 README）
```

**选项 B：寻找预编译版本**
- 检查 RWKV Mobile 的 Releases 页面
- 在 Issues 中询问
- 搜索社区资源

### 2. 在 Xcode 中完成项目配置

#### 2.1 配置桥接头文件

- [ ] 打开 Hamster.xcodeproj
- [ ] 选择 **HamsterKeyboard** target
- [ ] Build Settings → Objective-C Bridging Header
- [ ] 设置为：`$(PROJECT_DIR)/General/rwkv/Hamster-Bridging-Header.h`

#### 2.2 添加 Swift 文件

将以下文件添加到项目（勾选 HamsterKeyboard target）：
- [ ] `General/rwkv/RWKVInference.swift`
- [ ] `General/rwkv/RWKVInferenceManager.swift`  
- [ ] `General/Rime/RimeContext+RWKV.swift`

#### 2.3 链接静态库

Build Phases → Link Binary With Libraries → 添加：
- [ ] `librwkv_mobile.a` （iOS 版本）
- [ ] `libncnn.a` （iOS 版本）
- [ ] `libMLXModelFFI.a` （iOS 版本）

#### 2.4 添加资源文件

Build Phases → Copy Bundle Resources → 添加：
- [ ] `rwkv-ime_L6D512_260107.gguf`
- [ ] `rwkv_vocab_ime.txt`

#### 2.5 配置搜索路径

Build Settings → 添加：
- [ ] Header Search Paths: `$(PROJECT_DIR)/General/rwkv`
- [ ] Library Search Paths: `$(PROJECT_DIR)/General/rwkv`

### 3. 编译和测试

- [ ] 选择 HamsterKeyboard scheme
- [ ] 编译（Cmd+B）
- [ ] 检查编译错误
- [ ] 在真机上测试
- [ ] 验证 RWKV 推理功能

## 📋 可选优化（按优先级）

### 短期优化

- [ ] 添加 RWKV 功能开关到设置
- [ ] 添加模型加载状态指示器
- [ ] 优化错误提示信息
- [ ] 添加性能监控日志

### 中期优化

- [ ] 实现预测结果缓存
- [ ] 优化内存使用
- [ ] 添加用户反馈机制
- [ ] 支持自定义 top-K 数量

### 长期优化

- [ ] 支持模型在线下载
- [ ] 支持多模型切换
- [ ] 添加模型更新功能
- [ ] 收集使用数据和反馈

## ✅ 已完成

- ✅ C API 头文件
- ✅ Swift 桥接头文件
- ✅ RWKVInference 引擎封装
- ✅ RWKVInferenceManager 管理器
- ✅ RimeContext 扩展
- ✅ KeyboardViewController 集成
- ✅ 文档和检查脚本
- ✅ 代码集成到 Rime 流程

## 🔍 验证清单

编译成功后，检查以下功能：

- [ ] 键盘可以正常启动
- [ ] 查看日志：是否看到 `[RWKV] Model loaded successfully`
- [ ] 输入拼音，选择候选词
- [ ] 查看日志：是否看到 `[RWKV] Getting predictions for: ...`
- [ ] 候选词列表是否出现带 "AI" 标记的预测词
- [ ] 选择 RWKV 预测的词，是否正常上屏
- [ ] 清空输入，RWKV 状态是否正确重置

## 📚 参考文档

- **详细配置指南：** `README_RWKV_INTEGRATION.md`
- **集成状态报告：** `INTEGRATION_STATUS.md`
- **配置检查脚本：** `check_rwkv_setup.sh`

## 🆘 遇到问题？

1. 运行检查脚本：
   ```bash
   ./General/rwkv/check_rwkv_setup.sh
   ```

2. 查看详细文档：
   ```bash
   open General/rwkv/README_RWKV_INTEGRATION.md
   ```

3. 查看 Xcode 控制台日志，搜索 `[RWKV]`

4. 检查架构是否匹配：
   ```bash
   lipo -info General/rwkv/librwkv_mobile.a
   ```

---

**开始时间：** 2026-02-11  
**预计完成：** 获取 iOS 静态库后 1-2 小时
