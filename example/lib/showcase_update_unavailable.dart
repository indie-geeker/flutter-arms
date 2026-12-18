import 'package:flutter/material.dart';

import 'playground_ui.dart';

/// The published updater uses native FFI and cannot be imported on Web.
class ShowcaseUpdatePanel extends StatelessWidget {
  const ShowcaseUpdatePanel({super.key});
  @override
  Widget build(BuildContext context) => const LabPanel(
    title: '请在原生应用中体验',
    icon: Icons.desktop_mac_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatusPill(label: 'Web 平台边界'),
        SizedBox(height: 20),
        Text(
          'flutter_app_updater 3.2.0 依赖原生 FFI。请运行 macOS、Windows、Android 或 iOS 示例体验完整更新流程。',
        ),
        SizedBox(height: 16),
        LabHint('浏览器中可以继续体验屏幕适配和浮层交互；原生更新演示无需后端服务。'),
      ],
    ),
  );
}
