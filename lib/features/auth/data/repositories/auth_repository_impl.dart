import 'package:flutter_arms/core/error/app_exception.dart';
import 'package:flutter_arms/core/error/failure.dart';
import 'package:flutter_arms/core/error/failure_code.dart';
import 'package:flutter_arms/core/logger/app_log.dart';
import 'package:flutter_arms/core/result/result.dart';
import 'package:flutter_arms/features/auth/application/auth_session.dart';
import 'package:flutter_arms/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:flutter_arms/features/auth/data/models/auth_session_record.dart';
import 'package:flutter_arms/features/auth/data/models/user_model.dart';
import 'package:flutter_arms/features/auth/domain/entities/user.dart';
import 'package:flutter_arms/features/auth/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remote, this._session, this._logger);
  final AuthRemoteDataSource _remote;
  final AuthSession _session;
  final AppLog _logger;

  @override
  Future<Result<User>> login({
    required String username,
    required String password,
  }) async {
    try {
      final attempt = await _session.beginLogin();
      if (!_session.isCurrent(attempt)) return _cancelled;
      final token = await _remote.login({
        'username': username,
        'password': password,
      });
      if (!_session.isCurrent(attempt)) return _cancelled;
      if (token.accessToken.isEmpty || token.refreshToken.isEmpty) {
        return const Result.failure(Failure(code: FailureCode.badResponse));
      }
      // Candidate credentials are scoped to this request, never published early.
      final user = await _remote.me(accessToken: token.accessToken);
      final committed = await _session.commit(
        attempt,
        AuthSessionRecord(token: token, user: user),
      );
      return committed ? Result.success(user.toEntity()) : _cancelled;
    } on AppException catch (error) {
      return Result.failure(Failure.fromException(error));
    } on Object catch (error, stack) {
      _logger.error('auth login failed (${error.runtimeType})', null, stack);
      return const Result.failure(Failure(code: FailureCode.unknown));
    }
  }

  static const Result<User> _cancelled = Result.failure(
    Failure(code: FailureCode.cancelled),
  );

  @override
  Future<void> logout() {
    final access = _session.accessToken;
    final clearing = _session.clear();
    Future<void> revoke() async {
      if (access == null) return;
      try {
        await _remote.logout(accessToken: access);
      } on Object catch (error, stack) {
        _logger.warning(
          'remote logout failed (${error.runtimeType})',
          null,
          stack,
        );
      }
    }

    // Remote availability cannot delay local invalidation. Local failures remain visible.
    return Future.wait<void>([clearing, revoke()]).then((_) {});
  }

  @override
  Future<Result<User>> getCurrentUser() async {
    final user = _session.record?.user.toEntity();
    return user == null
        ? const Result.failure(Failure(code: FailureCode.auth))
        : Result.success(user);
  }
}
