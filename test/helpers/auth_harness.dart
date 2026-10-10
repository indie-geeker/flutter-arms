import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_arms/core/logger/app_log.dart';
import 'package:flutter_arms/core/storage/kv_storage.dart';
import 'package:flutter_arms/features/auth/application/auth_providers.dart';
import 'package:flutter_arms/features/auth/application/auth_session.dart';
import 'package:flutter_arms/features/auth/application/auth_token_refresher_impl.dart';
import 'package:flutter_arms/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:flutter_arms/features/auth/data/models/auth_session_record.dart';
import 'package:flutter_arms/features/auth/data/models/token_model.dart';
import 'package:flutter_arms/features/auth/data/models/user_model.dart';
import 'package:flutter_arms/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mocktail/mocktail.dart';

const alice = UserModel(id: 'A', name: 'Alice', email: 'a@example.invalid');
const bob = UserModel(id: 'B', name: 'Bob', email: 'b@example.invalid');
const credentials = TokenModel(
  accessToken: 'access-A',
  refreshToken: 'refresh-A',
);

class MemoryAuthStorage extends Mock implements KvStorage {
  Map<String, dynamic>? record;
  bool failSave = false;
  bool failClear = false;
  Completer<void>? writeStarted;
  Completer<void>? releaseWrite;

  @override
  Map<String, dynamic>? getSessionMap() => record == null
      ? null
      : jsonDecode(jsonEncode(record)) as Map<String, dynamic>;
  @override
  Future<void> saveSessionMap(Map<String, dynamic> value) async {
    if (failSave) throw StateError('storage unavailable');
    writeStarted?.complete();
    await releaseWrite?.future;
    record = jsonDecode(jsonEncode(value)) as Map<String, dynamic>;
  }

  @override
  Future<void> clearSession() async {
    if (failClear) throw StateError('storage unavailable');
    record = null;
  }

  @override
  ThemeMode getThemeMode() => ThemeMode.system;
  @override
  Color getThemeSeedColor() => Colors.blue;
  @override
  String? getLocale() => null;
  @override
  bool isOnboardingDone() => true;
}

class MockAuthRemote extends Mock implements AuthRemoteDataSource {}

class RecordingLog implements AppLog {
  final messages = <String>[];
  @override
  void debug(Object message, [Object? error, StackTrace? stackTrace]) =>
      messages.add('$message');
  @override
  void info(Object message, [Object? error, StackTrace? stackTrace]) =>
      messages.add('$message');
  @override
  void warning(Object message, [Object? error, StackTrace? stackTrace]) =>
      messages.add('$message');
  @override
  void error(Object message, [Object? error, StackTrace? stackTrace]) =>
      messages.add('$message');
  @override
  void handle(Object error, StackTrace? stackTrace, [String? context]) =>
      messages.add(context ?? 'error');
}

class AuthHarness {
  AuthHarness({bool signedIn = false}) {
    if (signedIn) {
      storage.record = AuthSessionRecord(
        token: credentials,
        user: alice,
      ).toJson();
    }
    container = ProviderContainer(
      overrides: [
        kvStorageProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWith(
          (ref) => AuthRepositoryImpl(
            remote,
            ref.read(authSessionProvider.notifier),
            logger,
          ),
        ),
      ],
    );
    session = container.read(authSessionProvider.notifier);
    repository = AuthRepositoryImpl(remote, session, logger);
    refresher = AuthRemoteTokenRefresher(remote, session, logger);
    when(() => remote.login(any())).thenAnswer((_) async => credentials);
    when(
      () => remote.me(accessToken: any(named: 'accessToken')),
    ).thenAnswer((_) async => alice);
    when(
      () => remote.logout(accessToken: any(named: 'accessToken')),
    ).thenAnswer((_) async {});
  }
  final storage = MemoryAuthStorage();
  final remote = MockAuthRemote();
  final logger = RecordingLog();
  late final ProviderContainer container;
  late final AuthSession session;
  late final AuthRepositoryImpl repository;
  late final AuthRemoteTokenRefresher refresher;
  void dispose() => container.dispose();
}
