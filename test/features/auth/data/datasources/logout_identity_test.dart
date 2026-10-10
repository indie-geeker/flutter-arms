import 'package:dio/dio.dart';
import 'package:flutter_arms/core/auth/auth_token_refresher.dart';
import 'package:flutter_arms/core/network/token_interceptor.dart';
import 'package:flutter_arms/features/auth/data/datasources/retrofit_auth_remote_datasource.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/http_adapter.dart';

void main() {
  test(
    'logout sends captured identity without using refresh interceptor',
    () async {
      final adapter = CallbackAdapter((_) => jsonResponse({}, 204));
      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
        ..httpClientAdapter = adapter;
      addTearDown(() => dio.close(force: true));
      dio.interceptors.add(
        TokenInterceptor(
          session: const NoopAuthTokenRefresher(),
          retryDio: dio,
        ),
      );
      await RetrofitAuthRemoteDataSource(
        RetrofitAuthApi(dio),
      ).logout(accessToken: 'captured');
      expect(
        adapter.requests.single.headers['Authorization'],
        'Bearer captured',
      );
      expect(adapter.requests.single.extra['requiresAuth'], isFalse);
    },
  );
}
