import 'package:flutter_arms/core/storage/kv_storage.dart';
import 'package:flutter_arms/features/auth/data/models/auth_session_record.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_local_datasource.g.dart';

/// Persistence boundary for a complete, versioned session.
class AuthLocalDataSource {
  const AuthLocalDataSource(this._storage);
  final KvStorage _storage;

  AuthSessionRecord? readSession() {
    final json = _storage.getSessionMap();
    return json == null ? null : AuthSessionRecord.fromJson(json);
  }

  Future<void> saveSession(AuthSessionRecord record) =>
      _storage.saveSessionMap(record.toJson());

  Future<void> clearAuth() => _storage.clearSession();
}

@Riverpod(keepAlive: true)
AuthLocalDataSource authLocalDataSource(Ref ref) =>
    AuthLocalDataSource(ref.read(kvStorageProvider));
