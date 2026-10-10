# Flutter Arms 派生与开发指南

## Codex 开发入口

项目约束在根 [AGENTS.md](../../AGENTS.md)，新增完整模块使用 [.agents/skills/flutter-arms-feature](../../.agents/skills/flutter-arms-feature/SKILL.md)。技能只按任务读取相关章节，不要求普通小改执行完整生成流程。错误处理边界见 [架构](ARCHITECTURE.md)，凭据与日志约束见 [安全边界](SECURITY.md)。

## 派生一次

保留一份模板来源记录，再使用 `fvm dart tool/rename.dart --name my_app --package com.example.my_app --display "My App"`。Android package 可含下划线；Apple Bundle ID 不可含下划线，工具默认转换，也可显式传入 `--ios-bundle-id`。prod 保留基础 ID，dev 为 `.dev`，显示名带 Dev。请检查生成结果；已派生项目再次改名是单独迁移，不复用初始替换逻辑。

```bash
fvm install
fvm flutter pub get
fvm dart run slang
fvm dart run build_runner build
fvm flutter analyze --fatal-infos
fvm flutter test
```

`tool/gen.sh` 保持先 slang 再 build_runner。快捷脚本优先 PROJECT_FLUTTER_BIN/PROJECT_DART_BIN，其次项目 FVM，最后 PATH；显式环境变量适用于 CI SDK 矩阵。Windows 可使用以上 Dart/Flutter 命令，Bash 脚本需要 Git Bash/WSL。

替换 assets/icon/app_icon.png 与 assets/splash/logo.png，运行 `fvm dart run flutter_launcher_icons`、`fvm dart run flutter_native_splash:create`，并查看所有平台产物。不要把编译通过当作品牌或设备验收。

改名成功后根目录的 `.template-identity.json` 记录已完成的身份参数。相同参数重跑仍检查实际配置；参数不一致、记录缺失或配置不完整时明确拒绝，不把半途执行当作成功。发生部分失败时对照差异在干净副本重新派生，保留原项目，不通过伪造完成记录跳过检查。

技能 ID 和模板来源保持稳定；代码包名引用随项目更新。临时派生副本显式排除本地历史、计划、会话及设置，不依赖本机 Git exclude；有效项目规则、技能与正式文档会复制。

## 环境与后端

复制 `env/dev.example.json` 至 `env/dev.json`。dev 默认 admin/admin Mock，仅 Auth/Feedback 工作；新 Feature 不编造 API 成功。真实后端设置 `USE_MOCK_API=false`，按实际契约替换 Auth/Feedback 的 DTO/API。登录契约是 login→候选 token 的 me→整体提交，会话更新不能绕开 AuthSession。

生产复制 `env/prod.example.json` 并填写真实 HTTPS API_BASE_URL。也允许显式 `--dart-define` 覆盖文件值。配置预检不验证 DNS、服务可用性或权限。Web 不传 --flavor；Android/iOS/macOS 使用与入口一致的 flavor。默认 `main.dart` 委托 dev，发布必须明确 main_prod.dart。

替换 Supabase/Firebase/REST：实现当前 Feature 的 Repository 合同，在 application Provider 替换 Data 实现；只有 SDK 需要的地方引入 SDK。若新认证供应商有 session stream，在 Auth 会话边界接入；不要同时保留两套登录布尔值。DTO 与实体分开能避免 SDK 对 UI 的扩散，不需要增加通用 BackendService。

## 新增 Feature

```bash
fvm dart tool/gen_feature.dart --name task_notes --guard auth
bash tool/gen.sh
fvm dart format lib test tool
bash tool/test.sh
```

8 个业务文件：application Provider，Domain Entity/Repository，Data DTO/API/Repository，Presentation Notifier/Page；另有 Repository 映射测试和页面失败→重试测试。路径 `/task-notes` 已注册；从已有页面使用 `context.router.push(const TaskNotesRoute())` 添加入口。默认 auth，公开页面传 `--guard public`，同时使请求无需会话。

API 是 `GET /task_notes`，返回 `[{"id":"1","title":"First"}]`。页面实际 watch Notifier，Notifier 调用 Repository；重试 invalidates provider，列表按需构建。修改业务字段后改 DTO、Entity 与展示，不要生成一个空 UseCase 补层数。已有 Feedback 展示较复杂的筛选、提交与详情流程。

生成器只识别模板的 AppRouter 结构，目标目录、翻译键冲突或不支持的 Router 会在写入前失败。不是任意 Dart 源码编辑器。没有端点时应看到可重试错误，而不是成功占位数据。

## 测试投入

优先保留：认证/刷新/退出竞态，持久化失败与迁移，表单提交生命周期，DTO/错误映射，主导航、语言与小屏键盘，改名和生成器派生流程。ViewModel 测试 override application 中的 Repository Provider；Data 测试 mock 远端或使用临时 Hive。不要只断言纯转发函数调用，也不需要为每个 getter 建测试。

按改动运行 `fvm flutter test <相关测试路径>`。修改改名或派生逻辑时优先运行 `test/tool/`；完整派生检查用于工具与生成流程变更，不是每次 UI 编辑的前置步骤。

```bash
# 只在临时副本改名并新增 task_notes，结束后清理成功副本
fvm dart tool/verify_template.dart
# 同时做 Web/Android 编译检查；--keep 保留临时副本供检查
fvm dart tool/verify_template.dart --builds --keep
```

生产权限、签名、安装恢复与后端联调按 [发布清单](../RELEASE_CHECKLIST.md) 分开证明。
