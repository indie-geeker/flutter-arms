import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_arms/core/constants/app_constants.dart';
import 'package:flutter_arms/core/theme/app_colors.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'kv_storage.g.dart';

/// Do not let a plugin decryption failure erase the only copy of the Hive key.
const protectedKeyStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(resetOnError: false, migrateWithBackup: true),
);

/// 键值存储接口。
abstract class KvStorage {
  /// Complete credentials and user, stored atomically in the encrypted box.
  Map<String, dynamic>? getSessionMap();
  Future<void> saveSessionMap(Map<String, dynamic> value);
  Future<void> clearSession();

  /// 读取主题模式。
  ThemeMode getThemeMode();

  /// 写入主题模式。
  Future<void> setThemeMode(String mode);

  /// 读取主题种子色。
  Color getThemeSeedColor();

  /// 写入主题种子色。
  Future<void> setThemeSeedColor(Color color);

  /// 是否完成引导页。
  bool isOnboardingDone();

  /// 标记引导页完成。
  Future<void> markOnboardingDone();

  /// 读取语言偏好。
  String? getLocale();

  /// 写入语言偏好。
  Future<void> setLocale(String locale);
}

/// Hive 存储实现。
class HiveKvStorage implements KvStorage {
  HiveKvStorage._(this._commonBox, this._secureBox);

  final Box<dynamic> _commonBox;
  final Box<dynamic> _secureBox;

  /// Opens only owned boxes. Failed key validation must never invoke Hive recovery.
  static Future<HiveKvStorage> open({
    String? path,
    FlutterSecureStorage secureStorage = protectedKeyStorage,
  }) async {
    if (path == null) {
      await Hive.initFlutter();
    } else {
      Hive.init(path);
    }
    for (final name in [
      AppConstants.commonBoxName,
      AppConstants.secureBoxName,
      AppConstants.keyBoxName,
    ]) {
      if (Hive.isBoxOpen(name)) throw StateError('Storage is already open');
    }
    Box<dynamic>? legacyBox;
    Box<dynamic>? secureBox;
    Box<dynamic>? commonBox;
    try {
      // A plugin/keychain error stops initialization; it is never a fallback signal.
      final encoded = await secureStorage.read(key: AppConstants.cipherKey);
      final protectedKey = encoded == null
          ? null
          : _validateKey(base64Url.decode(encoded));
      List<int>? legacyKey;
      if (await Hive.boxExists(AppConstants.keyBoxName)) {
        legacyBox = await Hive.openBox<dynamic>(
          AppConstants.keyBoxName,
          crashRecovery: false,
        );
        final Object? value = legacyBox.get(AppConstants.cipherKey);
        if (value != null) legacyKey = _validateKey(value);
      }
      if (protectedKey != null &&
          legacyKey != null &&
          !listEquals(protectedKey, legacyKey)) {
        throw StateError('Conflicting storage keys; recovery required');
      }
      final exists = await Hive.boxExists(AppConstants.secureBoxName);
      if (exists && protectedKey == null && legacyKey == null) {
        throw StateError('Encrypted data exists without its key');
      }
      final key = protectedKey ?? legacyKey ?? Hive.generateSecureKey();
      if (exists) {
        secureBox = await Hive.openBox<dynamic>(
          AppConstants.secureBoxName,
          encryptionCipher: HiveAesCipher(key),
          crashRecovery: false,
        );
      }
      if (protectedKey == null) {
        final value = base64UrlEncode(key);
        await secureStorage.write(key: AppConstants.cipherKey, value: value);
        if (await secureStorage.read(key: AppConstants.cipherKey) != value) {
          throw StateError('Secure key verification failed');
        }
      }
      secureBox ??= await Hive.openBox<dynamic>(
        AppConstants.secureBoxName,
        encryptionCipher: HiveAesCipher(key),
        crashRecovery: false,
      );
      commonBox = await Hive.openBox<dynamic>(
        AppConstants.commonBoxName,
        crashRecovery: false,
      );
      final storage = HiveKvStorage._(commonBox, secureBox);
      await storage._migrateSession(requireSignIn: legacyKey != null);
      if (legacyKey != null) {
        await legacyBox!.delete(AppConstants.cipherKey);
        await legacyBox.flush();
      }
      await legacyBox?.close();
      return storage;
    } on Object {
      // Keep files and migration sources; release only boxes opened by this attempt.
      if (legacyBox?.isOpen ?? false) await legacyBox!.close();
      if (secureBox?.isOpen ?? false) await secureBox!.close();
      if (commonBox?.isOpen ?? false) await commonBox!.close();
      rethrow;
    }
  }

  static List<int> _validateKey(Object value) {
    if (value is! List ||
        value.length != 32 ||
        value.any((byte) => byte is! int || byte < 0 || byte > 255)) {
      throw const FormatException('Invalid storage key');
    }
    return List<int>.from(value);
  }

  Future<void> _migrateSession({required bool requireSignIn}) async {
    var canRemoveLegacy = requireSignIn;
    if (requireSignIn) {
      // A plaintext-protected credential cannot become trusted by moving its key.
      await clearSession();
      await _secureBox.flush();
      if (getSessionMap() != null) {
        throw StateError('Session reset verification failed');
      }
    } else if (!_secureBox.containsKey(AppConstants.sessionKey)) {
      final access = _secureBox.get(AppConstants.accessTokenKey);
      final refresh = _secureBox.get(AppConstants.refreshTokenKey);
      final rawUser = _commonBox.get(AppConstants.userKey);
      Map<String, dynamic>? user;
      try {
        if (rawUser is String) {
          user = jsonDecode(rawUser) as Map<String, dynamic>;
        }
      } on Object {
        // Preserve malformed legacy source for recovery, but never authenticate it.
      }
      final complete =
          access is String &&
          access.isNotEmpty &&
          refresh is String &&
          refresh.isNotEmpty &&
          user != null &&
          user['id'] is String &&
          (user['id'] as String).isNotEmpty &&
          user['name'] is String &&
          user['email'] is String;
      if (complete) {
        final record = <String, dynamic>{
          'version': 1,
          'accessToken': access,
          'refreshToken': refresh,
          'user': user,
        };
        await saveSessionMap(record);
        await _secureBox.flush();
        if (jsonEncode(getSessionMap()) != jsonEncode(record)) {
          throw StateError('Session migration verification failed');
        }
        canRemoveLegacy = true;
      } else {
        await clearSession();
      }
    } else {
      try {
        final record = getSessionMap();
        canRemoveLegacy =
            record != null &&
            record['version'] == 1 &&
            record['accessToken'] is String &&
            record['refreshToken'] is String &&
            record['user'] is Map;
      } on Object {
        // AuthSession rejects the malformed record; retain its source.
      }
    }
    if (canRemoveLegacy) {
      await _secureBox.deleteAll([
        AppConstants.accessTokenKey,
        AppConstants.refreshTokenKey,
      ]);
      await _commonBox.delete(AppConstants.userKey);
    }
  }

  Future<void> close() async {
    await Future.wait<void>([
      if (_commonBox.isOpen) _commonBox.close(),
      if (_secureBox.isOpen) _secureBox.close(),
    ]);
  }

  @override
  Map<String, dynamic>? getSessionMap() {
    final raw = _secureBox.get(AppConstants.sessionKey);
    if (raw == null) return null;
    final value = jsonDecode(raw as String) as Map<String, dynamic>;
    return value['signedOut'] == true ? null : value;
  }

  @override
  Future<void> saveSessionMap(Map<String, dynamic> value) =>
      _secureBox.put(AppConstants.sessionKey, jsonEncode(value));

  @override
  Future<void> clearSession() => _secureBox.put(
    AppConstants.sessionKey,
    jsonEncode({'version': 1, 'signedOut': true}),
  );

  @override
  ThemeMode getThemeMode() {
    final raw = _commonBox.get(AppConstants.themeModeKey) as String?;
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == raw,
      orElse: () => ThemeMode.system,
    );
  }

  @override
  Future<void> setThemeMode(String mode) async {
    await _commonBox.put(AppConstants.themeModeKey, mode);
  }

  @override
  Color getThemeSeedColor() {
    final value = _commonBox.get(AppConstants.themeSeedColorKey) as int?;
    if (value == null) {
      return kDefaultSeedColor;
    }

    return Color(value);
  }

  @override
  Future<void> setThemeSeedColor(Color color) async {
    await _commonBox.put(AppConstants.themeSeedColorKey, color.toARGB32());
  }

  @override
  bool isOnboardingDone() =>
      (_commonBox.get(AppConstants.onboardingDoneKey) as bool?) ?? false;

  @override
  Future<void> markOnboardingDone() async {
    await _commonBox.put(AppConstants.onboardingDoneKey, true);
  }

  @override
  String? getLocale() => _commonBox.get(AppConstants.localeKey) as String?;

  @override
  Future<void> setLocale(String locale) async {
    await _commonBox.put(AppConstants.localeKey, locale);
  }
}

/// 存储依赖注入。
@Riverpod(keepAlive: true)
KvStorage kvStorage(Ref ref) =>
    throw StateError('KvStorage must be initialized and injected by bootstrap');
