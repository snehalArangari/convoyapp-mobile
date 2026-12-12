import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

enum LogLevel {
  debug,
  info,
  warn,
  error;

  static LogLevel parse(String value, {required LogLevel fallback}) {
    for (final level in LogLevel.values) {
      if (level.name == value.trim().toLowerCase()) {
        return level;
      }
    }
    return fallback;
  }
}

/// Minimal levelled logger.
///
/// Privacy rules (enforced here, not left to call sites):
/// * JWTs, bearer tokens and `token=` query parameters are always masked.
/// * In release builds coordinates must go through [AppLogger.coord], which rounds them to ~1 km.
class AppLogger {
  AppLogger._();

  static LogLevel _level = kReleaseMode ? LogLevel.warn : LogLevel.debug;

  static void configure(LogLevel level) => _level = level;

  static LogLevel get level => _level;

  static void d(String tag, String message) => _log(LogLevel.debug, tag, message);

  static void i(String tag, String message) => _log(LogLevel.info, tag, message);

  static void w(String tag, String message, [Object? error]) => _log(LogLevel.warn, tag, message, error);

  static void e(String tag, String message, [Object? error, StackTrace? stack]) =>
      _log(LogLevel.error, tag, message, error, stack);

  /// Formats a coordinate pair for logs: full precision in debug, ~1 km (2 decimals) in release.
  static String coord(double lat, double lng, {bool release = kReleaseMode}) => release
      ? '${lat.toStringAsFixed(2)},${lng.toStringAsFixed(2)}'
      : '${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';

  static final _jwt = RegExp(r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+');
  static final _bearer = RegExp(r'Bearer\s+[A-Za-z0-9._~+/=-]+', caseSensitive: false);
  static final _tokenParam = RegExp(r'(token|refreshToken|accessToken)([=":\s]+)"?[A-Za-z0-9._~+/=-]{8,}');

  /// Masks secrets in any string before it is written.
  static String redact(String input) => input
      .replaceAll(_jwt, '<jwt>')
      .replaceAll(_bearer, 'Bearer <redacted>')
      .replaceAllMapped(_tokenParam, (m) => '${m[1]}${m[2]}<redacted>');

  static void _log(LogLevel level, String tag, String message, [Object? error, StackTrace? stack]) {
    if (level.index < _level.index) {
      return;
    }
    final text = redact(message);
    final err = error == null ? null : redact(error.toString());
    developer.log(
      err == null ? text : '$text | $err',
      name: 'convoy.$tag',
      level: switch (level) {
        LogLevel.debug => 500,
        LogLevel.info => 800,
        LogLevel.warn => 900,
        LogLevel.error => 1000,
      },
      stackTrace: stack,
    );
    if (kDebugMode) {
      debugPrint('[${level.name.toUpperCase()}] $tag: $text${err == null ? '' : ' | $err'}');
    }
  }
}
