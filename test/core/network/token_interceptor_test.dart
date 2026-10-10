import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_arms/core/auth/auth_token_refresher.dart';
import 'package:flutter_arms/core/network/token_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/http_adapter.dart';

class _Session implements AuthTokenRefresher {
  @override
  String get adapterName => 'fixture';
  @override
  String? accessToken = 'old';
  @override
  String? refreshToken = 'refresh';
  @override
  int revision = 1;
  int refreshCalls = 0;
  int invalidations = 0;
  Future<TokenRefreshResult> Function()? action;
  @override
  Future<TokenRefreshResult> refresh(int expectedRevision) async {
    refreshCalls++;
    final result =
        await (action?.call() ?? Future.value(TokenRefreshResult.refreshed));
    if (revision != expectedRevision) return TokenRefreshResult.superseded;
    if (result == TokenRefreshResult.refreshed) accessToken = 'new';
    return result;
  }

  @override
  Future<void> invalidate(int expectedRevision) async {
    if (revision != expectedRevision) return;
    invalidations++;
    revision++;
    accessToken = null;
    refreshToken = null;
  }
}

void main() {
  late _Session session;
  late Dio dio;
  late CallbackAdapter adapter;
  setUp(() {
    session = _Session();
    adapter = CallbackAdapter(
      (o) => jsonResponse(
        {},
        o.headers['Authorization'] == 'Bearer new' ? 200 : 401,
      ),
    );
    dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(TokenInterceptor(session: session, retryDio: dio));
  });
  tearDown(() => dio.close(force: true));

  test(
    'anonymous request neither injects credentials nor refreshes a 401',
    () async {
      await expectLater(
        dio.get<void>(
          '/login',
          options: Options(extra: {'requiresAuth': false}),
        ),
        throwsA(isA<DioException>()),
      );
      expect(adapter.requests.single.headers, isNot(contains('Authorization')));
      expect(session.refreshCalls, 0);
    },
  );

  test(
    'five concurrent 401 requests share one refresh and each retry once',
    () async {
      final pending = Completer<TokenRefreshResult>();
      session.action = () => pending.future;
      final requests = Future.wait(
        List.generate(5, (_) => dio.get<void>('/me')),
      );
      await pumpEventQueue();
      expect(session.refreshCalls, 1);
      pending.complete(TokenRefreshResult.refreshed);
      await requests;
      expect(session.refreshCalls, 1);
      expect(adapter.requests.length, 10);
    },
  );

  test(
    'temporary refresh failure retains session and finishes queued requests',
    () async {
      final pending = Completer<TokenRefreshResult>();
      session.action = () => pending.future;
      final requests = List.generate(
        5,
        (_) => expectLater(dio.get<void>('/me'), throwsA(isA<DioException>())),
      );
      await pumpEventQueue();
      pending.complete(TokenRefreshResult.unavailable);
      await Future.wait(requests);
      expect(session.refreshCalls, 1);
      expect(adapter.requests.length, 5);
      expect(session.accessToken, 'old');
    },
  );

  test('retried 401 invalidates once and cannot loop', () async {
    adapter = CallbackAdapter((_) => jsonResponse({}, 401));
    dio.httpClientAdapter = adapter;
    await expectLater(dio.get<void>('/me'), throwsA(isA<DioException>()));
    expect(adapter.requests.length, 2);
    expect(session.refreshCalls, 1);
    expect(session.invalidations, 1);
  });

  test('missing refresh token invalidates without another request', () async {
    session.refreshToken = null;
    await expectLater(dio.get<void>('/me'), throwsA(isA<DioException>()));
    expect(session.refreshCalls, 0);
    expect(session.invalidations, 1);
  });

  test(
    'session change during refresh prevents retry using new user credentials',
    () async {
      final pending = Completer<TokenRefreshResult>();
      session.action = () => pending.future;
      final result = expectLater(
        dio.get<void>('/me'),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
      await pumpEventQueue();
      session.revision++;
      session.accessToken = 'user-B';
      pending.complete(TokenRefreshResult.refreshed);
      await result;
      expect(adapter.requests.length, 1);
      expect(session.accessToken, 'user-B');
    },
  );

  test(
    'late successful data from old session is not delivered to new user',
    () async {
      final pending = Completer<ResponseBody>();
      adapter = CallbackAdapter((_) => pending.future);
      dio.httpClientAdapter = adapter;
      final result = expectLater(
        dio.get<void>('/private'),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
      await pumpEventQueue();
      session.revision++;
      pending.complete(jsonResponse({'private': 'old-user'}));
      await result;
    },
  );
}
