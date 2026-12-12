import 'api_exception.dart';

/// Unwraps the backend envelope `{ success, data, error: { code, message, details } }`.
abstract final class ApiEnvelope {
  /// Returns `data` (may be null for endpoints like logout) or throws [ApiException] if `success` is false.
  static Object? unwrap(Object? body, {int? statusCode}) {
    if (body is! Map) {
      throw ApiException(
        kind: ApiErrorKind.unknown,
        code: 'MALFORMED_RESPONSE',
        message: 'Response is not a JSON object',
        statusCode: statusCode,
      );
    }
    if (body['success'] == true) {
      return body['data'];
    }
    throw ApiException.fromResponse(statusCode, body);
  }

  /// [unwrap] and require a JSON object.
  static Map<String, Object?> unwrapObject(Object? body, {int? statusCode}) {
    final data = unwrap(body, statusCode: statusCode);
    if (data is Map) {
      return data.map((k, v) => MapEntry(k.toString(), v));
    }
    throw ApiException(
      kind: ApiErrorKind.unknown,
      code: 'MALFORMED_RESPONSE',
      message: 'Expected an object in data',
      statusCode: statusCode,
    );
  }

  /// [unwrap] and require a JSON array of objects.
  static List<Map<String, Object?>> unwrapList(Object? body, {int? statusCode}) {
    final data = unwrap(body, statusCode: statusCode);
    if (data is List) {
      return [
        for (final item in data)
          if (item is Map) item.map((k, v) => MapEntry(k.toString(), v)),
      ];
    }
    throw ApiException(
      kind: ApiErrorKind.unknown,
      code: 'MALFORMED_RESPONSE',
      message: 'Expected a list in data',
      statusCode: statusCode,
    );
  }
}
