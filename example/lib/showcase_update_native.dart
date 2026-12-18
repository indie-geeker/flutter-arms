import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_app_updater/flutter_app_updater.dart';
import 'package:super_overlay/super_overlay.dart';

import 'playground_ui.dart';
import 'showcase_updater.dart';

class ShowcaseUpdatePanel extends StatefulWidget {
  const ShowcaseUpdatePanel({super.key});
  @override
  State<ShowcaseUpdatePanel> createState() => _ShowcaseUpdatePanelState();
}

class _ShowcaseUpdatePanelState extends State<ShowcaseUpdatePanel> {
  bool _showing = false;
  bool _failFirst = false;
  bool _upToDate = false;
  int _durationMs = 2000;
  UpdatePhase? _lastPhase;

  Future<void> _showUpdate(BuildContext owner) async {
    if (_showing) return;
    setState(() => _showing = true);
    final controller = UpdateController(
      updater: createShowcaseUpdater(
        failFirstAttempt: _failFirst,
        installedVersion: _upToDate ? '0.2.0' : '0.1.0',
        duration: Duration(milliseconds: _durationMs),
      ),
    );
    try {
      unawaited(controller.check());
      final handle = SuperOverlay.dialog.show<void>(
        options: OverlayDialogOptions(
          bindToWidget: owner,
          dismissOnMaskTap: false,
          backBehavior: OverlayBackBehavior.block,
        ),
        builder: (context, handle) => ListenableBuilder(
          listenable: controller,
          builder: (context, child) => _UpdateDialog(
            controller: controller,
            close: () => unawaited(handle.close()),
          ),
        ),
      );
      await handle.closed;
    } finally {
      final phase = controller.phase;
      controller.dispose();
      if (mounted) {
        setState(() {
          _showing = false;
          _lastPhase = phase;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Workbench(
      controls: LabPanel(
        title: '场景参数',
        caption: '每次检查使用一组独立的配置',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ControlSwitch(
              controlKey: const Key('up-to-date-toggle'),
              label: '当前已是最新版',
              detail: '开启后检查结果为「无需更新」',
              value: _upToDate,
              onChanged: _showing ? null : (v) => setState(() => _upToDate = v),
            ),
            const Divider(height: 24),
            ControlSwitch(
              controlKey: const Key('fail-first-toggle'),
              label: '首次下载失败',
              detail: '重试后成功，便于观察恢复流程',
              value: _failFirst,
              onChanged: _showing || _upToDate
                  ? null
                  : (v) => setState(() => _failFirst = v),
            ),
            const SizedBox(height: 8),
            LabSelect<int>(
              label: '模拟下载时长',
              value: _durationMs,
              items: const {
                600: '快速 · 0.6 秒',
                2000: '标准 · 2 秒',
                4000: '慢速 · 4 秒',
              },
              onChanged: _showing || _upToDate
                  ? null
                  : (v) => setState(() => _durationMs = v),
            ),
            const SizedBox(height: 16),
            const LabHint('下载中可以取消；结束后可以重试。检查本身不会开始下载。'),
          ],
        ),
      ),
      preview: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabPanel(
            title: '更新预览',
            icon: Icons.system_update_alt,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StatusPill(label: '离线模拟', active: true),
                    StatusPill(label: '不下载文件 · 不安装'),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        scheme.primaryContainer.withValues(alpha: 0.6),
                        scheme.surfaceContainerLow,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.rocket_launch_outlined,
                        size: 36,
                        color: scheme.primary,
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 14,
                        runSpacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          MetricTile(
                            label: '当前版本',
                            value: _upToDate ? '0.2.0' : '0.1.0',
                          ),
                          Icon(
                            _upToDate
                                ? Icons.check_circle_outline
                                : Icons.arrow_forward,
                            color: scheme.primary,
                          ),
                          const MetricTile(label: '最新版本', value: '0.2.0'),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        _upToDate ? '一切已是最新' : '准备好体验新版本了吗？',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _upToDate
                            ? '开启与关闭「当前已是最新版」，对比检查结果。'
                            : '体验进度反馈、主动取消，以及失败后的再次尝试。',
                      ),
                      const SizedBox(height: 24),
                      Builder(
                        builder: (owner) => FilledButton.icon(
                          key: const Key('check-update'),
                          onPressed: _showing ? null : () => _showUpdate(owner),
                          icon: const Icon(Icons.search),
                          label: const Text('检查更新'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '此演示使用真实的更新状态机与自定义浮层，执行过程由本地计时模拟。',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          LabPanel(
            title: '最近一次结果',
            icon: Icons.history,
            child: Text(
              _lastPhase == null
                  ? '尚未检查，选择场景后开始体验。'
                  : _phaseMessage(_lastPhase!),
            ),
          ),
        ],
      ),
    );
  }
}

String _phaseMessage(UpdatePhase phase) => switch (phase) {
  UpdatePhase.idle || UpdatePhase.checking => '正在检查更新…',
  UpdatePhase.available => '发现新版本 0.2.0',
  UpdatePhase.performing => '正在模拟下载…',
  UpdatePhase.succeeded => '演示完成，没有安装任何更新。',
  UpdatePhase.failed => '模拟下载失败，可以重试。',
  UpdatePhase.canceled => '下载已取消，可以重新尝试。',
  UpdatePhase.checkFailed => '检查失败，请重试。',
  UpdatePhase.notAvailable => '当前已是最新版本。',
};

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog({required this.controller, required this.close});
  final UpdateController controller;
  final VoidCallback close;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    icon: Icon(
      controller.phase == UpdatePhase.succeeded
          ? Icons.check_circle_outline
          : Icons.system_update_alt,
    ),
    title: const Text('更新演示'),
    content: SizedBox(
      width: 340,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: StatusPill(label: '离线模拟'),
          ),
          const SizedBox(height: 16),
          Text(
            controller.isCanceling ? '正在取消…' : _phaseMessage(controller.phase),
          ),
          if (controller.phase == UpdatePhase.available) ...[
            const SizedBox(height: 12),
            const Text(
              '• 优化布局与交互体验\n• 完善取消与重试流程',
              style: TextStyle(height: 1.8),
            ),
          ],
          if (controller.isBusy) ...[
            const SizedBox(height: 20),
            LinearProgressIndicator(value: controller.progress?.fraction),
            const SizedBox(height: 8),
            Text(
              controller.progress == null
                  ? '准备中'
                  : '${(controller.progress!.fraction! * 100).round()}%',
              textAlign: TextAlign.right,
            ),
          ],
        ],
      ),
    ),
    actions: [
      if (controller.canDismiss)
        TextButton(onPressed: close, child: const Text('关闭')),
      if (controller.canCancel)
        TextButton(
          key: const Key('cancel-update'),
          onPressed: controller.cancel,
          child: const Text('取消下载'),
        ),
      if (controller.phase == UpdatePhase.checkFailed)
        FilledButton(onPressed: controller.check, child: const Text('重试')),
      if (controller.canPerform && controller.phase != UpdatePhase.succeeded)
        FilledButton(
          key: const Key('perform-update'),
          onPressed: controller.perform,
          child: Text(
            controller.phase == UpdatePhase.available ? '开始更新' : '重试',
          ),
        ),
    ],
  );
}
