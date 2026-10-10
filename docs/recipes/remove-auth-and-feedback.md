# 按产品删除示例模块

下面是派生 App 的修改清单；先在临时副本执行并验证。模板不引入永久的 enableAuth/enableFeedback 开关。

## 只删除 Feedback

1. 删除 lib/features/feedback 与 test/features/feedback。
2. AppRouter 移除三个 Feedback 页面 import/路由；Profile 移除 _SupportSection 的调用与实现（仅作为 Feedback 入口使用的 _SettingsActionTile 可随之精简）。
3. MockApiInterceptor 删除 Feedback 内存工单/FAQ/端点；若仍保留认证 Mock，只保留认证端点。
4. 删除 en/zh 的 feedback 字段与仅用于该入口的 profile 文案；更新 feedback_navigation_test、app_localization_test、Profile tests 中对应断言。
5. 运行 slang/build_runner、analyze/test。路由生成文件由 codegen 重建。

## 删除 Auth，保留本地主题与语言设置

1. 删除 lib/features/auth 和 test/features/auth，以及认证专用的 integration_test/native_session_test.dart。若不再保留原生测试，同步删除 tool/native_session_driver.dart、integration_test dev_dependency 和 verify_template.dart 的 --device 流程，并调整 format.sh/verify_template.dart 中不存在的目录参数。不要让已删除的示例测试继续参与 analyze。
2. bootstrap 移除 AuthTokenRefresher 的 override/import；core 的默认 NoopAuthTokenRefresher 不注入 token。无网络的 App 可进一步删除网络层及 API 环境校验。
3. AppRouter 移除 Login、AuthGuard、GuestGuard、AuthListenable 与 guards。App 移除对应 listenable dispose/reevaluateListenable 和 _SessionRecoveryNotice。若 Router 不再使用 WidgetRef，同时删除构造参数及 App 中的传参。
4. Splash 直接进入 Home；若不需要引导，同步删除 Splash/Onboarding 并把 Home 标为 initial。保留引导时，其完成目标改成 HomeRoute。
5. Profile 移除 auth import、当前用户卡片/退出动作。Theme、Locale、色彩选择器、AppSectionCard 可以保留。
6. Feedback 如仍保留，必须由真实后端明确定义匿名权限，同时为对应 API 标记 requiresAuth:false。否则一起删除。
7. 删除旧 Auth/navigation/登录响应式断言与 auth_harness。bootstrap_failure_test 使用的 RecordingLog 应提取到独立 helper，保留启动恢复测试；敏感日志测试只移除依赖 LoginViewModel 的一项。其他 Widget tests 的存储 mock 只实现所用 Theme/Locale 方法；不要删除与模块无关的测试来获得绿灯。
8. 新增一个无 Auth 的 App 启动→Home→Profile 语言/主题切换测试；原样保留 storage/network 独立测试，或在同时删除这些能力时一起调整。

## 删除 Showcase

删除 lib/features/showcase、对应路由和 Profile 的 _DeveloperSection 入口；相关展示断言和翻译同步移除。开发日志面板独立位于 core/logger，可保留 Profile 头像长按入口，或一起删除 talker_flutter 和 dev_log_viewer。不要删仍用于其他页面的 shared Widget。

## 验收

`tool/gen.sh` → `dart format lib test tool` → `flutter analyze --fatal-infos` → `flutter test` → Web/目标平台编译。实际打开修改后的导航，确认主题/语言仍能持久化。保留修改前备份，不对已有用户数据自动清库。

Phase 2 已在独立临时 App 完成删除实验（早于 G3 原生测试加入）：112 项测试、静态分析与 Web 编译通过。保留了 Theme/Locale/色彩选择器、基础 Widget、存储及网络独立测试；新增匿名启动→Profile→主题/语言持久化测试。没有向主模板加入动态模块开关。
