import 'package:convoyapp/core/logging/app_logger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppLogger.redact', () {
    const jwt = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.c2lnbmF0dXJlLXZhbHVl';

    test('masks JWTs anywhere', () {
      expect(AppLogger.redact('token is $jwt ok'), 'token is <jwt> ok');
    });

    test('masks bearer headers', () {
      expect(AppLogger.redact('Authorization: Bearer abcdef123456'), 'Authorization: Bearer <redacted>');
    });

    test('masks token query parameters and json fields', () {
      expect(AppLogger.redact('wss://h/ws/v1/trips/1/live?token=abcdefgh12345'),
          'wss://h/ws/v1/trips/1/live?token=<redacted>');
      expect(AppLogger.redact('{"refreshToken":"q3W-abcdefghijk"}'), '{"refreshToken":"<redacted>"}');
    });

    test('leaves ordinary text alone', () {
      expect(AppLogger.redact('joined trip K7MX2Q'), 'joined trip K7MX2Q');
    });
  });

  test('coordinates are rounded in release builds', () {
    expect(AppLogger.coord(18.520431, 73.856743, release: true), '18.52,73.86');
    expect(AppLogger.coord(18.520431, 73.856743, release: false), '18.520431,73.856743');
  });

  test('log level parsing', () {
    expect(LogLevel.parse('WARN', fallback: LogLevel.debug), LogLevel.warn);
    expect(LogLevel.parse('nope', fallback: LogLevel.info), LogLevel.info);
  });
}
