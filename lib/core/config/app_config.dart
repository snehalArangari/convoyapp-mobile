import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logging/app_logger.dart';

/// Build-time configuration from `--dart-define` / `--dart-define-from-file=config/<env>.json`.
///
/// | Key            | Default                  | Notes                                             |
/// |----------------|--------------------------|---------------------------------------------------|
/// | API_BASE_URL   | `http://10.0.2.2:8080`   | emulator -> host machine; use the LAN IP on a phone |
/// | WS_BASE_URL    | derived from API_BASE_URL | http->ws, https->wss                              |
/// | MOCK_MODE      | `false`                  | fake backend with simulated moving members        |
/// | LOG_LEVEL      | `debug` (debug), `warn` (release) |                                         |
/// | ROUTING_BASE_URL | `https://router.project-osrm.org` | OSRM server for directions (no key)     |
/// | PLACES_BASE_URL  | `https://photon.komoot.io`        | Photon server for place search (no key) |
///
class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    required this.wsBaseUrl,
    required this.mockMode,
    required this.logLevel,
    this.routingBaseUrl = defaultRoutingBaseUrl,
    this.placesBaseUrl = defaultPlacesBaseUrl,
  });

  /// e.g. `https://api.example.com` (no trailing slash, no `/api/v1`).
  final Uri apiBaseUrl;

  /// e.g. `wss://api.example.com`.
  final Uri wsBaseUrl;

  final bool mockMode;
  final LogLevel logLevel;

  /// OSRM routing server, e.g. `https://router.project-osrm.org` (no trailing slash).
  final String routingBaseUrl;

  static const defaultRoutingBaseUrl = 'https://router.project-osrm.org';

  /// Photon place search server, e.g. `https://photon.komoot.io` (no trailing slash).
  final String placesBaseUrl;

  static const defaultPlacesBaseUrl = 'https://photon.komoot.io';

  static const _defaultApi = 'http://10.0.2.2:8080';

  factory AppConfig.fromEnvironment() {
    const api = String.fromEnvironment('API_BASE_URL', defaultValue: _defaultApi);
    const ws = String.fromEnvironment('WS_BASE_URL');
    const mock = bool.fromEnvironment('MOCK_MODE');
    const level = String.fromEnvironment('LOG_LEVEL');
    const routing = String.fromEnvironment('ROUTING_BASE_URL');
    const places = String.fromEnvironment('PLACES_BASE_URL');
    return AppConfig.from(api: api, ws: ws, mockMode: mock, logLevel: level, routing: routing, places: places);
  }

  /// Testable constructor with the same normalisation rules as [AppConfig.fromEnvironment].
  factory AppConfig.from({
    required String api,
    String ws = '',
    bool mockMode = false,
    String logLevel = '',
    String routing = '',
    String places = '',
    bool releaseMode = const bool.fromEnvironment('dart.vm.product'),
  }) {
    final apiUri = Uri.parse(_trimSlash(api.isEmpty ? _defaultApi : api));
    if (!apiUri.hasScheme || !(apiUri.scheme == 'http' || apiUri.scheme == 'https')) {
      throw ArgumentError.value(api, 'API_BASE_URL', 'must be an http(s) URL');
    }
    final wsUri = ws.isEmpty ? deriveWsUri(apiUri) : Uri.parse(_trimSlash(ws));
    if (!(wsUri.scheme == 'ws' || wsUri.scheme == 'wss')) {
      throw ArgumentError.value(ws, 'WS_BASE_URL', 'must be a ws(s) URL');
    }
    return AppConfig(
      apiBaseUrl: apiUri,
      wsBaseUrl: wsUri,
      mockMode: mockMode,
      logLevel: LogLevel.parse(logLevel, fallback: releaseMode ? LogLevel.warn : LogLevel.debug),
      routingBaseUrl: _trimSlash(routing.isEmpty ? defaultRoutingBaseUrl : routing),
      placesBaseUrl: _trimSlash(places.isEmpty ? defaultPlacesBaseUrl : places),
    );
  }

  /// `http://host:8080` -> `ws://host:8080`, `https://api.x` -> `wss://api.x`.
  static Uri deriveWsUri(Uri api) => api.replace(scheme: api.scheme == 'https' ? 'wss' : 'ws');

  /// True if traffic would be unencrypted (allowed only in debug builds by the Android network config).
  bool get isCleartext => apiBaseUrl.scheme == 'http' || wsBaseUrl.scheme == 'ws';

  static String _trimSlash(String s) => s.endsWith('/') ? s.substring(0, s.length - 1) : s;

  @override
  String toString() => 'AppConfig(api: $apiBaseUrl, ws: $wsBaseUrl, mock: $mockMode, log: ${logLevel.name})';
}

/// Overridable in tests via `ProviderScope(overrides: [appConfigProvider.overrideWithValue(...)])`.
final appConfigProvider = Provider<AppConfig>((ref) => AppConfig.fromEnvironment());
