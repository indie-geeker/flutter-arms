import 'package:flutter/material.dart';
import 'package:flutter_arms_example/main.dart';
import 'package:flutter_arms_example/showcase_update_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screen_size_adapter/screen_size_adapter.dart';

Future<void> mountLab(
  WidgetTester tester, {
  Size size = const Size(1100, 900),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(const ExampleApp());
  await tester.pumpAndSettle();
}

Future<void> tapControl(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> selectOption(
  WidgetTester tester,
  String current,
  String next,
) async {
  await tapControl(tester, find.text(current).first);
  await tester.tap(find.text(next).last);
  await tester.pumpAndSettle();
}

Future<void> finishTransfer(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
  await tester.pumpAndSettle();
}

Future<void> openUpdate(WidgetTester tester) async {
  await tapControl(tester, find.byKey(const Key('check-update')));
  expect(find.text('发现新版本 0.2.0'), findsOneWidget);
}

void testMacWidgets(String description, WidgetTesterCallback callback) {
  testWidgets(
    description,
    callback,
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}

void main() {
  testMacWidgets(
    'root options affect real scale while editor survives breakpoints, tabs and reset',
    (tester) async {
      await mountLab(tester, size: const Size(800, 800));
      final field = find.byKey(const Key('showcase-layout-input'));
      await tester.ensureVisible(field);
      await tester.enterText(field, 'Keep my text');
      final editor = tester.state<EditableTextState>(find.byType(EditableText));
      expect(ScreenSizeAdapter.scaleOf(editor.context), 1);
      await tapControl(tester, find.byKey(const Key('scaling-toggle')));
      expect(ScreenSizeAdapter.scaleOf(editor.context), 1.4);
      expect(tester.state(find.byType(EditableText)), same(editor));
      expect(editor.widget.controller.text, 'Keep my text');
      // At 1.4x the narrow layout folds parameters away to keep preview accessible.
      await tapControl(
        tester,
        find.byKey(const Key('compact-parameters')).first,
      );
      await tapControl(tester, find.byKey(const Key('desktop-scaling-toggle')));
      expect(ScreenSizeAdapter.scaleOf(editor.context), 1);
      await selectOption(tester, '手机 · 390 × 844', '平板 · 768 × 1024');
      await tapControl(tester, find.byKey(const Key('desktop-scaling-toggle')));
      expect(
        ScreenSizeAdapter.scaleOf(editor.context),
        closeTo(800 / 768, 0.001),
      );
      await tapControl(tester, find.byKey(const Key('theme-toggle')));
      expect(Theme.of(editor.context).brightness, Brightness.dark);
      await tapControl(tester, find.byKey(const Key('tab-1')));
      await tapControl(tester, find.byKey(const Key('tab-0')));
      expect(tester.state(find.byType(EditableText)), same(editor));
      await tapControl(tester, find.byKey(const Key('reset-settings')));
      final restored = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      expect(ScreenSizeAdapter.scaleOf(restored.context), 1);
      expect(restored.widget.controller.text, 'Keep my text');
      expect(find.text('手机 · 390 × 844'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testMacWidgets(
    'dialog mask and back controls change actual dismissal behavior',
    (tester) async {
      await mountLab(tester);
      await tapControl(tester, find.byKey(const Key('tab-1')));
      await tapControl(tester, find.byKey(const Key('mask-dismiss-toggle')));
      await tapControl(tester, find.byKey(const Key('escape-dismiss-toggle')));
      await tapControl(tester, find.byKey(const Key('show-overlay')));
      expect(find.text('浮层预览'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.tapAt(const Offset(15, 300));
      await tester.pumpAndSettle();
      expect(find.text('浮层预览'), findsOneWidget);
      await tapControl(tester, find.text('关闭预览'));
      await tapControl(tester, find.byKey(const Key('mask-dismiss-toggle')));
      await tapControl(tester, find.byKey(const Key('show-overlay')));
      await tester.tapAt(const Offset(15, 300));
      await tester.pumpAndSettle();
      expect(find.text('浮层预览'), findsNothing);
      expect(find.text('已关闭 · 对话框 #2'), findsOneWidget);
    },
  );

  testMacWidgets(
    'toast, timed loading and anchored popup run with selected controls',
    (tester) async {
      await mountLab(tester);
      await tapControl(tester, find.byKey(const Key('tab-1')));
      await selectOption(tester, '对话框', '轻提示');
      await selectOption(tester, '居中', '底部');
      await tapControl(tester, find.byKey(const Key('show-overlay')));
      expect(find.text('操作成功 · 提示 #1'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2200));
      await tester.pumpAndSettle();
      expect(find.text('操作成功 · 提示 #1'), findsNothing);
      await selectOption(tester, '轻提示', '加载中');
      // A spinner is continuous, so do not pumpAndSettle until its timer ends.
      await tester.tap(find.byKey(const Key('show-overlay')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('处理中，2 秒后结束…'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2100));
      await tester.pumpAndSettle();
      expect(find.text('处理中，2 秒后结束…'), findsNothing);
      await selectOption(tester, '加载中', '锚点气泡');
      await tapControl(tester, find.byKey(const Key('show-overlay')));
      expect(find.text('关闭气泡'), findsOneWidget);
      await tapControl(tester, find.text('关闭气泡'));
      expect(find.text('关闭气泡'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testMacWidgets('toast policy and duration control the active toast lane', (
    tester,
  ) async {
    await mountLab(tester);
    await tapControl(tester, find.byKey(const Key('tab-1')));
    await selectOption(tester, '对话框', '轻提示');
    await tapControl(tester, find.byKey(const Key('burst-toasts')));
    expect(find.text('操作成功 · 提示 #1'), findsOneWidget);
    expect(find.text('操作成功 · 提示 #3'), findsNothing);
    for (var number = 2; number <= 3; number++) {
      await tester.pump(const Duration(milliseconds: 2200));
      await tester.pumpAndSettle();
      expect(find.text('操作成功 · 提示 #$number'), findsOneWidget);
    }
    await tester.pump(const Duration(milliseconds: 2200));
    await tester.pumpAndSettle();
    await selectOption(tester, '依次排队', '替换上一条');
    await selectOption(tester, '居中', '顶部');
    final slider = find.byKey(const Key('overlay-duration'));
    await tester.tapAt(tester.getTopLeft(slider) + const Offset(20, 24));
    await tester.pumpAndSettle();
    expect(find.text('显示时长 · 1 秒'), findsOneWidget);
    await tapControl(tester, find.byKey(const Key('burst-toasts')));
    expect(find.text('操作成功 · 提示 #4'), findsNothing);
    expect(find.text('操作成功 · 提示 #6'), findsOneWidget);
    expect(tester.getCenter(find.text('操作成功 · 提示 #6')).dy, lessThan(450));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();
    expect(find.text('操作成功 · 提示 #6'), findsNothing);
  });

  testMacWidgets(
    'configured failed download supports cancel, retry and success',
    (tester) async {
      await mountLab(tester);
      await tapControl(tester, find.byKey(const Key('tab-2')));
      await tapControl(tester, find.byKey(const Key('fail-first-toggle')));
      await selectOption(tester, '标准 · 2 秒', '快速 · 0.6 秒');
      await openUpdate(tester);
      await tester.tap(find.byKey(const Key('perform-update')));
      await tester.pump();
      expect(find.text('正在模拟下载…'), findsOneWidget);
      expect(find.text('关闭'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('更新演示'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cancel-update')));
      await finishTransfer(tester);
      expect(find.text('下载已取消，可以重新尝试。'), findsOneWidget);
      await tester.tap(find.byKey(const Key('perform-update')));
      await finishTransfer(tester);
      expect(find.text('模拟下载失败，可以重试。'), findsOneWidget);
      await tester.tap(find.byKey(const Key('perform-update')));
      await finishTransfer(tester);
      expect(find.text('演示完成，没有安装任何更新。'), findsOneWidget);
      await tapControl(tester, find.text('关闭'));
      expect(find.text('演示完成，没有安装任何更新。'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testMacWidgets(
    'latest-version switch prevents execution and reset restores defaults',
    (tester) async {
      await mountLab(tester);
      await tapControl(tester, find.byKey(const Key('tab-2')));
      await tapControl(tester, find.byKey(const Key('up-to-date-toggle')));
      expect(
        tester
            .widget<Switch>(find.byKey(const Key('fail-first-toggle')))
            .onChanged,
        isNull,
      );
      await tapControl(tester, find.byKey(const Key('check-update')));
      expect(find.text('当前已是最新版本。'), findsOneWidget);
      expect(find.byKey(const Key('perform-update')), findsNothing);
      await tapControl(tester, find.text('关闭'));
      await tapControl(tester, find.byKey(const Key('reset-settings')));
      expect(
        tester.widget<Switch>(find.byKey(const Key('up-to-date-toggle'))).value,
        isFalse,
      );
      await openUpdate(tester);
      await tapControl(tester, find.text('关闭'));
    },
  );

  testMacWidgets(
    'update dialog stays visible after its panel scrolls above the viewport',
    (tester) async {
      await mountLab(tester, size: const Size(800, 600));
      await tapControl(tester, find.byKey(const Key('tab-2')));
      final button = find.byKey(const Key('check-update'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byType(ShowcaseUpdatePanel)).dy,
        lessThan(0),
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('perform-update')).hitTestable(),
        findsOneWidget,
      );
      await tapControl(tester, find.text('关闭'));
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    },
  );

  testMacWidgets('disposing during a configured transfer cleans up', (
    tester,
  ) async {
    await mountLab(tester);
    await tapControl(tester, find.byKey(const Key('tab-2')));
    await selectOption(tester, '标准 · 2 秒', '快速 · 0.6 秒');
    await openUpdate(tester);
    await tester.tap(find.byKey(const Key('perform-update')));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await finishTransfer(tester);
    expect(tester.takeException(), isNull);
  });

  testMacWidgets(
    'narrow window and large text keep navigation and preview usable',
    (tester) async {
      await mountLab(tester, size: const Size(360, 800));
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      for (var index = 0; index < 3; index++) {
        await tapControl(tester, find.byKey(Key('tab-$index')));
        expect(
          find.byKey(const Key('compact-parameters')).first,
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
      await tapControl(tester, find.byKey(const Key('tab-1')));
      await tapControl(tester, find.byKey(const Key('show-overlay')));
      expect(find.text('关闭预览'), findsOneWidget);
      await tapControl(tester, find.text('关闭预览'));
      expect(tester.takeException(), isNull);
    },
  );
}
