import 'dart:async';

import 'package:flutter_arms/core/auth/auth_token_refresher.dart';
import 'package:flutter_arms/core/error/app_exception.dart';
import 'package:flutter_arms/features/auth/data/models/token_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/auth_harness.dart';

void main() {
  late AuthHarness h;
  const updated = TokenModel(
    accessToken: 'new-access',
    refreshToken: 'new-refresh',
  );
  setUp(() {
    h = AuthHarness(signedIn: true);
    when(() => h.remote.refreshToken(any())).thenAnswer((_) async => updated);
  });
  tearDown(() => h.dispose());

  test('refresh commits complete credentials for the same user', () async {
    expect(
      await h.refresher.refresh(h.session.revision),
      TokenRefreshResult.refreshed,
    );
    expect(h.session.accessToken, 'new-access');
    expect(h.session.refreshToken, 'new-refresh');
    expect(h.storage.record?['user'], alice.toJson());
  });

  test('reuses refresh token when server does not rotate it', () async {
    when(() => h.remote.refreshToken(any())).thenAnswer(
      (_) async => const TokenModel(accessToken: 'new', refreshToken: ''),
    );
    expect(
      await h.refresher.refresh(h.session.revision),
      TokenRefreshResult.refreshed,
    );
    expect(h.session.refreshToken, 'refresh-A');
  });

  test('network failure retains the session', () async {
    when(
      () => h.remote.refreshToken(any()),
    ).thenThrow(const NetworkException());
    expect(
      await h.refresher.refresh(h.session.revision),
      TokenRefreshResult.unavailable,
    );
    expect(h.session.accessToken, 'access-A');
  });

  test('terminal auth failure clears the matching session', () async {
    when(() => h.remote.refreshToken(any())).thenThrow(const AuthException());
    expect(
      await h.refresher.refresh(h.session.revision),
      TokenRefreshResult.rejected,
    );
    expect(h.session.accessToken, isNull);
    expect(h.storage.record, isNull);
  });

  test(
    'persistence failure keeps prior credentials and returns unavailable',
    () async {
      h.storage.failSave = true;
      expect(
        await h.refresher.refresh(h.session.revision),
        TokenRefreshResult.unavailable,
      );
      expect(h.session.accessToken, 'access-A');
    },
  );

  test('empty access token is not committed', () async {
    when(() => h.remote.refreshToken(any())).thenAnswer(
      (_) async =>
          const TokenModel(accessToken: '', refreshToken: 'new-refresh'),
    );
    expect(
      await h.refresher.refresh(h.session.revision),
      TokenRefreshResult.unavailable,
    );
    expect(h.session.accessToken, 'access-A');
  });

  test(
    'refresh completion after real logout cannot restore credentials',
    () async {
      final pending = Completer<TokenModel>();
      when(
        () => h.remote.refreshToken(any()),
      ).thenAnswer((_) => pending.future);
      final refreshing = h.refresher.refresh(h.session.revision);
      await h.repository.logout();
      pending.complete(updated);
      expect(await refreshing, TokenRefreshResult.superseded);
      expect(h.storage.record, isNull);
      expect(h.session.accessToken, isNull);
    },
  );

  test('old refresh rejection cannot sign out a newer user', () async {
    final pending = Completer<TokenModel>();
    when(() => h.remote.refreshToken(any())).thenAnswer((_) => pending.future);
    final refreshing = h.refresher.refresh(h.session.revision);
    when(
      () => h.remote.me(accessToken: any(named: 'accessToken')),
    ).thenAnswer((_) async => bob);
    await h.repository.login(username: 'b', password: 'x');
    pending.completeError(const AuthException());
    expect(await refreshing, TokenRefreshResult.superseded);
    expect(h.session.record?.user.id, 'B');
  });
}
