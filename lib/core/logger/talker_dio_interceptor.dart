import 'package:dio/dio.dart';
import 'package:flutter_arms/core/logger/app_log.dart';

/// Logs transport metadata only. URLs, bodies, headers and exception messages
/// may all contain credentials or personal data and never enter this sink.
Interceptor dioLogInterceptor(AppLog logger) => _TransportLog(logger);

class _TransportLog extends Interceptor {
  _TransportLog(this.logger);
  final AppLog logger;
  final _started = Expando<Stopwatch>();

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _started[options] = Stopwatch()..start();
    handler.next(options);
  }

  void _record(RequestOptions options, int? status, {bool failed = false}) {
    final timer = _started[options];
    timer?.stop();
    final method = RegExp(r'^[A-Z]+$').hasMatch(options.method)
        ? options.method
        : 'HTTP';
    final event =
        '$method status=${status ?? 0} elapsedMs=${timer?.elapsedMilliseconds ?? 0}';
    if (failed) {
      logger.warning(event);
    } else {
      logger.debug(event);
    }
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _record(response.requestOptions, response.statusCode);
    handler.next(response);
  }

  @override
  void onError(DioException error, ErrorInterceptorHandler handler) {
    _record(error.requestOptions, error.response?.statusCode, failed: true);
    handler.next(error);
  }
}
