# Migration Guide - 重构后的 API 变更

## API 变更

### 创建实例
```dart
// 旧 API
final llm = await MnnLlm.createInstance(modelPath, config: MnnLlmConfig(...));

// 新 API
final llm = await MnnLlm.create(modelPath, config: MnnConfig(...));
```

### 配置类重命名
```dart
// 旧
MnnLlmConfig(tmpPath: '/path')

// 新
MnnConfig(mmap: '/path')
```

### 方法名保持不变
```dart
// 这些方法没有变化
await llm.chat('hello');
await llm.chatSync('hello');
await llm.reset();
await llm.release();
```

## 新增功能

### Diffusion (图像生成)
```dart
// 创建 Diffusion 实例
final diffusion = await MnnDiffusion.create('/path/to/diffusion/model');

// 生成图像
final imagePath = await diffusion.generate(
  'a beautiful sunset over mountains',
  '/path/to/output.png',
);

// 监听进度
diffusion.progressStream.listen((progress) {
  print('Progress: ${progress.progress * 100}% - ${progress.status}');
});

// 释放
await diffusion.release();
```

## 重要变更

### 1. Prompt 格式
**必须传递纯文本，不要使用 JSON**

```dart
// ✅ 正确
llm.chat('hello')

// ❌ 错误（会导致崩溃）
llm.chat(jsonEncode({'role': 'user', 'content': 'hello'}))
```

### 2. 配置参数命名
统一使用驼峰命名（与 MNN 引擎一致）：
- `topP` (不是 `top_p`)
- `topK` (不是 `top_k`)  
- `minP` (不是 `min_p`)
- `mixedSamplers` (不是 `mixed_samplers`)

### 3. 线程安全
所有方法都是异步的，内部自动处理线程调度。不需要手动管理线程。

## Breaking Changes

### 配置类
- `MnnLlmConfig` → `MnnConfig`
- `tmpPath` → `mmap`
- 新增 `samplerType`, `mixedSamplers` 等参数

### 方法名
- `createInstance()` → `create()`

## 迁移步骤

1. 更新依赖
```yaml
dependencies:
  mnn_llm:
    path: ../mnn_llm  # 使用新版本
```

2. 更新代码
```bash
# 全局搜索替换
MnnLlm.createInstance → MnnLlm.create
MnnLlmConfig → MnnConfig
tmpPath: → mmap:
```

3. 移除 JSON 编码
```dart
// 如果之前使用了 jsonEncode，移除它
- final prompt = jsonEncode({'content': text});
- llm.chat(prompt)
+ llm.chat(text)
```

4. 重新测试
```bash
flutter clean
flutter pub get
flutter run
```

## 向后兼容性

此次重构**不向后兼容**，因为：
- API 方法名变更
- 配置类重命名
- Prompt 格式要求变更

建议一次性迁移所有代码。

## 性能改进

### 1. 更快的模型加载
新版本完全使用 MNN Demo 的代码，加载速度更快，内存占用更少。

### 2. 更稳定的推理
直接使用经过充分测试的 Demo 代码，避免了之前的崩溃问题。

### 3. 支持 Diffusion
新增图像生成功能，无需额外插件。

## 获取帮助

- 查看 `ARCHITECTURE.md` 了解架构细节
- 查看 `README.md` 了解完整 API 文档
- 查看 `example/` 目录了解使用示例

