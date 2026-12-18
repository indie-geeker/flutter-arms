import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:screen_size_adapter/screen_size_adapter.dart';
import 'package:super_overlay/super_overlay.dart';

import 'layout_settings.dart';
import 'playground_ui.dart';
import 'showcase_layout_panel.dart';
import 'showcase_overlay_panel.dart';
import 'showcase_update_panel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) await BrowserContextMenu.disableContextMenu();
  runApp(const ExampleApp());
}

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});
  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  late final SuperOverlayIntegration _overlay = SuperOverlay.integration();
  final _editor = TextEditingController();
  LayoutSettings _layout = const LayoutSettings();
  bool _dark = false;
  int _selected = 0;
  int _revision = 0;
  @override
  void dispose() {
    _editor.dispose();
    _overlay.dispose();
    super.dispose();
  }

  ThemeData _theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF087F8C),
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: brightness == Brightness.light
          ? const Color(0xFFF3F6F8)
          : const Color(0xFF10191D),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    );
  }

  @override
  Widget build(BuildContext context) => ScreenSizeAdapter(
    enabled: _layout.enabled,
    config: _layout.config,
    child: MaterialApp(
      title: 'Flutter Arms · 组件实验室',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
      builder: _overlay.builder,
      navigatorObservers: [_overlay.observer],
      home: Builder(
        builder: (context) => Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              Icons.science_outlined,
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '组件实验室',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  'FLUTTER ARMS / PLAYGROUND',
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(letterSpacing: 1),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: const Key('theme-toggle'),
                            tooltip: _dark ? '切换浅色' : '切换深色',
                            onPressed: () => setState(() => _dark = !_dark),
                            icon: Icon(
                              _dark
                                  ? Icons.light_mode_outlined
                                  : Icons.dark_mode_outlined,
                            ),
                          ),
                          IconButton(
                            key: const Key('reset-settings'),
                            tooltip: '重置所有参数（保留输入内容）',
                            onPressed: () => setState(() {
                              _layout = const LayoutSettings();
                              _revision++;
                            }),
                            icon: const Icon(Icons.restart_alt),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        children: [
                          for (var index = 0; index < 3; index++)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: index < 2 ? 8 : 0,
                                ),
                                child: _LabTab(
                                  index: index,
                                  selected: _selected == index,
                                  onTap: () {
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                    setState(() => _selected = index);
                                  },
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_selected == 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Row(
                          children: [
                            Semantics(
                              label: '启用设计稿缩放',
                              child: Switch(
                                key: const Key('scaling-toggle'),
                                value: _layout.enabled,
                                onChanged: (value) => setState(() {
                                  _layout = _layout.copyWith(enabled: value);
                                }),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Expanded(child: Text('设计稿缩放')),
                            StatusPill(
                              label:
                                  '${ScreenSizeAdapter.scaleOf(context).toStringAsFixed(2)}×',
                              active: _layout.enabled,
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: KeyedSubtree(
                        key: ValueKey(_revision),
                        child: IndexedStack(
                          index: _selected,
                          children: [
                            LabPage(
                              title: '让尺寸变化，看得见',
                              description: '开关前后观察同一份界面，输入与页面状态持续保留。',
                              package: 'screen_size_adapter 2.0.0',
                              child: ShowcaseLayoutPanel(
                                settings: _layout,
                                controller: _editor,
                                onChanged: (value) =>
                                    setState(() => _layout = value),
                              ),
                            ),
                            const LabPage(
                              title: '每一次浮现，都可调试',
                              description: '调整参数后再次触发，对比浮层的位置、层级和关闭行为。',
                              package: 'super_overlay 0.4.0',
                              child: ShowcaseOverlayPanel(),
                            ),
                            const LabPage(
                              title: '走完一次更新流程',
                              description: '从检查到完成，亲手试试进度、取消与失败恢复。',
                              package: 'flutter_app_updater 3.2.0',
                              child: ShowcaseUpdatePanel(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _LabTab extends StatelessWidget {
  const _LabTab({
    required this.index,
    required this.selected,
    required this.onTap,
  });
  final int index;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('tab-$index'),
        onTap: onTap,
        child: Semantics(
          selected: selected,
          button: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  [
                    Icons.aspect_ratio,
                    Icons.layers_outlined,
                    Icons.system_update_alt,
                  ][index],
                  size: 18,
                  color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    ['屏幕适配', '浮层交互', '应用更新'][index],
                    style: TextStyle(
                      color: selected ? scheme.onPrimary : scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
