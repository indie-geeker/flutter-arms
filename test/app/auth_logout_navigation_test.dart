import 'package:flutter/material.dart';
import 'package:flutter_arms/app/app.dart';
import 'package:flutter_arms/app/app_env.dart';
import 'package:flutter_arms/core/storage/kv_storage.dart';
import 'package:flutter_arms/features/auth/application/auth_providers.dart';
import 'package:flutter_arms/features/auth/data/datasources/retrofit_auth_remote_datasource.dart';
import 'package:flutter_arms/features/home/presentation/pages/home_tab_page.dart';
import 'package:flutter_arms/i18n/strings.g.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/auth_harness.dart';

void main() {
  late MemoryAuthStorage storage;
  late MockAuthRemote remote;
  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
    storage = MemoryAuthStorage();
    remote = MockAuthRemote();
    when(() => remote.login(any())).thenAnswer((_) async => credentials);
    when(
      () => remote.me(accessToken: any(named: 'accessToken')),
    ).thenAnswer((_) async => alice);
    when(
      () => remote.logout(accessToken: any(named: 'accessToken')),
    ).thenAnswer((_) async {});
  });

  Widget app({void Function(WidgetRef)? capture}) => ProviderScope(
    overrides: [
      appEnvProvider.overrideWithValue(AppEnv.fromFlavor(AppFlavor.dev)),
      kvStorageProvider.overrideWithValue(storage),
      authRemoteDataSourceProvider.overrideWithValue(remote),
    ],
    child: Consumer(
      builder: (context, ref, child) {
        capture?.call(ref);
        return const App();
      },
    ),
  );

  testWidgets('real login/logout repeatedly lands on a root login page', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      expect(find.text('Welcome back'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Username'),
        'alice',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'synthetic',
      );
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeTabPage), findsOneWidget);
      expect(storage.record?['user'], alice.toJson());
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Logout'),
        120,
        scrollable: find.byType(Scrollable),
      );
      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(storage.record, isNull);
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('successful session commit reevaluates login route', (
    tester,
  ) async {
    late WidgetRef ref;
    await tester.pumpWidget(app(capture: (value) => ref = value));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    await ref
        .read(authRepositoryProvider)
        .login(username: 'alice', password: 'synthetic');
    await tester.pumpAndSettle();
    expect(find.byType(HomeTabPage), findsOneWidget);
  });
  testWidgets(
    'failed durable logout is visible and retry clears only sign-in data',
    (tester) async {
      late WidgetRef ref;
      await tester.pumpWidget(app(capture: (value) => ref = value));
      await tester.pumpAndSettle();
      await ref
          .read(authRepositoryProvider)
          .login(username: 'alice', password: 'synthetic');
      await tester.pumpAndSettle();
      storage.failClear = true;
      await expectLater(
        ref.read(authRepositoryProvider).logout(),
        throwsStateError,
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Sign-in data needs attention'),
        findsOneWidget,
      );
      storage.failClear = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sign-in data needs attention'), findsNothing);
      expect(storage.record, isNull);
      expect(find.text('Welcome back'), findsOneWidget);
    },
  );
}
