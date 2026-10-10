import 'package:dio/dio.dart';
import 'package:flutter_arms/core/auth/auth_token_refresher.dart';

/// Injects credentials and retries at most once within the original session.
class TokenInterceptor extends Interceptor {
  TokenInterceptor({required this._session, required this._retryDio});

  final AuthTokenRefresher _session;
  final Dio _retryDio;
  final _refreshes = <int, Future<TokenRefreshResult>>{};
  static const _revisionKey = 'sessionRevision';
  static const _retryKey = 'authRetried';

  bool _requiresAuth(RequestOptions options) =>
      options.extra['requiresAuth'] != false;
  bool _isCurrent(RequestOptions options) =>
      options.extra[_revisionKey] == _session.revision;

  DioException _superseded(RequestOptions options) => DioException(
    requestOptions: options,
    type: DioExceptionType.cancel,
    message: 'Session changed',
  );

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!_requiresAuth(options)) {
      handler.next(options);
      return;
    }
    if (options.extra[_retryKey] == true && !_isCurrent(options)) {
      handler.reject(_superseded(options));
      return;
    }
    options.extra[_revisionKey] = _session.revision;
    final token = _session.accessToken;
    options.headers.remove('Authorization');
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (_requiresAuth(response.requestOptions) &&
        !_isCurrent(response.requestOptions)) {
      handler.reject(_superseded(response.requestOptions));
      return;
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final error = err;
    final options = error.requestOptions;
    if (!_requiresAuth(options) || error.response?.statusCode != 401) {
      handler.next(error);
      return;
    }
    if (!_isCurrent(options)) {
      handler.next(_superseded(options));
      return;
    }
    final revision = _session.revision;
    if (options.extra[_retryKey] == true || _session.refreshToken == null) {
      try {
        await _session.invalidate(revision);
      } on Object {
        // The session owner exposes persistent cleanup failure; finish this request.
      }
      handler.next(error);
      return;
    }

    // An older request may receive its 401 after another request already refreshed.
    final currentToken = _session.accessToken;
    if (currentToken != null &&
        options.headers['Authorization'] != 'Bearer $currentToken') {
      await _retry(options, handler);
      return;
    }

    final pending = _refreshes.putIfAbsent(
      revision,
      () => _session.refresh(revision),
    );
    TokenRefreshResult result;
    try {
      result = await pending;
    } on Object {
      result = TokenRefreshResult.unavailable;
    } finally {
      if (identical(_refreshes[revision], pending)) {
        final _ = _refreshes.remove(revision);
      }
    }

    if (result == TokenRefreshResult.refreshed && _isCurrent(options)) {
      await _retry(options, handler);
    } else if (result == TokenRefreshResult.superseded ||
        !_isCurrent(options)) {
      handler.next(_superseded(options));
    } else {
      handler.next(error);
    }
  }

  Future<void> _retry(
    RequestOptions options,
    ErrorInterceptorHandler handler,
  ) async {
    options.extra[_retryKey] = true;
    try {
      final response = await _retryDio.fetch<dynamic>(options);
      if (_isCurrent(options)) {
        handler.resolve(response);
      } else {
        handler.next(_superseded(options));
      }
    } on DioException catch (error) {
      handler.next(error);
    } on Object {
      handler.next(
        DioException(requestOptions: options, message: 'Retry failed'),
      );
    }
  }
}
