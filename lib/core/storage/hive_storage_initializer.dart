import 'package:flutter_arms/core/storage/kv_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Owns a single in-flight initialization and releases it on retry/disposal.
final class HiveStorageInitializer {
  HiveStorageInitializer({this.path, this.secureStorage = protectedKeyStorage});
  final String? path;
  final FlutterSecureStorage secureStorage;
  Future<HiveKvStorage>? _pending;

  Future<HiveKvStorage> initialize() => _pending ??= _open();

  Future<HiveKvStorage> _open() async {
    try {
      return await HiveKvStorage.open(path: path, secureStorage: secureStorage);
    } on Object {
      _pending = null;
      rethrow;
    }
  }

  Future<void> close() async {
    final pending = _pending;
    if (pending == null) return;
    try {
      await (await pending).close();
    } finally {
      _pending = null;
    }
  }
}
