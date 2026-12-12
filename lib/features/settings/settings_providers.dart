import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/logging/app_logger.dart';

/// User preferences that survive restarts.
class AppSettings {
  const AppSettings({this.keepScreenAwake = true, this.toggleTalk = false});

  /// Keep the screen on while the live map is open.
  final bool keepScreenAwake;

  /// Push-to-talk: tap to start / tap to stop instead of hold.
  final bool toggleTalk;

  AppSettings copyWith({bool? keepScreenAwake, bool? toggleTalk}) => AppSettings(
        keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
        toggleTalk: toggleTalk ?? this.toggleTalk,
      );
}

/// Settings persistence. Uses flutter_secure_storage (already a dependency) instead of adding shared_preferences.
abstract interface class SettingsStore {
  Future<AppSettings> load();

  Future<void> save(AppSettings settings);
}

class SecureSettingsStore implements SettingsStore {
  SecureSettingsStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const _keepAwake = 'settings.keepScreenAwake';
  static const _toggleTalk = 'settings.toggleTalk';

  @override
  Future<AppSettings> load() async => AppSettings(
        keepScreenAwake: (await _storage.read(key: _keepAwake)) != 'false',
        toggleTalk: (await _storage.read(key: _toggleTalk)) == 'true',
      );

  @override
  Future<void> save(AppSettings s) async {
    await _storage.write(key: _keepAwake, value: '${s.keepScreenAwake}');
    await _storage.write(key: _toggleTalk, value: '${s.toggleTalk}');
  }
}

class InMemorySettingsStore implements SettingsStore {
  AppSettings saved = const AppSettings();

  @override
  Future<AppSettings> load() async => saved;

  @override
  Future<void> save(AppSettings settings) async => saved = settings;
}

final settingsStoreProvider = Provider<SettingsStore>((ref) => SecureSettingsStore());

/// Loaded once in main() before the first frame, so screens never flash the wrong value.
final initialSettingsProvider = Provider<AppSettings>((ref) => const AppSettings());

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(initialSettingsProvider);

  void setKeepScreenAwake({required bool enabled}) => _update(state.copyWith(keepScreenAwake: enabled));

  void setToggleTalk({required bool enabled}) => _update(state.copyWith(toggleTalk: enabled));

  void _update(AppSettings next) {
    state = next;
    unawaited(ref.read(settingsStoreProvider).save(next).catchError(
          (Object e) => AppLogger.w('settings', 'could not save settings', e),
        ));
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

/// Convenience selectors used by the live map.
final keepScreenAwakeProvider = Provider<bool>((ref) => ref.watch(settingsProvider).keepScreenAwake);

final toggleTalkModeProvider = Provider<bool>((ref) => ref.watch(settingsProvider).toggleTalk);
