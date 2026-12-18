import 'package:flutter/material.dart';
import 'package:screen_size_adapter/screen_size_adapter.dart';

import 'layout_settings.dart';
import 'playground_ui.dart';

class ShowcaseLayoutPanel extends StatelessWidget {
  const ShowcaseLayoutPanel({
    required this.settings,
    required this.controller,
    required this.onChanged,
    super.key,
  });
  final LayoutSettings settings;
  final TextEditingController controller;
  final ValueChanged<LayoutSettings> onChanged;
  @override
  Widget build(BuildContext context) {
    final scale = ScreenSizeAdapter.scaleOf(context);
    final size = MediaQuery.sizeOf(context);
    final origin = ScreenSizeAdapter.originSizeOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Workbench(
      controls: LabPanel(
        title: '适配参数',
        caption: '修改即生效，无需重新打开页面',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabSelect(
              label: '参考尺寸',
              value: settings.preset,
              items: {
                for (final preset in DesignPreset.values) preset: preset.label,
              },
              onChanged: (v) => onChanged(settings.copyWith(preset: v)),
            ),
            LabSelect(
              label: '缩放依据',
              value: settings.axis,
              items: const {
                ScaleAxis.width: '宽度',
                ScaleAxis.height: '高度',
                ScaleAxis.shorter: '适合（较小倍率）',
                ScaleAxis.longer: '填满（较大倍率）',
              },
              onChanged: (v) => onChanged(settings.copyWith(axis: v)),
            ),
            ControlSwitch(
              controlKey: const Key('desktop-scaling-toggle'),
              label: '允许桌面缩放',
              detail: '关闭后 macOS / Windows / Linux 保持 1×',
              value: settings.desktop,
              onChanged: (v) => onChanged(settings.copyWith(desktop: v)),
            ),
            ControlSwitch(
              controlKey: const Key('scale-bounds-toggle'),
              label: '收紧倍率范围',
              detail: settings.bounded ? '当前 0.8–1.4×' : '当前 0.5–2.0×',
              value: settings.bounded,
              onChanged: (v) => onChanged(settings.copyWith(bounded: v)),
            ),
            ControlSwitch(
              controlKey: const Key('adapt-menu-toggle'),
              label: '使用适配选择菜单',
              detail: '关闭后对比 Flutter 默认菜单',
              value: settings.adaptMenu,
              onChanged: (v) => onChanged(settings.copyWith(adaptMenu: v)),
            ),
            const SizedBox(height: 12),
            const LabHint('缩放作用于整个应用，包括本面板。可随时关闭缩放，或点右上角重置参数。'),
          ],
        ),
      ),
      preview: LabPanel(
        title: '实时预览',
        icon: Icons.visibility_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                StatusPill(
                  label: settings.enabled ? '适配已开启' : '原生布局',
                  active: settings.enabled,
                ),
                StatusPill(
                  label: 'Scale ${scale.toStringAsFixed(2)}×',
                  active: scale != 1,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                MetricTile(
                  label: '原始逻辑尺寸',
                  value: '${origin.width.round()} × ${origin.height.round()}',
                ),
                MetricTile(
                  label: '当前布局尺寸',
                  value: '${size.width.round()} × ${size.height.round()}',
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    scheme.primaryContainer.withValues(alpha: 0.65),
                    scheme.tertiaryContainer.withValues(alpha: 0.3),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const StatusPill(label: '同一组布局单位'),
                  const SizedBox(height: 16),
                  Text(
                    '空间，自有尺度。',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text('观察字号、间距与下方色块随倍率一起变化。'),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        key: const Key('scale-reference-block'),
                        width: 80,
                        height: 48,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '80 × 48',
                          style: TextStyle(
                            color: scheme.onPrimary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Text(
                        '实际视觉宽度 ≈ ${(80 * scale).round()} 逻辑像素',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              key: const Key('showcase-layout-input'),
              controller: controller,
              contextMenuBuilder: settings.adaptMenu
                  ? ScreenSizeAdapter.contextMenuBuilder
                  : (context, state) =>
                        AdaptiveTextSelectionToolbar.editableText(
                          editableTextState: state,
                        ),
              decoration: const InputDecoration(
                labelText: '输入、选中，再切换适配',
                hintText: '这段内容会一直保留',
                prefixIcon: Icon(Icons.edit_outlined),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '可拖动选择文字并右键，对比两种菜单的定位。系统字体缩放始终保留。',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
