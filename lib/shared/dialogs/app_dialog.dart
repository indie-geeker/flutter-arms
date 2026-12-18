import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_arms/i18n/strings.g.dart';
import 'package:super_overlay/super_overlay.dart';

/// 自定义弹窗内容构建器。
typedef AppDialogBuilder<T> = Widget Function(
  BuildContext context,
  Future<void> Function([T? result]) close,
);

/// 统一弹窗工具。
class AppDialog {
  AppDialog._();

  static const _confirmDialogTag = 'app-confirm-dialog';
  static const _popupTag = 'app-popup-window';

  /// 展示错误提示。
  static void showError(String message) {
    SuperOverlay.toast(message);
  }

  /// 展示普通提示。
  static void showInfo(String message) {
    SuperOverlay.toast(message);
  }

  /// 展示 Loading；调用方在 finally 中关闭自己的 handle。
  static OverlayHandle<void> showLoading({String? msg}) =>
      SuperOverlay.loading.show(message: msg ?? t.common.loading);

  /// 展示确认弹窗。
  static Future<bool> showConfirm({
    required String title,
    required String message,
    String? confirmText,
    String? cancelText,
    String tag = _confirmDialogTag,
  }) async {
    final result = await showCustom<bool>(
      tag: tag,
      builder: (context, close) => _ConfirmDialog(
        title: title,
        message: message,
        confirmText: confirmText ?? context.t.common.confirm,
        cancelText: cancelText ?? context.t.common.cancel,
        onDecision: ({required confirmed}) => close(confirmed),
      ),
    );

    return result ?? false;
  }

  /// 展示自定义弹窗，并返回关闭时携带的 typed result。
  ///
  /// [builder] 获得的 `close` 只关闭当前弹窗对应的 [OverlayHandle]，不会发送
  /// 全局关闭命令或影响其它 overlay。
  static Future<T?> showCustom<T>({
    required AppDialogBuilder<T> builder,
    String? tag,
    bool dismissOnMaskTap = true,
    BuildContext? bindToWidget,
  }) {
    final handle = SuperOverlay.dialog.show<T>(
      builder: (context, handle) => builder(context, handle.close),
      options: OverlayDialogOptions(
        tag: tag,
        strategy: tag == null
            ? OverlayStrategy.stack
            : OverlayStrategy.replaceExisting,
        dismissOnMaskTap: dismissOnMaskTap,
        bindToWidget: bindToWidget,
        barrierColor: Colors.black54,
      ),
    );
    return handle.closed;
  }

  /// 展示绑定在目标控件旁的 PopupWindow。
  static void showPopup({
    required BuildContext targetContext,
    required WidgetBuilder builder,
    String tag = _popupTag,
  }) {
    SuperOverlay.popup.show<void>(
      targetContext: targetContext,
      builder: (context, handle) => builder(context),
      options: OverlayPopupOptions(
        tag: tag,
        strategy: OverlayStrategy.replaceExisting,
      ),
    );
  }

  /// 关闭 PopupWindow。
  static void dismissPopup({
    String tag = _popupTag,
    bool force = false,
  }) {
    unawaited(
      SuperOverlay.close<void>(
        target: OverlayCloseTarget.popup,
        tag: tag,
        force: force,
      ),
    );
  }
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmText,
    required this.cancelText,
    required this.onDecision,
  });

  final String title;
  final String message;
  final String confirmText;
  final String cancelText;
  final Future<void> Function({required bool confirmed}) onDecision;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      constraints: const BoxConstraints(maxWidth: 360),
      scrollable: true,
      title: Row(
        children: [
          Icon(Icons.help_outline, color: colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(title)),
        ],
      ),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => unawaited(onDecision(confirmed: false)),
          child: Text(cancelText),
        ),
        FilledButton(
          onPressed: () => unawaited(onDecision(confirmed: true)),
          child: Text(confirmText),
        ),
      ],
    );
  }
}
