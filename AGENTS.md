# 项目开发约定

本项目是单 package、feature-first 的 Flutter Starter。简单页面可用 Page + Notifier；需要数据适配时使用 Repository，复杂协调出现后才提取 UseCase。

- Presentation 通过 application Provider 使用 Repository 合同，不导入 Data 实现；Core 不导入 Features。
- 保持单一 Retrofit/Dio 路径。`.asApi()` 只在直接调用 Retrofit 的 Data 边界使用一次；UI 通过 `context.failureMessage` 展示本地化 Failure。
- AuthSession 是唯一凭据写入者。保留候选 Token 验证、会话 revision 和串行持久化，避免旧请求覆盖新身份。
- 默认使用 Flutter 逻辑像素、局部内容限宽和系统字体缩放；公共提示复用 AppDialog 与现有 overlay。
- SDK 以 `.fvmrc` 为准；代码生成先 slang、后 build_runner，不手改生成文件。

按任务查阅：[架构](docs/ai/ARCHITECTURE.md)、[开发与派生](docs/ai/TEMPLATE_GUIDE.md)、[安全边界](docs/ai/SECURITY.md)。新增完整业务模块可使用 [Feature 技能](.agents/skills/flutter-arms-feature/SKILL.md)，普通小改无需启动脚手架。

常用入口：

```bash
bash tool/gen.sh
fvm dart format <修改的文件或目录>
fvm flutter analyze --fatal-infos
fvm flutter test <相关测试文件或目录>
fvm dart tool/gen_feature.dart --name task_notes --guard auth
fvm dart tool/verify_template.dart
```

派生验证用于模板工具或生成流程改动；原生、后端与发布验收按 [发布清单](docs/RELEASE_CHECKLIST.md) 选择产品承诺支持的平台。
