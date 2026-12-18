import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_arms/app/app_router.dart';
import 'package:flutter_arms/core/storage/kv_storage.dart';
import 'package:flutter_arms/i18n/strings.g.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:super_overlay/super_overlay.dart';

class _MockKvStorage extends Mock implements KvStorage {}

class _TestRouter extends RootStackRouter {
  @override
  List<AutoRoute> get routes => <AutoRoute>[
    AutoRoute(page: OnboardingRoute.page, initial: true),
    AutoRoute(page: LoginRoute.page),
  ];
}

void main() {
  late _MockKvStorage mockKvStorage;

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
    mockKvStorage = _MockKvStorage();
    when(() => mockKvStorage.isOnboardingDone()).thenReturn(false);
    when(() => mockKvStorage.markOnboardingDone()).thenAnswer((_) async {});
  });

  Future<void> pumpOnboarding(
    WidgetTester tester, {
    bool disableAnimations = false,
  }) async {
    final overlay = SuperOverlay.integration();
    final router = _TestRouter();
    addTearDown(overlay.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [kvStorageProvider.overrideWithValue(mockKvStorage)],
          child: MaterialApp.router(
            routerConfig: router.config(
              navigatorObservers: () => [overlay.observer],
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: disableAnimations,
              ),
              child: overlay.builder(context, child),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
  }

  testWidgets('completion ignores repeated taps while storage is pending', (
    tester,
  ) async {
    final write = Completer<void>();
    when(() => mockKvStorage.markOnboardingDone())
        .thenAnswer((_) => write.future);
    await pumpOnboarding(tester);
    await tester.tap(find.text('Skip'));
    await tester.tap(find.text('Skip'));
    await tester.pump();
    verify(() => mockKvStorage.markOnboardingDone()).called(1);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Skip'))
          .onPressed,
      isNull,
    );
    write.complete();
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('failed completion stays on onboarding and can retry', (
    tester,
  ) async {
    when(() => mockKvStorage.markOnboardingDone())
        .thenThrow(StateError('write failed'));
    await pumpOnboarding(tester);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(find.text('Welcome back'), findsNothing);
    expect(find.text(t.errors.unknown), findsOneWidget);
    expect(tester.takeException(), isNull);
    when(() => mockKvStorage.markOnboardingDone()).thenAnswer((_) async {});
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('reduced motion advances immediately without dot animation', (
    tester,
  ) async {
    await pumpOnboarding(tester, disableAnimations: true);
    await tester.tap(find.text('Next'));
    await tester.pump();

    final pageView = tester.widget<PageView>(find.byType(PageView));
    expect(pageView.controller!.page, 1);
    expect(find.text('Easy to change'), findsOneWidget);
    for (final dot in tester.widgetList<AnimatedContainer>(
      find.byType(AnimatedContainer),
    )) {
      expect(dot.duration, Duration.zero);
    }
  });

  testWidgets('swipe changes the visible slide', (tester) async {
    await pumpOnboarding(tester);

    expect(find.text('Start fast'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();

    expect(find.text('Easy to change'), findsOneWidget);
  });

  testWidgets('shows start cta on the last slide', (tester) async {
    await pumpOnboarding(tester);

    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();

    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
  });

  testWidgets('skip completes onboarding and navigates to login', (
    tester,
  ) async {
    await pumpOnboarding(tester);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    verify(() => mockKvStorage.markOnboardingDone()).called(1);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('start cta completes onboarding and navigates to login', (
    tester,
  ) async {
    await pumpOnboarding(tester);

    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    verify(() => mockKvStorage.markOnboardingDone()).called(1);
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
