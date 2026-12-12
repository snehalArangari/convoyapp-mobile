import 'package:dio/dio.dart';

/// Coarse error categories the UI reacts to (message choice, retry button, auto-logout).
enum ApiErrorKind {
  /// No connection / DNS / socket error before a response arrived.
  network,

  /// Connect/send/receive timeout.
  timeout,

  /// 400 validation or malformed request.
  badRequest,

  /// 401: missing/expired session, or a wrong OTP on the auth endpoints.
  unauthorized,

  /// 403.
  forbidden,

  /// 404.
  notFound,

  /// 409: business-rule conflict (trip ended, trip full, already in a trip, ...).
  conflict,

  /// 429: rate limited / temporarily blocked.
  rateLimited,

  /// 5xx (includes 503 VOICE_UNAVAILABLE).
  server,

  /// Request cancelled by the app.
  cancelled,

  /// Anything else (unparseable response, programming error).
  unknown,
}

/// An error from the backend or the network, normalised from the `{ success, data, error }` envelope.
class ApiException implements Exception {
  const ApiException({required this.kind, this.code, this.message, this.statusCode, this.details});

  final ApiErrorKind kind;

  /// Backend `error.code`, e.g. `INVALID_OTP`, `TRIP_FULL`, `VOICE_UNAVAILABLE`.
  final String? code;

  /// Backend `error.message` (English, for logs; the UI uses localized texts keyed by [code]).
  final String? message;

  final int? statusCode;

  /// Backend `error.details` (a map for most codes, e.g. `{retryAfterSeconds: 300}`).
  final Object? details;

  Map<String, Object?> get detailsMap =>
      details is Map ? (details! as Map).map((k, v) => MapEntry(k.toString(), v)) : const {};

  /// `details.retryAfterSeconds` for 429 responses.
  int? get retryAfterSeconds => _int(detailsMap['retryAfterSeconds']);

  /// `details.remainingAttempts` for INVALID_OTP.
  int? get remainingAttempts => _int(detailsMap['remainingAttempts']);

  bool get isNetworkProblem => kind == ApiErrorKind.network || kind == ApiErrorKind.timeout;

  static int? _int(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);

  factory ApiException.fromDio(DioException e) {
    final inner = e.error;
    if (inner is ApiException) {
      return inner;
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(kind: ApiErrorKind.timeout, code: 'TIMEOUT');
      case DioExceptionType.connectionError:
        return const ApiException(kind: ApiErrorKind.network, code: 'NETWORK');
      case DioExceptionType.cancel:
        return const ApiException(kind: ApiErrorKind.cancelled, code: 'CANCELLED');
      case DioExceptionType.badCertificate:
        return const ApiException(kind: ApiErrorKind.network, code: 'BAD_CERTIFICATE');
      case DioExceptionType.badResponse:
        return ApiException.fromResponse(e.response?.statusCode, e.response?.data);
      case DioExceptionType.unknown:
        return ApiException(kind: ApiErrorKind.network, code: 'NETWORK', message: e.message);
    }
  }

  /// Builds from an HTTP status and a (possibly enveloped) body.
  factory ApiException.fromResponse(int? status, Object? body) {
    String? code;
    String? message;
    Object? details;
    if (body is Map && body['error'] is Map) {
      final err = body['error'] as Map;
      code = err['code'] as String?;
      message = err['message'] as String?;
      details = err['details'];
    }
    return ApiException(
      kind: kindForStatus(status),
      code: code ?? 'HTTP_${status ?? 0}',
      message: message,
      statusCode: status,
      details: details,
    );
  }

  static ApiErrorKind kindForStatus(int? status) => switch (status) {
    400 => ApiErrorKind.badRequest,
    401 => ApiErrorKind.unauthorized,
    403 => ApiErrorKind.forbidden,
    404 => ApiErrorKind.notFound,
    409 => ApiErrorKind.conflict,
    429 => ApiErrorKind.rateLimited,
    final int s when s >= 500 => ApiErrorKind.server,
    _ => ApiErrorKind.unknown,
  };

  @override
  String toString() => 'ApiException(${kind.name}, code: $code, status: $statusCode, message: $message)';
}
