import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_arms/app/app.dart';
import 'package:flutter_arms/app/app_env.dart';
import 'package:flutter_arms/core/auth/auth_token_refresher.dart';
import 'package:flutter_arms/core/storage/kv_storage.dart';
import 'package:flutter_arms/features/auth/application/auth_token_refresher_impl.dart';
import 'package:flutter_arms/features/home/presentation/pages/home_tab_page.dart';
import 'package:flutter_arms/i18n/strings.g.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

// Run only in a disposable renamed app via tool/verify_template.dart --device.
// Separate invocations prove process-level persistence with the real plugins.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const phase = String.fromEnvironment('NATIVE_SMOKE_PHASE');
  testWidgets('native session persistence: $phase', (tester) async {
    expect(['seed', 'restore', 'signed-out'], contains(phase));
    final storage = await HiveKvStorage.open();
    addTearDown(storage.close);
    if (phase == 'seed') {
      expect(
        storage.getSessionMap() == null,
        isTrue,
        reason:
            'Use a new disposable application ID; never clear existing data.',
      );
      expect(storage.isOnboardingDone(), isFalse);
      await storage.markOnboardingDone();
    }
    await LocaleSettings.setLocale(
      AppLocaleUtils.parse(storage.getLocale() ?? 'en'),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appEnvProvider.overrideWithValue(AppEnv.fromFlavor(AppFlavor.dev)),
          kvStorageProvider.overrideWithValue(storage),
          authTokenRefresherProvider.overrideWith(
            (ref) => ref.read(authRemoteTokenRefresherProvider),
          ),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    if (phase == 'seed') {
      await tester.enterText(
        find.widgetWithText(TextField, 'Username'),
        'admin',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'admin',
      );
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeTabPage), findsOneWidget);
      expect(
        (storage.getSessionMap()?['user'] as Map?)?['id'] == 'mock-user-1',
        isTrue,
      );
      await tester.tap(find.text(t.home.profile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(storage.getThemeMode(), ThemeMode.dark);
      await tester.scrollUntilVisible(
        find.text('中文'),
        120,
        scrollable: find.byType(Scrollable),
      );
      await tester.pumpAndSettle();
      expect(find.text('中文').hitTestable(), findsOneWidget);
      await tester.tap(find.text('中文'));
      await tester.pumpAndSettle();
      expect(storage.getLocale(), 'zh');
    } else {
      expect(storage.getThemeMode(), ThemeMode.dark);
      expect(storage.getLocale(), 'zh');
      if (phase == 'restore') {
        expect(find.byType(HomeTabPage), findsOneWidget);
        expect(
          (storage.getSessionMap()?['user'] as Map?)?['id'] == 'mock-user-1',
          isTrue,
        );
        await tester.tap(find.text(t.home.profile));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(t.common.logout),
          150,
          scrollable: find.byType(Scrollable),
        );
        await tester.pumpAndSettle();
        expect(find.text(t.common.logout).hitTestable(), findsOneWidget);
        await tester.tap(find.text(t.common.logout));
        await tester.pumpAndSettle();
      }
      expect(storage.getSessionMap() == null, isTrue);
      expect(find.text(t.auth.welcomeBack), findsOneWidget);
    }
    // Safe diagnostics: neither session records nor credentials are printed.
    // ignore: avoid_print
    print('NATIVE_SMOKE_PASS phase=$phase pid=$pid');
    binding.reportData = {'phase': phase, 'pid': pid};
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
