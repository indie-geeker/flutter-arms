import 'package:dio/dio.dart';
import 'package:flutter_arms/app/app_env.dart';
import 'package:flutter_arms/core/auth/auth_token_refresher.dart';
import 'package:flutter_arms/core/constants/app_constants.dart';
import 'package:flutter_arms/core/logger/app_logger.dart';
import 'package:flutter_arms/core/logger/talker_dio_interceptor.dart';
import 'package:flutter_arms/core/network/api_interceptor.dart';
import 'package:flutter_arms/core/network/mock_api_interceptor.dart';
import 'package:flutter_arms/core/network/token_interceptor.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'dio_client.g.dart';

BaseOptions _baseOptions(String baseUrl) => BaseOptions(
  baseUrl: baseUrl,
  connectTimeout: const Duration(milliseconds: AppConstants.connectTimeoutMs),
  receiveTimeout: const Duration(milliseconds: AppConstants.receiveTimeoutMs),
  sendTimeout: const Duration(milliseconds: AppConstants.sendTimeoutMs),
  contentType: Headers.jsonContentType,
);

/// 无 Token 拦截器的 Dio，专门用于 `/auth/refresh` 等不需要鉴权的端点，
/// 避免 `TokenInterceptor` 在刷新过程中自调用造成递归。
@Riverpod(keepAlive: true)
Dio authRefreshDio(Ref ref) {
  final env = ref.read(appEnvProvider);
  final logger = ref.read(appLoggerProvider);
  final dio = Dio(_baseOptions(env.baseUrl));
  dio.interceptors.add(dioLogInterceptor(logger));
  if (env.useMockApi) dio.interceptors.add(MockApiInterceptor());
  dio.interceptors.add(const ApiInterceptor());
  ref.onDispose(() => dio.close(force: true));
  return dio;
}

/// 主 Dio 客户端：注入 Token，自动刷新，统一错误拦截。
@Riverpod(keepAlive: true)
Dio dio(Ref ref) {
  final env = ref.read(appEnvProvider);
  final logger = ref.read(appLoggerProvider);
  final tokenRefresher = ref.read(authTokenRefresherProvider);

  final dio = Dio(_baseOptions(env.baseUrl));

  // Tag the session before a mock can short-circuit the transport. Keep error
  // mapping after the mock so simulated failures use the same Failure contract.
  dio.interceptors
    ..add(TokenInterceptor(session: tokenRefresher, retryDio: dio))
    ..add(dioLogInterceptor(logger));
  if (env.useMockApi) dio.interceptors.add(MockApiInterceptor());
  dio.interceptors.add(const ApiInterceptor());

  ref.onDispose(() => dio.close(force: true));
  return dio;
}
