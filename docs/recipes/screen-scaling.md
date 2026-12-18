# 屏幕尺寸与固定稿缩放

默认使用 Flutter 原生逻辑像素。Login 内容最大宽度 480，引导最大宽度 640，Profile/Feedback 延续 720；系统字体放大保留。无需修改每个 Widget 的比例，也不需要替换 WidgetsFlutterBinding。

可直接运行 [依赖库示例](library-examples.md) 中的 `example/`，打开 Screen layout 的缩放开关。示例已使用 2.0 的 `ScreenSizeAdapter.contextMenuBuilder`，Web 入口也已显式关闭浏览器菜单以启用 Flutter 选择菜单。

若真实产品有固定稿等比缩放要求，可在派生 App 单独评估 screen_size_adapter。安装后原配置示例如下；它会改变全局坐标和 MediaQuery，必须重新验收 Web 宽屏、键盘、overlay 与系统字体。不要复制到模板默认入口。

```dart
import 'dart:ui';

import 'package:screen_size_adapter/screen_size_adapter.dart';

/// 全局屏幕适配配置。
///
/// 派生项目应按设计稿修改 [ScreenSizeAdapterConfig.designSize]；桌面端默认
/// 保持 Flutter 原生逻辑像素，避免窗口放大时界面整体被等比放大。
const appScreenSizeAdapterConfig = ScreenSizeAdapterConfig(
  designSize: Size(360, 690),
  scaleAxis: ScaleAxis.width,
  enableDesktopScaling: false,
);
```

模板默认依赖中不包含这个可选包。
