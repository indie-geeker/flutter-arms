# 已发布依赖库示例

`example/` 是独立 Flutter 应用，使用 pub.dev 发布版：flutter_app_updater 3.2.0、screen_size_adapter 2.0.0、super_overlay 0.4.0。提交独立 pubspec.lock，不使用相邻仓库的 path 依赖，也不使用 dependency_overrides。

## 运行

在仓库根目录执行：

```bash
cd example
fvm flutter pub get
fvm flutter run -d chrome
# 或在 macOS 上运行（当前 SDK 的 Impeller 问题使用 Skia 回避）
fvm flutter run -d macos --no-enable-impeller
```

示例无需登录或后端。主应用的 Feature Showcase 继续提供原有请求/Result 示例。

macOS/Android/iOS/Windows 原生示例提供全部演示。updater 3.2.0 导入原生 FFI，不支持 Web 编译；Web 入口通过条件导入仅显示屏幕适配和 overlay，并提示使用原生示例体验更新。无需修改已发布库。

## 演示内容

示例采用三个独立页签，每页提供参数配置与实时预览。宽窗口并排显示，窄窗口折叠参数区；右上角可切换深浅主题、重置所有参数（保留输入内容）。macOS 初始窗口按可用屏幕大小调整，最大内容尺寸为 1100 × 760。

| 页签 | 可对比的参数 | 验证方式 |
| --- | --- | --- |
| 屏幕适配 | 缩放开关、手机/平板/桌面参考尺寸、宽/高/适合/填满、桌面缩放、倍率范围、选择菜单 | 顶部固定开关切换；观察真实倍率、布局尺寸、80 × 48 色块与文字菜单 |
| 浮层交互 | dialog/popup/toast/loading、位置、遮罩关闭、Esc、焦点、锚点高亮、时长、提示排队/替换/叠放 | 触发预览，或连续触发三条提示；查看交互记录 |
| 应用更新 | 已是最新版、首次失败、0.6/2/4 秒模拟下载 | 检查、开始更新、取消、失败重试；关闭后查看最近结果 |

- Screen layout：默认原生逻辑像素；收紧倍率时为 0.8–1.4，关闭后为 0.5–2.0，避免极端倍率让实验室无法操作。整个 MaterialApp 外只有一个 adapter；布局断点、页签和主题切换保留编辑器状态。适配菜单与 Flutter 默认菜单可直接对比；Web 入口显式启用 Flutter 菜单。
- Overlays：参数传入真实库选项。根组件持有 integration，安装 builder、observer 并 dispose；页面仅管理自己创建的 handle，重置或销毁时清理。弹窗绑定触发按钮的 context，避免可滚动面板顶部移出视口后影响弹窗可见性。记录中的「触发」表示发出命令，排队的 toast 并非立即显示。
- App updates：使用真实 AppUpdater、UpdateController 和 typed manifest，执行器为明确标注的离线模拟。检查不触发执行；支持进度、取消、失败重试及销毁清理。参数在每次检查开始时固定，执行期间阻止误关闭。

滚轮距离以布局单位计量，视觉距离随缩放变化。原生 caret、IME、系统菜单、辅助功能及多窗口仍需目标平台验收。

## 接入真实更新服务

将 `example/lib/showcase_updater.dart` 中的静态 source 和模拟 executor 替换为：

```dart
final updater = await AppUpdater.fromManifest(
  manifestUrl: Uri.parse('https://your-domain.com/app-updates.json'),
  trustedPublicKeys: trustedManifestPublicKeys,
);
final controller = UpdateController(updater: updater);
```

处理初始化异常；配置可信公钥与签名 manifest，按实际渠道选择商店或安装器动作。复用示例中 controller 的状态与操作按钮；不要携带演示执行器进入产品。原生权限、macOS 网络 entitlement、安装包签名和真实升级由产品单独配置验收。示例不会下载、打开安装器或安装更新，也不验证服务端签名与安装链路。

## 独立依赖边界

updater 3.2.0 的 package_info_plus 8 依赖 win32 5；主应用当前 talker_flutter 及修复过并发问题的 Windows 安全存储依赖 win32 6。把它们放进同一依赖图会冲突或导致降级。示例通过独立应用依赖图消费已发布库，主应用仅升级 super_overlay，不回退日志或凭据存储。未来上游约束兼容后再评估产品侧更新接入。

## 验证

在 example 目录运行：

```bash
fvm flutter analyze --fatal-infos
fvm flutter test
fvm flutter test --platform chrome test/web_example_test.dart
fvm flutter build web
```

CI 单独检查示例的锁文件、分析、测试和 Web 编译；配置检查不代表云端任务已经运行。原生安装、真实更新与平台交互不由单元测试或 Web 编译证明。
