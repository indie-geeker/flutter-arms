import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_arms/app/bootstrap_failure_page.dart';
import 'package:flutter_arms/i18n/strings.g.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/auth_harness.dart';

void main() {
  testWidgets(
    'startup shows recoverable failure and creates app once after retry',
    (tester) async {
      await LocaleSettings.setLocale(AppLocale.en);
      final log = RecordingLog();
      var calls = 0;
      final completion = Completer<Widget>();
      await tester.pumpWidget(
        StartupGate(
          logger: log,
          initialize: () async {
            calls++;
            if (calls == 1) throw StateError('SYNTHETIC_SECRET');
            return completion.future;
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unable to start'), findsOneWidget);
      // Startup must not install a navigator that replaces the incoming Web URL.
      expect(find.byType(Navigator), findsNothing);
      expect(find.textContaining('SYNTHETIC_SECRET'), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(calls, 2);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      completion.complete(const MaterialApp(home: Text('Ready')));
      await tester.pumpAndSettle();
      expect(find.text('Ready'), findsOneWidget);
      await tester.pump();
      expect(calls, 2);
    },
  );

  testWidgets('a disposed startup attempt cannot update UI', (tester) async {
    final completion = Completer<Widget>();
    await tester.pumpWidget(
      StartupGate(logger: RecordingLog(), initialize: () => completion.future),
    );
    await tester.pumpWidget(const SizedBox());
    completion.complete(const Text('Late'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
