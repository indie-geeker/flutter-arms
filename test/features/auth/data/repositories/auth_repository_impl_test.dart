import 'dart:async';

import 'package:flutter_arms/core/error/app_exception.dart';
import 'package:flutter_arms/core/error/failure_code.dart';
import 'package:flutter_arms/features/auth/application/auth_session.dart';
import 'package:flutter_arms/features/auth/data/models/token_model.dart';
import 'package:flutter_arms/features/auth/data/models/user_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/auth_harness.dart';

void main() {
  late AuthHarness h;
  setUp(() => h = AuthHarness());
  tearDown(() => h.dispose());

  test('publishes one complete session after login and me', () async {
    when(() => h.remote.me(accessToken: 'access-A')).thenAnswer((_) async {
      expect(h.session.accessToken, isNull);
      expect(h.storage.record, isNull);
      return alice;
    });
    final result = await h.repository.login(
      username: 'alice',
      password: 'secret',
    );
    expect(result.data, alice.toEntity());
    expect(h.container.read(authSessionProvider).user, alice.toEntity());
    expect(h.storage.record?['accessToken'], 'access-A');
    expect(h.storage.record?['user'], alice.toJson());
  });

  test('failed me does not persist candidate tokens', () async {
    when(
      () => h.remote.me(accessToken: any(named: 'accessToken')),
    ).thenThrow(const NetworkException());
    final result = await h.repository.login(username: 'a', password: 'secret');
    expect(result.failure?.code, FailureCode.network);
    expect(h.storage.record, isNull);
    expect(h.session.accessToken, isNull);
  });

  test(
    'storage write failure returns failure without publishing auth',
    () async {
      h.storage.failSave = true;
      final result = await h.repository.login(
        username: 'a',
        password: 'secret',
      );
      expect(result.failure?.code, FailureCode.unknown);
      expect(h.container.read(authSessionProvider).isAuthenticated, isFalse);
      expect(h.storage.record, isNull);
    },
  );

  test('remote failure maps to Result', () async {
    when(() => h.remote.login(any())).thenThrow(const UnknownException());
    expect(
      (await h.repository.login(username: 'a', password: 'x')).failure?.code,
      FailureCode.unknown,
    );
  });

  test('empty credentials do not call me or create a session', () async {
    when(() => h.remote.login(any())).thenAnswer(
      (_) async => const TokenModel(accessToken: '', refreshToken: ''),
    );
    expect(
      (await h.repository.login(username: 'a', password: 'x')).failure?.code,
      FailureCode.badResponse,
    );
    verifyNever(() => h.remote.me(accessToken: any(named: 'accessToken')));
  });

  test('logout revokes captured identity and clears local session', () async {
    await h.repository.login(username: 'a', password: 'x');
    await h.repository.logout();
    verify(() => h.remote.logout(accessToken: 'access-A')).called(1);
    expect(h.session.accessToken, isNull);
    expect(h.storage.record, isNull);
  });

  test('remote logout failure cannot preserve local credentials', () async {
    await h.repository.login(username: 'a', password: 'x');
    when(
      () => h.remote.logout(accessToken: any(named: 'accessToken')),
    ).thenThrow(const NetworkException());
    await h.repository.logout();
    expect(h.storage.record, isNull);
    expect(h.container.read(authSessionProvider).isAuthenticated, isFalse);
  });

  test(
    'local cleanup failure is surfaced while memory credentials are invalid',
    () async {
      await h.repository.login(username: 'a', password: 'x');
      h.storage.failClear = true;
      await expectLater(h.repository.logout(), throwsStateError);
      expect(h.session.accessToken, isNull);
      expect(h.container.read(authSessionProvider).error, isNotNull);
      h.storage.failClear = false;
      await h.repository.logout();
      expect(h.storage.record, isNull);
    },
  );

  test('A logout followed by B login exposes B instead of cached A', () async {
    await h.repository.login(username: 'a', password: 'x');
    expect((await h.repository.getCurrentUser()).data?.id, 'A');
    await h.repository.logout();
    expect(
      (await h.repository.getCurrentUser()).failure?.code,
      FailureCode.auth,
    );
    when(
      () => h.remote.me(accessToken: any(named: 'accessToken')),
    ).thenAnswer((_) async => bob);
    await h.repository.login(username: 'b', password: 'x');
    expect((await h.repository.getCurrentUser()).data?.id, 'B');
    expect(h.container.read(authSessionProvider).user?.id, 'B');
  });

  test('late login A cannot overwrite completed login B', () async {
    final pending = Completer<UserModel>();
    final started = Completer<void>();
    when(() => h.remote.me(accessToken: any(named: 'accessToken'))).thenAnswer((
      _,
    ) {
      started.complete();
      return pending.future;
    });
    final first = h.repository.login(username: 'a', password: 'x');
    await started.future;
    when(
      () => h.remote.me(accessToken: any(named: 'accessToken')),
    ).thenAnswer((_) async => bob);
    await h.repository.login(username: 'b', password: 'x');
    pending.complete(alice);
    expect((await first).failure?.code, FailureCode.cancelled);
    expect(h.container.read(authSessionProvider).user?.id, 'B');
  });

  test(
    'logout queued during persistence wins even after write completes',
    () async {
      h.storage.writeStarted = Completer<void>();
      h.storage.releaseWrite = Completer<void>();
      final login = h.repository.login(username: 'a', password: 'x');
      await h.storage.writeStarted!.future;
      final logout = h.repository.logout();
      expect(h.session.accessToken, isNull);
      h.storage.releaseWrite!.complete();
      expect((await login).failure?.code, FailureCode.cancelled);
      await logout;
      expect(h.storage.record, isNull);
    },
  );
}
