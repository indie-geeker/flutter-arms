@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_arms_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screen_size_adapter/screen_size_adapter.dart';

void main() {
  testWidgets(
    'browser keeps the native boundary and interactive root scaling',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1100, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const ExampleApp());
      await tester.tap(find.byKey(const Key('tab-2')));
      await tester.pumpAndSettle();
      expect(find.text('请在原生应用中体验'), findsOneWidget);
      expect(find.byKey(const Key('check-update')), findsNothing);
      await tester.tap(find.byKey(const Key('tab-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('show-overlay')));
      await tester.pumpAndSettle();
      expect(find.text('浮层预览'), findsOneWidget);
      await tester.tap(find.text('关闭预览'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tab-0')));
      await tester.pumpAndSettle();
      final field = find.byKey(const Key('showcase-layout-input'));
      await tester.ensureVisible(field);
      await tester.enterText(field, 'Keep browser text');
      final editor = tester.state<EditableTextState>(find.byType(EditableText));
      await tester.tap(find.byKey(const Key('scaling-toggle')));
      await tester.pumpAndSettle();
      expect(ScreenSizeAdapter.scaleOf(editor.context), isNot(1));
      expect(editor.widget.controller.text, 'Keep browser text');
      expect(tester.takeException(), isNull);
    },
  );
}
