import 'package:convoyapp/core/config/app_config.dart';
import 'package:convoyapp/core/logging/app_logger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig', () {
    test('defaults target the Android emulator host', () {
      final c = AppConfig.from(api: '', releaseMode: false);
      expect(c.apiBaseUrl.toString(), 'http://10.0.2.2:8080');
      expect(c.wsBaseUrl.toString(), 'ws://10.0.2.2:8080');
      expect(c.mockMode, isFalse);
      expect(c.logLevel, LogLevel.debug);
      expect(c.isCleartext, isTrue);
    });

    test('derives wss from https and trims trailing slashes', () {
      final c = AppConfig.from(api: 'https://api.example.com/');
      expect(c.apiBaseUrl.toString(), 'https://api.example.com');
      expect(c.wsBaseUrl.toString(), 'wss://api.example.com');
      expect(c.isCleartext, isFalse);
    });

    test('explicit WS url wins', () {
      final c = AppConfig.from(api: 'https://api.example.com', ws: 'wss://live.example.com/');
      expect(c.wsBaseUrl.toString(), 'wss://live.example.com');
    });

    test('release builds default to warn logging', () {
      expect(AppConfig.from(api: 'https://a.b', releaseMode: true).logLevel, LogLevel.warn);
      expect(AppConfig.from(api: 'https://a.b', logLevel: 'info', releaseMode: true).logLevel, LogLevel.info);
    });

    test('rejects invalid schemes', () {
      expect(() => AppConfig.from(api: 'ftp://x'), throwsArgumentError);
      expect(() => AppConfig.from(api: 'https://x', ws: 'https://x'), throwsArgumentError);
    });
  });
}
