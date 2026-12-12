import 'package:dio/dio.dart';

import '../logging/app_logger.dart';

/// Logs method, path, status and duration only (no headers or bodies, so no tokens, phones or coordinates).
class LoggingInterceptor extends Interceptor {
  static const _startKey = 'log.startedAt';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startKey] = DateTime.now().millisecondsSinceEpoch;
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    AppLogger.d('http', '${_line(response.requestOptions)} -> ${response.statusCode} ${_ms(response.requestOptions)}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    AppLogger.i(
      'http',
      '${_line(err.requestOptions)} -> ${err.response?.statusCode ?? err.type.name} ${_ms(err.requestOptions)}',
    );
    handler.next(err);
  }

  static String _line(RequestOptions o) => '${o.method} ${o.path}';

  static String _ms(RequestOptions o) {
    final start = o.extra[_startKey];
    return start is int ? '(${DateTime.now().millisecondsSinceEpoch - start} ms)' : '';
  }
}
