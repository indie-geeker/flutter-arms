import 'dart:convert';
import 'dart:io';

import 'package:flutter_arms/core/constants/app_constants.dart';
import 'package:flutter_arms/core/storage/hive_storage_initializer.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:mocktail/mocktail.dart';

class _Secure extends Mock implements FlutterSecureStorage {}

void main() {
  late Directory dir;
  late _Secure secure;
  String? key;
  final cipher = List<int>.generate(32, (i) => i + 1);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('arms-storage-test-');
    Hive.init(dir.path);
    secure = _Secure();
    key = null;
    when(
      () => secure.read(key: AppConstants.cipherKey),
    ).thenAnswer((_) async => key);
    when(
      () => secure.write(
        key: AppConstants.cipherKey,
        value: any(named: 'value'),
      ),
    ).thenAnswer((call) async => key = call.namedArguments[#value] as String?);
  });
  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<void> seed({bool legacy = false}) async {
    final box = await Hive.openBox<dynamic>(
      AppConstants.secureBoxName,
      encryptionCipher: HiveAesCipher(cipher),
    );
    await box.put(AppConstants.accessTokenKey, 'old-access');
    await box.put(AppConstants.refreshTokenKey, 'old-refresh');
    final common = await Hive.openBox<dynamic>(AppConstants.commonBoxName);
    await common.put(
      AppConstants.userKey,
      jsonEncode({'id': 'A', 'name': 'Alice', 'email': 'a@invalid.test'}),
    );
    await common.put(AppConstants.localeKey, 'zh');
    await common.put('business_note', 'must survive');
    if (legacy) {
      final legacyBox = await Hive.openBox<dynamic>(AppConstants.keyBoxName);
      await legacyBox.put(AppConstants.cipherKey, cipher);
      await legacyBox.put('unrelated', 'preserve');
    } else {
      key = base64UrlEncode(cipher);
    }
    await Hive.close();
  }

  HiveStorageInitializer initializer() =>
      HiveStorageInitializer(path: dir.path, secureStorage: secure);

  test('secure read failure cannot create a plaintext key box', () async {
    when(
      () => secure.read(key: AppConstants.cipherKey),
    ).thenThrow(StateError('unavailable'));
    await expectLater(initializer().initialize(), throwsA(anything));
    expect(await Hive.boxExists(AppConstants.keyBoxName), isFalse);
    expect(await Hive.boxExists(AppConstants.secureBoxName), isFalse);
  });

  test(
    'secure write failure does not create encrypted data with an orphan key',
    () async {
      when(
        () => secure.write(
          key: AppConstants.cipherKey,
          value: any(named: 'value'),
        ),
      ).thenThrow(StateError('write unavailable'));
      await expectLater(initializer().initialize(), throwsA(anything));
      expect(await Hive.boxExists(AppConstants.keyBoxName), isFalse);
      expect(await Hive.boxExists(AppConstants.secureBoxName), isFalse);
    },
  );

  test(
    'fresh storage securely persists its key and can reopen its session',
    () async {
      final owner = initializer();
      final storage = await owner.initialize();
      expect(key, isNotNull);
      expect(await Hive.boxExists(AppConstants.keyBoxName), isFalse);
      await storage.saveSessionMap({
        'version': 1,
        'accessToken': 'a',
        'refreshToken': 'r',
        'user': {'id': 'A', 'name': 'Alice', 'email': 'a@invalid.test'},
      });
      await owner.close();
      final reopened = await initializer().initialize();
      expect(reopened.getSessionMap()?['accessToken'], 'a');
    },
  );

  test(
    'valid legacy fields migrate together and preserve ordinary data',
    () async {
      await seed();
      final owner = initializer();
      final storage = await owner.initialize();
      expect(storage.getSessionMap()?['accessToken'], 'old-access');
      expect(storage.getSessionMap()?['user'], {
        'id': 'A',
        'name': 'Alice',
        'email': 'a@invalid.test',
      });
      expect(storage.getLocale(), 'zh');
      expect(
        Hive.box<dynamic>(AppConstants.commonBoxName).get('business_note'),
        'must survive',
      );
      expect(
        Hive.box<dynamic>(
          AppConstants.secureBoxName,
        ).containsKey(AppConstants.accessTokenKey),
        isFalse,
      );
      await owner.close();
      final reopened = await initializer().initialize();
      expect(reopened.getSessionMap()?['accessToken'], 'old-access');
    },
  );

  test('plaintext legacy key migrates once and requires a new login', () async {
    await seed(legacy: true);
    final storage = await initializer().initialize();
    expect(key, base64UrlEncode(cipher));
    expect(storage.getSessionMap(), isNull);
    final legacy = await Hive.openBox<dynamic>(AppConstants.keyBoxName);
    expect(legacy.containsKey(AppConstants.cipherKey), isFalse);
    expect(legacy.get('unrelated'), 'preserve');
    expect(storage.getLocale(), 'zh');
  });

  test('failed migration retains its legacy key and data for retry', () async {
    await seed(legacy: true);
    when(
      () => secure.write(
        key: AppConstants.cipherKey,
        value: any(named: 'value'),
      ),
    ).thenThrow(StateError('unavailable'));
    await expectLater(initializer().initialize(), throwsA(anything));
    final legacy = await Hive.openBox<dynamic>(AppConstants.keyBoxName);
    expect(legacy.get(AppConstants.cipherKey), cipher);
    final data = await Hive.openBox<dynamic>(
      AppConstants.secureBoxName,
      encryptionCipher: HiveAesCipher(cipher),
      crashRecovery: false,
    );
    expect(data.get(AppConstants.accessTokenKey), 'old-access');
  });

  test('missing key never overwrites an existing encrypted file', () async {
    await seed();
    key = null;
    final file = File('${dir.path}/${AppConstants.secureBoxName}.hive');
    final before = await file.readAsBytes();
    await expectLater(initializer().initialize(), throwsA(anything));
    expect(await file.readAsBytes(), before);
    expect(key, isNull);
  });

  test('wrong key fails without Hive crash recovery truncating data', () async {
    await seed();
    key = base64UrlEncode(List<int>.filled(32, 77));
    final file = File('${dir.path}/${AppConstants.secureBoxName}.hive');
    final before = await file.readAsBytes();
    await expectLater(initializer().initialize(), throwsA(anything));
    expect(await file.readAsBytes(), before);
  });

  test('conflicting secure and plaintext keys are not overwritten', () async {
    await seed(legacy: true);
    key = base64UrlEncode(List<int>.filled(32, 66));
    final before = key;
    await expectLater(initializer().initialize(), throwsA(anything));
    expect(key, before);
  });

  test(
    'concurrent initialize calls share one operation and failures can retry',
    () async {
      final owner = initializer();
      final first = owner.initialize();
      expect(identical(first, owner.initialize()), isTrue);
      await first;
      verify(
        () => secure.write(
          key: AppConstants.cipherKey,
          value: any(named: 'value'),
        ),
      ).called(1);
      await owner.close();
      when(
        () => secure.read(key: AppConstants.cipherKey),
      ).thenThrow(StateError('temporarily locked'));
      final retryOwner = initializer();
      await expectLater(retryOwner.initialize(), throwsA(anything));
      when(
        () => secure.read(key: AppConstants.cipherKey),
      ).thenAnswer((_) async => key);
      await expectLater(retryOwner.initialize(), completes);
    },
  );
}
