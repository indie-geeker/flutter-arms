import 'package:flutter/material.dart';
import 'package:flutter_arms/core/storage/kv_storage.dart';
import 'package:flutter_arms/features/auth/presentation/pages/login_page.dart';
import 'package:flutter_arms/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:flutter_arms/i18n/strings.g.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/auth_harness.dart';

void main() {
  setUpAll(() => LocaleSettings.setLocale(AppLocale.zh));
  for (final width in [360.0, 390.0, 600.0, 768.0, 1440.0]) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('login and onboarding at $width pixels, font scale $scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        for (final locale in [AppLocale.en, AppLocale.zh]) {
          LocaleSettings.setLocaleSync(locale);
          for (final page in [const LoginPage(), const OnboardingPage()]) {
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  kvStorageProvider.overrideWithValue(MemoryAuthStorage()),
                ],
                child: TranslationProvider(
                  child: MaterialApp(
                    home: page,
                    builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(textScaler: TextScaler.linear(scale)),
                      child: child!,
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            if (page is LoginPage) {
              expect(
                tester.getSize(find.byType(TextField).first).width,
                lessThanOrEqualTo(480),
              );
              await tester.ensureVisible(
                find.widgetWithText(
                  FilledButton,
                  locale == AppLocale.en ? 'Sign in' : '登录',
                ),
              );
              expect(tester.takeException(), isNull);
            }
            await tester.pumpWidget(const SizedBox());
          }
        }
      });
    }
  }
}
