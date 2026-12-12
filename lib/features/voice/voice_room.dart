import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'livekit_voice_room.dart';

enum AudioRoute { speaker, earpiece, bluetooth, wiredHeadset }

/// Why the room connection ended.
enum VoiceDisconnect {
  /// We left (app closed the map, token rotation).
  client,

  /// The backend kicked us (left / removed from the trip): never reconnect.
  removed,

  /// The trip ended and the room was deleted: never reconnect.
  roomDeleted,

  /// Same identity joined from another device.
  duplicateIdentity,

  /// Network / server problem: reconnect with backoff.
  network,
}

sealed class VoiceRoomEvent {
  const VoiceRoomEvent();
}

/// Participant identities (= user ids) currently speaking, from LiveKit's audio-level based detection.
class ActiveSpeakersChanged extends VoiceRoomEvent {
  const ActiveSpeakersChanged(this.identities);

  final Set<String> identities;
}

/// Our own publish permission changed (owner mute / unmute via the backend).
class PublishPermissionChanged extends VoiceRoomEvent {
  const PublishPermissionChanged({required this.canPublish});

  final bool canPublish;
}

class RoomDisconnected extends VoiceRoomEvent {
  const RoomDisconnected(this.reason);

  final VoiceDisconnect reason;
}

class RoomReconnecting extends VoiceRoomEvent {
  const RoomReconnecting();
}

class RoomReconnected extends VoiceRoomEvent {
  const RoomReconnected();
}

/// The WebRTC room, behind an interface so the controller is testable and mock mode needs no LiveKit server.
abstract interface class VoiceRoom {
  Stream<VoiceRoomEvent> get events;

  Future<void> connect(String url, String token);

  /// Publishes the microphone track already MUTED (it is never live on join).
  Future<void> publishMutedMicrophone();

  /// Push-to-talk: unmute while the button is held.
  Future<void> setMicrophoneOn(bool on);

  Future<List<AudioRoute>> availableRoutes();

  Future<void> setRoute(AudioRoute route);

  Future<void> disconnect();
}

typedef VoiceRoomFactory = VoiceRoom Function();

/// Mock mode overrides this with a simulated room.
final voiceRoomFactoryProvider = Provider<VoiceRoomFactory>((ref) => LiveKitVoiceRoom.new);
