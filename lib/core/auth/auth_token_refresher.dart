import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_token_refresher.g.dart';

enum TokenRefreshResult { refreshed, unavailable, rejected, superseded }

/// A narrow session boundary for the transport. Credentials are never UI state.
abstract interface class AuthTokenRefresher {
  String get adapterName;
  String? get accessToken;
  String? get refreshToken;
  int get revision;
  Future<TokenRefreshResult> refresh(int expectedRevision);
  Future<void> invalidate(int expectedRevision);
}

final class NoopAuthTokenRefresher implements AuthTokenRefresher {
  const NoopAuthTokenRefresher();
  @override
  String get adapterName => 'noop';
  @override
  String? get accessToken => null;
  @override
  String? get refreshToken => null;
  @override
  int get revision => 0;
  @override
  Future<TokenRefreshResult> refresh(int expectedRevision) async =>
      TokenRefreshResult.unavailable;
  @override
  Future<void> invalidate(int expectedRevision) async {}
}

@Riverpod(keepAlive: true)
AuthTokenRefresher authTokenRefresher(Ref ref) =>
    const NoopAuthTokenRefresher();
