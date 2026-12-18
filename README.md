# Flutter Arms

面向独立开发者的 Flutter Starter：使用 Riverpod、AutoRoute、Retrofit/Dio、Hive 与 slang，提供可运行的登录、主题、语言、设置和反馈示例。定位是 **Opinionated Starter Kit**；真实后端、设备、签名和商店验收由派生 App 完成。

## 10 分钟启动

使用仓库固定的 Flutter 版本（`.fvmrc`，当前 3.47.4）。`pubspec.lock` 随应用提交。CI 另外验证 stable，升级固定版本应单独验收。

最低 Flutter 3.47 / Dart 3.13；iOS 15、macOS 12。反馈表单使用 `FormState.clearError()` 和 `ShapedInputBorder`，引导页与主题色动画遵循系统减少动态效果设置；构造器可使用 Dart 3.12 私有字段命名初始化参数。`slang.yaml` 限定翻译源为 `lib/i18n`，避免本地备份混入生成结果。

依赖按固定 SDK 可兼容的稳定版本升级。代码生成器按共同 analyzer 约束升级，不通过预发布 Freezed 或 `dependency_overrides` 绕过约束。安全存储保留 10.3.2 的旧数据迁移能力，升级 11 前需验证存量数据迁移和 Android API 37 构建要求。Apple 平台继续使用现有 CocoaPods 配置。

Android 使用 AGP 9.1.0 / Gradle 9.3.1 和内置 Kotlin 2.4.0，Java/Kotlin 编译目标为 17。settings 构建脚本按 Android 官方方式提升 AGP 的 Kotlin 运行时版本，应用不再应用 `kotlin-android` 插件。`android.newDsl=false` 按 Flutter 官方兼容要求保留；它与 `android.builtInKotlin=true` 是独立配置。

```bash
fvm install
fvm flutter --version
fvm dart tool/rename.dart --name my_app --package com.example.my_app --display "My App"
fvm flutter pub get
cp env/dev.example.json env/dev.json
# fresh checkout 必须先 slang，后 build_runner
fvm dart run slang
fvm dart run build_runner build
fvm flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=env/dev.json
```

Web 不支持 native flavor 参数：

```bash
fvm flutter run -d chrome -t lib/main_dev.dart --dart-define-from-file=env/dev.json
```

开发演示账号为 `admin / admin`。Mock 只覆盖 Auth/Feedback，数据在内存中；它不证明真实服务器集成。连接后端时明确设置 `USE_MOCK_API=false` 和真实 `API_BASE_URL`。环境 JSON、Android 签名配置、密钥文件均不应提交。应用内 define 会进入产物，不能存服务端秘密。

改名工具支持中文、`&`、单双引号，拒绝控制字符和构建变量表达式；完整身份一致且检查通过时，重复执行不再修改；同名但其他身份不同或上次未完成时明确失败。包名迁移示例：`com.example.old_app → com.example.new_app`。已派生工程再次更换身份应独立处理，不能重新套用模板初始替换规则。

## 日常开发

Codex 项目规则见 [AGENTS.md](AGENTS.md)，完整模块接入可使用 [Feature 技能](.agents/skills/flutter-arms-feature/SKILL.md)。

```bash
# Bash 快捷脚本自动解析项目 FVM；CI 显式传入矩阵 SDK
bash tool/gen.sh
bash tool/format.sh     # 只检查，不改写
fvm dart format lib test integration_test tool
fvm flutter analyze --fatal-infos
fvm flutter test

fvm dart tool/gen_feature.dart --name task_notes --guard auth
bash tool/gen.sh
bash tool/test.sh
```

生成器创建 8 个业务文件和 2 个测试，注册 `/task-notes`、en/zh 标题与 loading/error/empty/data 页面。默认需要登录；公开页面使用 `--guard public`。实现 `GET /task_notes`（JSON 数组，每项有 `id`、`title`）即可接入后端。自定义 Router 无法安全识别时生成器会在写入前失败。

## 保持简单的边界

- `app/`：启动、环境、路由与依赖组合。
- `core/`：网络、存储、日志、错误、主题和语言；不依赖业务 feature。
- `features/<name>/`：数据适配、Domain 值/Repository 合同、application Provider、页面/Notifier。
- `shared/`：确实复用的 UI。

页面通过 application Provider 获取 Repository 合同；不需要为一次转发创建 UseCase。复杂协调逻辑出现后再提取。保留 DTO→Entity、Result/Failure、会话 revision 和有意义的测试替身边界。默认只有 Retrofit 网络路径。

布局使用 Flutter 原生逻辑像素；Login/Onboarding 限宽，Profile/Feedback 保持原有内容宽度。固定稿缩放见 [可选方案](docs/recipes/screen-scaling.md)。`super_overlay` 保留统一弹窗与路由清理。

三个已发布库的独立演示在 [example/](example/)：更新检查/进度/取消/重试、可选屏幕缩放、toast/loading/dialog/popup。运行与接入说明见 [依赖库示例](docs/recipes/library-examples.md)。示例独立解析依赖，主应用继续使用现有日志、安全存储和原生布局。

## 发布与复用

```bash
cp env/prod.example.json env/prod.json
# 编辑真实 HTTPS 后端；占位配置会明确失败
bash tool/build_prod.sh --compile-only apk
bash tool/build_prod.sh --compile-only web
# Android 正式签名配置完成后可去掉 --compile-only；仍须检查产物签名。
```

没有安全存储或密钥无法解密时会显示恢复页面，不再写明文 fallback 或自动清除业务数据。日志不输出请求 body、headers、URL 或 Provider 状态；生产错误事件独立保留。详见 [安全边界](docs/ai/SECURITY.md)。

- [派生、后端接入与测试](docs/ai/TEMPLATE_GUIDE.md)
- [实际架构与错误流](docs/ai/ARCHITECTURE.md)
- [发布清单：编译、签名、设备、后端、商店](docs/RELEASE_CHECKLIST.md)
- [删除 Auth / Feedback / Showcase](docs/recipes/remove-auth-and-feedback.md)
- [多 App 的模板升级方式](docs/TEMPLATE_UPGRADE.md)

Analytics、Crash SDK、Push、IAP、权限、Deep Link 按具体产品接入；模板不预装多个供应商或通用插件框架。

## License

MIT，见 [LICENSE](LICENSE)。

按需在独立派生 App 上运行 [原生存储/会话冒烟验收](docs/recipes/native-session-smoke.md)。

真实后端、目标设备、正式签名与云端 CI 分别按发布清单验收；模板中的历史执行结果不代表派生 App 已通过。
