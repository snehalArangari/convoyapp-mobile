import 'dart:async';

import 'package:livekit_client/livekit_client.dart' as lk;

import '../../core/logging/app_logger.dart';
import 'voice_room.dart';

/// [VoiceRoom] on livekit_client 2.x: audio only, microphone published muted, push-to-talk by mute / unmute.
class LiveKitVoiceRoom implements VoiceRoom {
  LiveKitVoiceRoom();

  /// Echo cancellation, noise suppression and auto gain control (road and wind noise) + high-pass for rumble.
  static const _capture = lk.AudioCaptureOptions(
    noiseSuppression: true,
    echoCancellation: true,
    autoGainControl: true,
    highPassFilter: true,
  );

  /// Keep the capture running while muted, so pressing the button is instant (no ~200 ms mic start-up per press).
  /// Trade-off: Android shows its "microphone in use" indicator while connected to voice.
  static const _stopOnMute = false;

  final _events = StreamController<VoiceRoomEvent>.broadcast();
  lk.Room? _room;
  lk.EventsListener<lk.RoomEvent>? _listener;
  lk.LocalAudioTrack? _mic;

  @override
  Stream<VoiceRoomEvent> get events => _events.stream;

  @override
  Future<void> connect(String url, String token) async {
    final room = lk.Room(
      roomOptions: const lk.RoomOptions(
        defaultAudioCaptureOptions: _capture,
        adaptiveStream: false,
        dynacast: false,
      ),
    );
    _room = room;
    _listener = room.createListener()
      ..on<lk.ActiveSpeakersChangedEvent>((e) {
        _events.add(ActiveSpeakersChanged({for (final p in e.speakers) p.identity}));
      })
      ..on<lk.ParticipantPermissionsUpdatedEvent>((e) {
        if (e.participant is lk.LocalParticipant) {
          _events.add(PublishPermissionChanged(canPublish: e.permissions.canPublish));
        }
      })
      ..on<lk.RoomReconnectingEvent>((_) => _events.add(const RoomReconnecting()))
      ..on<lk.RoomReconnectedEvent>((_) => _events.add(const RoomReconnected()))
      ..on<lk.RoomDisconnectedEvent>((e) => _events.add(RoomDisconnected(_reason(e.reason))));
    await room.connect(url, token);
  }

  static VoiceDisconnect _reason(lk.DisconnectReason? r) => switch (r) {
        lk.DisconnectReason.clientInitiated => VoiceDisconnect.client,
        lk.DisconnectReason.participantRemoved => VoiceDisconnect.removed,
        lk.DisconnectReason.roomDeleted => VoiceDisconnect.roomDeleted,
        lk.DisconnectReason.duplicateIdentity => VoiceDisconnect.duplicateIdentity,
        _ => VoiceDisconnect.network,
      };

  @override
  Future<void> publishMutedMicrophone() async {
    final participant = _room?.localParticipant;
    if (participant == null) {
      throw StateError('not connected');
    }
    final track = await lk.LocalAudioTrack.create(_capture);
    await track.mute(stopOnMute: _stopOnMute); // muted BEFORE it is published
    await participant.publishAudioTrack(track);
    _mic = track;
  }

  @override
  Future<void> setMicrophoneOn(bool on) async {
    final mic = _mic;
    if (mic == null) {
      return;
    }
    if (on) {
      await mic.unmute(stopOnMute: _stopOnMute);
    } else {
      await mic.mute(stopOnMute: _stopOnMute);
    }
  }

  @override
  Future<List<AudioRoute>> availableRoutes() async {
    final routes = <AudioRoute>{AudioRoute.speaker, AudioRoute.earpiece};
    try {
      for (final d in await lk.Hardware.instance.audioOutputs()) {
        final id = '${d.deviceId} ${d.label}'.toLowerCase();
        if (id.contains('bluetooth')) {
          routes.add(AudioRoute.bluetooth);
        } else if (id.contains('wired') || id.contains('headset')) {
          routes.add(AudioRoute.wiredHeadset);
        }
      }
    } on Object catch (e) {
      AppLogger.d('voice', 'audio outputs unavailable: $e');
    }
    return routes.toList();
  }

  @override
  Future<void> setRoute(AudioRoute route) async {
    final room = _room;
    if (room == null) {
      return;
    }
    switch (route) {
      case AudioRoute.speaker:
        await lk.AudioManager.instance.setSpeakerOutputPreferred(true, force: true);
      case AudioRoute.earpiece:
        await lk.AudioManager.instance.setSpeakerOutputPreferred(false);
      case AudioRoute.bluetooth || AudioRoute.wiredHeadset:
        final wanted = route == AudioRoute.bluetooth ? 'bluetooth' : 'wired';
        final outputs = await lk.Hardware.instance.audioOutputs();
        final device = outputs.where((d) => '${d.deviceId} ${d.label}'.toLowerCase().contains(wanted)).firstOrNull;
        if (device != null) {
          await room.setAudioOutputDevice(device);
        }
    }
  }

  @override
  Future<void> disconnect() async {
    _mic = null;
    final room = _room;
    _room = null;
    await _listener?.dispose();
    _listener = null;
    if (room != null) {
      await room.disconnect();
      await room.dispose();
    }
  }
}
