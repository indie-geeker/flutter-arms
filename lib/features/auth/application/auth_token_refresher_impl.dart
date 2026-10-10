import 'package:flutter_arms/core/auth/auth_token_refresher.dart';
import 'package:flutter_arms/core/error/app_exception.dart';
import 'package:flutter_arms/core/logger/app_log.dart';
import 'package:flutter_arms/core/logger/app_logger.dart';
import 'package:flutter_arms/features/auth/application/auth_session.dart';
import 'package:flutter_arms/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:flutter_arms/features/auth/data/datasources/retrofit_auth_remote_datasource.dart';
import 'package:flutter_arms/features/auth/data/models/auth_session_record.dart';
import 'package:flutter_arms/features/auth/data/models/token_model.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_token_refresher_impl.g.dart';

final class AuthRemoteTokenRefresher implements AuthTokenRefresher {
  const AuthRemoteTokenRefresher(this._remote, this._session, this._logger);
  final AuthRemoteDataSource _remote;
  final AuthSession _session;
  final AppLog _logger;

  @override
  String get adapterName => 'auth_remote';
  @override
  String? get accessToken => _session.accessToken;
  @override
  String? get refreshToken => _session.refreshToken;
  @override
  int get revision => _session.revision;

  @override
  Future<void> invalidate(int expectedRevision) =>
      _session.clear(expectedRevision: expectedRevision);

  @override
  Future<TokenRefreshResult> refresh(int expectedRevision) async {
    final previous = _session.record;
    if (previous == null || !_session.isCurrent(expectedRevision)) {
      return TokenRefreshResult.superseded;
    }
    try {
      final token = await _remote.refreshToken({
        'refreshToken': previous.token.refreshToken,
      });
      if (!_session.isCurrent(expectedRevision)) {
        return TokenRefreshResult.superseded;
      }
      if (token.accessToken.isEmpty) return TokenRefreshResult.unavailable;
      final committed = await _session.commit(
        expectedRevision,
        AuthSessionRecord(
          user: previous.user,
          token: TokenModel(
            accessToken: token.accessToken,
            refreshToken: token.refreshToken.isEmpty
                ? previous.token.refreshToken
                : token.refreshToken,
          ),
        ),
      );
      return committed
          ? TokenRefreshResult.refreshed
          : TokenRefreshResult.superseded;
    } on AuthException {
      if (!_session.isCurrent(expectedRevision)) {
        return TokenRefreshResult.superseded;
      }
      await invalidate(expectedRevision);
      return TokenRefreshResult.rejected;
    } on Object catch (error, stack) {
      _logger.warning(
        'auth refresh unavailable (${error.runtimeType})',
        null,
        stack,
      );
      return _session.isCurrent(expectedRevision)
          ? TokenRefreshResult.unavailable
          : TokenRefreshResult.superseded;
    }
  }
}

@Riverpod(keepAlive: true)
AuthTokenRefresher authRemoteTokenRefresher(Ref ref) =>
    AuthRemoteTokenRefresher(
      ref.read(authRefreshRemoteDataSourceProvider),
      ref.read(authSessionProvider.notifier),
      ref.read(appLoggerProvider),
    );
