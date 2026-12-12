/// Small, strict-cast-friendly JSON readers. They throw [FormatException] with the field name on bad data, so a
/// backend contract change shows up as a clear error instead of a null crash deep in the UI.
abstract final class Json {
  static Map<String, Object?> object(Object? v, String field) {
    if (v is Map) {
      return v.map((k, value) => MapEntry(k.toString(), value));
    }
    throw FormatException('Expected object for "$field"', v);
  }

  static String string(Map<String, Object?> json, String field) {
    final v = json[field];
    if (v is String) {
      return v;
    }
    throw FormatException('Expected string for "$field"', v);
  }

  static String? stringOrNull(Map<String, Object?> json, String field) {
    final v = json[field];
    return v is String ? v : null;
  }

  static bool boolOr(Map<String, Object?> json, String field, {bool fallback = false}) {
    final v = json[field];
    return v is bool ? v : fallback;
  }

  static int intOf(Map<String, Object?> json, String field) {
    final v = json[field];
    if (v is num) {
      return v.toInt();
    }
    throw FormatException('Expected number for "$field"', v);
  }

  static int? intOrNull(Map<String, Object?> json, String field) {
    final v = json[field];
    return v is num ? v.toInt() : null;
  }

  static double? doubleOrNull(Map<String, Object?> json, String field) {
    final v = json[field];
    return v is num ? v.toDouble() : null;
  }

  /// ISO-8601 timestamps used by the REST API (`2026-12-05T11:50:00Z`).
  static DateTime? isoOrNull(Map<String, Object?> json, String field) {
    final v = json[field];
    return v is String ? DateTime.tryParse(v)?.toUtc() : null;
  }

  static DateTime iso(Map<String, Object?> json, String field) {
    final v = isoOrNull(json, field);
    if (v == null) {
      throw FormatException('Expected ISO timestamp for "$field"', json[field]);
    }
    return v;
  }

  /// Epoch-millisecond timestamps used by the live WebSocket protocol.
  static DateTime? epochMsOrNull(Map<String, Object?> json, String field) {
    final v = json[field];
    return v is num ? DateTime.fromMillisecondsSinceEpoch(v.toInt(), isUtc: true) : null;
  }
}
