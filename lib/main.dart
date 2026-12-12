import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/logging/app_logger.dart';
import 'core/network/network_providers.dart';
import 'data/mock/mock_backend.dart';
import 'data/mock/mock_voice_room.dart';
import 'data/storage/token_store.dart';
import 'features/live/live_providers.dart';
import 'features/settings/settings_providers.dart';
import 'features/voice/voice_room.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // receives notification button presses from the foreground-service isolate
  FlutterForegroundTask.initCommunicationPort();
  final config = AppConfig.fromEnvironment();
  AppLogger.configure(config.logLevel);
  AppLogger.i('app', 'Starting ConvoyApp with $config');
  final settings = await SecureSettingsStore().load().catchError((Object e) {
    AppLogger.w('app', 'settings unreadable, using defaults', e);
    return const AppSettings();
  });

  runApp(
    ProviderScope(
      // No silent automatic retries: failed loads show an error with a Retry button instead.
      retry: (retryCount, error) => null,
      overrides: [
        appConfigProvider.overrideWithValue(config),
        initialSettingsProvider.overrideWithValue(settings),
        if (config.mockMode) ..._mockOverrides(),
      ],
      child: const ConvoyApp(),
    ),
  );
}

/// MOCK_MODE: fake backend + simulated convoy behind the real HTTP and WebSocket code paths.
/// The session lives in memory, so real tokens in secure storage are never touched.
List<Override> _mockOverrides() {
  final backend = MockBackend();
  AppLogger.i('app', 'MOCK MODE: any phone number, OTP ${MockBackend.otp}');
  return [
    httpAdapterProvider.overrideWithValue(MockHttpAdapter(backend)),
    liveConnectorProvider.overrideWithValue(backend.connect),
    tokenStoreProvider.overrideWithValue(InMemoryTokenStore()),
    voiceRoomFactoryProvider.overrideWithValue(() => MockVoiceRoom(myIdentity: MockBackend.meId)),
  ];
}
