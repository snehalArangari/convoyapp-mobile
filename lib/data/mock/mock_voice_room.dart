import 'dart:async';

import '../../core/logging/app_logger.dart';
import '../../features/voice/voice_room.dart';

/// Mock-mode voice room: no LiveKit server, no audio. Behaves like a connected room so the push-to-talk UI can be
/// exercised (talking shows you as an active speaker).
class MockVoiceRoom implements VoiceRoom {
  MockVoiceRoom({required this.myIdentity});

  final String myIdentity;
  final _events = StreamController<VoiceRoomEvent>.broadcast();
  bool _connected = false;

  @override
  Stream<VoiceRoomEvent> get events => _events.stream;

  @override
  Future<void> connect(String url, String token) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    _connected = true;
    AppLogger.i('mock', 'voice room joined (simulated)');
  }

  @override
  Future<void> publishMutedMicrophone() async {}

  @override
  Future<void> setMicrophoneOn(bool on) async {
    if (_connected) {
      _events.add(ActiveSpeakersChanged(on ? {myIdentity} : const {}));
    }
  }

  @override
  Future<List<AudioRoute>> availableRoutes() async => const [AudioRoute.speaker, AudioRoute.earpiece];

  @override
  Future<void> setRoute(AudioRoute route) async {}

  @override
  Future<void> disconnect() async {
    _connected = false;
    await _events.close();
  }
}
