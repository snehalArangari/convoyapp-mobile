import 'package:dio/dio.dart';

import '../../data/storage/token_store.dart';
import 'api_exception.dart';
import 'token_refresher.dart';

/// Request option flags (put them in `Options(extra: ...)`).
abstract final class RequestFlags {
  /// Do not attach the access token and never try to refresh (auth endpoints).
  static const skipAuth = 'skipAuth';

  /// Internal: this request is already the retry after a refresh.
  static const retried = 'retriedAfterRefresh';
}

/// Adds `Authorization: Bearer <access>` and, on a 401, refreshes the token once and retries the request once.
///
/// * Auth endpoints (`skipAuth`) are excluded: their 401 means "wrong OTP" or "bad refresh token", not "expired".
/// * Proactive: if the stored access token expires within 30 s it is refreshed before sending.
/// * If the refresh itself fails with 401 the session is ended (see [TokenRefresher.onSessionEnded]).
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this._dio, required this._store, required this._refresher});

  final Dio _dio;
  final TokenStore _store;
  final TokenRefresher _refresher;

  static const _proactiveMargin = Duration(seconds: 30);

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (options.extra[RequestFlags.skipAuth] == true) {
      return handler.next(options);
    }
    var tokens = await _store.readTokens();
    if (tokens != null && tokens.accessExpiresWithin(_proactiveMargin)) {
      try {
        tokens = await _refresher.refresh();
      } on ApiException catch (e) {
        if (e.kind == ApiErrorKind.unauthorized) {
          return handler.reject(DioException(requestOptions: options, error: e, type: DioExceptionType.badResponse));
        }
        // offline: send with the old token; the server answers 401 and we try again then
      }
    }
    if (tokens != null) {
      options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final is401 = err.response?.statusCode == 401;
    if (!is401 || options.extra[RequestFlags.skipAuth] == true || options.extra[RequestFlags.retried] == true) {
      return handler.next(err);
    }
    try {
      final tokens = await _refresher.refresh();
      options.extra[RequestFlags.retried] = true;
      options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      final response = await _dio.fetch<Object?>(options);
      return handler.resolve(response);
    } on ApiException catch (e) {
      return handler.next(
        DioException(requestOptions: options, response: err.response, error: e, type: DioExceptionType.badResponse),
      );
    } on DioException catch (e) {
      return handler.next(e);
    }
  }
}
