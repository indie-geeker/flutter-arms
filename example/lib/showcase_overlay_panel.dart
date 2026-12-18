import 'dart:async';

import 'package:flutter/material.dart';
import 'package:super_overlay/super_overlay.dart';

import 'playground_ui.dart';

enum _Surface { dialog, popup, toast, loading }

enum _Position {
  top('顶部', Alignment.topCenter),
  center('居中', Alignment.center),
  bottom('底部', Alignment.bottomCenter);

  const _Position(this.label, this.alignment);
  final String label;
  final Alignment alignment;
}

class ShowcaseOverlayPanel extends StatefulWidget {
  const ShowcaseOverlayPanel({super.key});
  @override
  State<ShowcaseOverlayPanel> createState() => _ShowcaseOverlayPanelState();
}

class _ShowcaseOverlayPanelState extends State<ShowcaseOverlayPanel> {
  _Surface _surface = _Surface.dialog;
  _Position _position = _Position.center;
  bool _maskDismiss = true;
  bool _escapeDismiss = true;
  bool _highlight = true;
  bool _requestFocus = true;
  double _seconds = 2;
  int _sequence = 0;
  OverlayToastDisplayPolicy _toastPolicy = OverlayToastDisplayPolicy.queue;
  final Set<OverlayHandle<void>> _handles = {};
  final List<String> _events = [];

  void _record(String event) {
    if (!mounted) return;
    setState(() {
      _events.insert(0, event);
      if (_events.length > 4) _events.removeLast();
    });
  }

  void _track(OverlayHandle<void> handle, String name) {
    _handles.add(handle);
    _record('已触发 · $name');
    unawaited(
      handle.closed.then((_) {
        _handles.remove(handle);
        _record('已关闭 · $name');
      }),
    );
  }

  @override
  void dispose() {
    for (final handle in _handles.toList()) {
      unawaited(handle.close());
    }
    super.dispose();
  }

  void _show(BuildContext target) {
    final name = '${_label(_surface)} #${++_sequence}';
    final back = _escapeDismiss
        ? OverlayBackBehavior.dismiss
        : OverlayBackBehavior.block;
    final OverlayHandle<void> handle;
    switch (_surface) {
      case _Surface.dialog:
        handle = SuperOverlay.dialog.show<void>(
          options: OverlayDialogOptions(
            bindToWidget: target,
            alignment: _position.alignment,
            dismissOnMaskTap: _maskDismiss,
            backBehavior: back,
            requestFocus: _requestFocus,
            semanticsLabel: '浮层预览',
          ),
          builder: (context, handle) => AlertDialog(
            scrollable: true,
            icon: const Icon(Icons.layers_outlined),
            title: const Text('浮层预览'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('你好，这是一个可配置的对话框。'),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StatusPill(label: _position.label),
                    StatusPill(label: _maskDismiss ? '点遮罩关闭' : '遮罩不可关闭'),
                    StatusPill(label: _escapeDismiss ? 'Esc 可关闭' : 'Esc 被拦截'),
                  ],
                ),
              ],
            ),
            actions: [
              FilledButton(
                onPressed: () => unawaited(handle.close()),
                child: const Text('关闭预览'),
              ),
            ],
          ),
        );
      case _Surface.popup:
        handle = SuperOverlay.popup.show<void>(
          targetContext: target,
          options: OverlayPopupOptions(
            bindToRoute: true,
            alignment: _position.alignment,
            alignmentMode: OverlayPopupAlignmentMode.outside,
            dismissOnMaskTap: _maskDismiss,
            backBehavior: back,
            requestFocus: _requestFocus,
            highlightTarget: _highlight,
            highlightPadding: const EdgeInsets.all(6),
            highlightBorderRadius: BorderRadius.circular(12),
          ),
          builder: (context, handle) => Material(
            elevation: 12,
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 240,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.near_me_outlined),
                    const SizedBox(height: 12),
                    Text(
                      '锚点气泡',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text('气泡跟随触发按钮定位，试试切换上方或下方。'),
                    const SizedBox(height: 14),
                    TextButton(
                      onPressed: () => unawaited(handle.close()),
                      child: const Text('关闭气泡'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      case _Surface.toast:
        handle = SuperOverlay.toast(
          '操作成功 · 提示 #$_sequence',
          options: OverlayToastOptions(
            alignment: _position.alignment,
            displayDuration: Duration(milliseconds: (_seconds * 1000).round()),
            displayPolicy: _toastPolicy,
          ),
        );
      case _Surface.loading:
        handle = SuperOverlay.loading.show(
          message: '处理中，${_seconds.toStringAsFixed(0)} 秒后结束…',
          options: OverlayLoadingOptions(
            displayDuration: Duration(milliseconds: (_seconds * 1000).round()),
            dismissOnMaskTap: _maskDismiss,
            backBehavior: back,
            requestFocus: _requestFocus,
          ),
        );
    }
    _track(handle, name);
  }

  String _label(_Surface value) => switch (value) {
    _Surface.dialog => '对话框',
    _Surface.popup => '锚点气泡',
    _Surface.toast => '轻提示',
    _Surface.loading => '加载中',
  };

  @override
  Widget build(BuildContext context) {
    final modal = _surface != _Surface.toast;
    final scheme = Theme.of(context).colorScheme;
    return Workbench(
      controls: LabPanel(
        title: '浮层参数',
        caption: '新参数在下次触发时生效',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabSelect(
              key: const Key('overlay-surface'),
              label: '浮层类型',
              value: _surface,
              items: {
                for (final value in _Surface.values) value: _label(value),
              },
              onChanged: (v) => setState(() => _surface = v),
            ),
            if (_surface != _Surface.loading)
              LabSelect(
                label: _surface == _Surface.popup ? '相对锚点位置' : '显示位置',
                value: _position,
                items: {
                  for (final value in _Position.values) value: value.label,
                },
                onChanged: (v) => setState(() => _position = v),
              ),
            if (modal) ...[
              ControlSwitch(
                controlKey: const Key('mask-dismiss-toggle'),
                label: '点击遮罩关闭',
                value: _maskDismiss,
                onChanged: (v) => setState(() => _maskDismiss = v),
              ),
              ControlSwitch(
                controlKey: const Key('escape-dismiss-toggle'),
                label: 'Esc / 返回关闭',
                value: _escapeDismiss,
                onChanged: (v) => setState(() => _escapeDismiss = v),
              ),
              ControlSwitch(
                controlKey: const Key('request-focus-toggle'),
                label: '自动获取焦点',
                detail: 'Esc 仅在焦点进入浮层后生效',
                value: _requestFocus,
                onChanged: (v) => setState(() => _requestFocus = v),
              ),
            ],
            if (_surface == _Surface.popup)
              ControlSwitch(
                controlKey: const Key('highlight-toggle'),
                label: '高亮触发按钮',
                value: _highlight,
                onChanged: (v) => setState(() => _highlight = v),
              ),
            if (_surface == _Surface.toast)
              LabSelect(
                label: '连续提示策略',
                value: _toastPolicy,
                items: const {
                  OverlayToastDisplayPolicy.queue: '依次排队',
                  OverlayToastDisplayPolicy.replaceLatest: '替换上一条',
                  OverlayToastDisplayPolicy.stack: '同时叠放',
                },
                onChanged: (v) => setState(() => _toastPolicy = v),
              ),
            if (_surface == _Surface.toast || _surface == _Surface.loading) ...[
              const SizedBox(height: 12),
              Text('显示时长 · ${_seconds.round()} 秒'),
              Slider(
                key: const Key('overlay-duration'),
                value: _seconds,
                min: 1,
                max: 5,
                divisions: 4,
                label: '${_seconds.round()} 秒',
                onChanged: (v) => setState(() => _seconds = v),
              ),
            ],
            const SizedBox(height: 12),
            LabHint(
              _surface == _Surface.toast
                  ? '点击「连续触发 3 次」，对比排队、替换和叠放效果。'
                  : _surface == _Surface.loading
                  ? '演示会自动结束，便于对比遮罩与键盘行为。'
                  : '关闭遮罩和 Esc 后，仍可通过浮层内的按钮退出。',
            ),
          ],
        ),
      ),
      preview: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabPanel(
            title: '交互预览',
            icon: Icons.touch_app_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  constraints: const BoxConstraints(minHeight: 240),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        scheme.primaryContainer.withValues(alpha: 0.4),
                        scheme.surfaceContainerLow,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        switch (_surface) {
                          _Surface.dialog => Icons.web_asset,
                          _Surface.popup => Icons.near_me_outlined,
                          _Surface.toast => Icons.chat_bubble_outline,
                          _Surface.loading => Icons.timelapse,
                        },
                        size: 36,
                        color: scheme.primary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _label(_surface),
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      const Text('调整左侧参数，亲手比较效果。', textAlign: TextAlign.center),
                      const SizedBox(height: 24),
                      Builder(
                        builder: (target) => FilledButton.icon(
                          key: const Key('show-overlay'),
                          onPressed: () => _show(target),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('触发预览'),
                        ),
                      ),
                      if (_surface == _Surface.toast) ...[
                        const SizedBox(height: 10),
                        TextButton(
                          key: const Key('burst-toasts'),
                          onPressed: () {
                            for (var i = 0; i < 3; i++) {
                              _show(context);
                            }
                          },
                          child: const Text('连续触发 3 次'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          LabPanel(
            title: '交互记录',
            icon: Icons.history,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_events.isEmpty)
                  Text(
                    '还没有操作，触发一次预览开始记录。',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                for (final event in _events)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Text(
                      event,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                if (_handles.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      for (final handle in _handles.toList()) {
                        unawaited(handle.close());
                      }
                    },
                    child: const Text('清除本页浮层'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
