import 'package:flutter_arms/core/error/failure.dart';
import 'package:flutter_arms/core/error/failure_code.dart';
import 'package:flutter_arms/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:flutter_arms/features/auth/data/models/auth_session_record.dart';
import 'package:flutter_arms/features/auth/data/models/user_model.dart';
import 'package:flutter_arms/features/auth/domain/entities/auth_session_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_session.g.dart';

/// Owns session state and serializes only local writes, never network calls.
@Riverpod(keepAlive: true)
class AuthSession extends _$AuthSession {
  late AuthLocalDataSource _local;
  AuthSessionRecord? _record;
  int _revision = 0;
  Future<void> _writes = Future<void>.value();

  @override
  AuthSessionState build() {
    _local = ref.read(authLocalDataSourceProvider);
    try {
      _record = _local.readSession();
      return AuthSessionState(
        revision: _revision,
        user: _record?.user.toEntity(),
      );
    } on Object {
      // Corrupt credentials must not authenticate. Preserve the source for recovery.
      return AuthSessionState(
        revision: _revision,
        error: const Failure(code: FailureCode.unknown),
      );
    }
  }

  int get revision => _revision;
  String? get accessToken => _record?.token.accessToken;
  String? get refreshToken => _record?.token.refreshToken;
  AuthSessionRecord? get record => _record;

  bool isCurrent(int expected) => ref.mounted && expected == _revision;

  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _writes.then((_) => action());
    // A failed write must not poison the queue. The caller still receives its error.
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<int> beginLogin() async {
    final attempt = ++_revision;
    _record = null;
    state = AuthSessionState(revision: attempt);
    await _clearAt(attempt);
    return attempt;
  }

  Future<bool> commit(int expected, AuthSessionRecord record) {
    return _serialize(() async {
      if (!isCurrent(expected)) return false;
      await _local.saveSession(record);
      if (!isCurrent(expected)) return false;
      _record = record;
      state = AuthSessionState(
        revision: _revision,
        user: record.user.toEntity(),
      );
      return true;
    });
  }

  Future<void> clear({int? expectedRevision}) {
    if (expectedRevision != null && !isCurrent(expectedRevision)) {
      return Future<void>.value();
    }
    final clearedRevision = ++_revision;
    _record = null;
    state = AuthSessionState(revision: clearedRevision);
    return _clearAt(clearedRevision);
  }

  Future<void> _clearAt(int expected) async {
    try {
      await _serialize(() async {
        if (isCurrent(expected)) await _local.clearAuth();
      });
    } on Object {
      if (isCurrent(expected)) {
        state = AuthSessionState(
          revision: _revision,
          error: const Failure(code: FailureCode.unknown),
        );
      }
      rethrow;
    }
  }
}
