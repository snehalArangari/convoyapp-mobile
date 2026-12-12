import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';
import '../../core/network/api_exception.dart';
import '../../data/api/voice_api.dart';
import '../../data/ws/backoff.dart';
import '../../data/ws/live_scheduler.dart';
import '../live/live_providers.dart';
import '../tracking/permissions_service.dart';
import '../tracking/tracking_controller.dart';
import 'voice_room.dart';

enum VoicePhase {
  idle,

  /// Microphone permission missing: the button offers "Allow microphone".
  needsPermission,
  connecting,

  /// Connected, microphone published and muted.
  ready,

  /// Button held (microphone live).
  talking,

  /// The trip owner revoked our publish permission.
  mutedByOwner,

  /// LiveKit / backend voice unreachable: "Voice unavailable, retry" (map tracking is unaffected).
  unavailable,

  /// Voice switched off on the backend (VOICE_DISABLED).
  disabled,

  /// Removed from the trip / trip ended: no voice any more.
  ended,
}

class VoiceState {
  const VoiceState({
    this.phase = VoicePhase.idle,
    this.activeSpeakers = const {},
    this.route,
    this.routes = const [],
    this.exclusiveTalk = false,
    this.floorBusyBy,
    this.errorCode,
  });

  final VoicePhase phase;

  /// User ids LiveKit currently detects as speaking (includes us while we talk).
  final Set<String> activeSpeakers;
  final AudioRoute? route;
  final List<AudioRoute> routes;

  /// Floor control on: the floor is requested before unmuting.
  final bool exclusiveTalk;

  /// Set when our floor request was refused: who holds it (user id).
  final String? floorBusyBy;
  final String? errorCode;

  bool get isConnected =>
      phase == VoicePhase.ready || phase == VoicePhase.talking || phase == VoicePhase.mutedByOwner;

  VoiceState copyWith({
    VoicePhase? phase,
    Set<String>? activeSpeakers,
    AudioRoute? route,
    List<AudioRoute>? routes,
    bool? exclusiveTalk,
    String? floorBusyBy,
    bool clearFloorBusy = false,
    String? errorCode,
  }) =>
      VoiceState(
        phase: phase ?? this.phase,
        activeSpeakers: activeSpeakers ?? this.activeSpeakers,
        route: route ?? this.route,
        routes: routes ?? this.routes,
        exclusiveTalk: exclusiveTalk ?? this.exclusiveTalk,
        floorBusyBy: clearFloorBusy ? null : (floorBusyBy ?? this.floorBusyBy),
        errorCode: errorCode,
      );
}

/// Walkie-talkie for one trip. Failures only ever change [VoiceState]; they never touch location tracking.
class VoiceController extends Notifier<VoiceState> {
  VoiceController(this.tripId);

  final String tripId;

  static const _rotateBeforeExpiry = Duration(minutes: 2);
  static const _floorRenewEvery = Duration(seconds: 20);

  VoiceRoom? _room;
  StreamSubscription<VoiceRoomEvent>? _roomSub;
  LiveTimer? _rotateTimer;
  LiveTimer? _reconnectTimer;
  LiveTimer? _floorRenewTimer;
  final Backoff _backoff = Backoff(base: const Duration(seconds: 2), cap: const Duration(seconds: 60));
  bool _rotatePending = false;
  bool _connecting = false;

  LiveScheduler get _scheduler => ref.read(liveSchedulerProvider);

  VoiceApi get _api => ref.read(voiceApiProvider);

  @override
  VoiceState build() {
    ref.onDispose(() => unawaited(_closeRoom()));
    return const VoiceState();
  }

  // ------------------------------------------------------------------ connecting

  /// Connects if the microphone permission is granted; otherwise moves to [VoicePhase.needsPermission].
  Future<void> connect() async {
    if (_connecting || state.isConnected || state.phase == VoicePhase.ended) {
      return;
    }
    final perms = await ref.read(permissionsServiceProvider).check();
    if (!perms.granted(AppPermission.microphone)) {
      state = state.copyWith(phase: VoicePhase.needsPermission);
      return;
    }
    await _connect();
  }

  /// Called after the rationale dialog: asks for the microphone (and Bluetooth for headsets), then connects.
  Future<void> requestMicrophoneAndConnect() async {
    final permissions = ref.read(permissionsServiceProvider);
    final mic = await permissions.request(AppPermission.microphone);
    if (mic != PermState.granted) {
      state = state.copyWith(phase: VoicePhase.needsPermission, errorCode: mic.name);
      if (mic == PermState.permanentlyDenied) {
        await permissions.openAppSettings();
      }
      return;
    }
    await permissions.request(AppPermission.bluetooth); // optional: headsets
    // the foreground service now may (and must) include the microphone type to keep talking with the screen off
    await ref.read(trackingControllerProvider.notifier).ensureMicrophoneServiceType();
    await _connect();
  }

  Future<void> retry() async {
    _backoff.reset();
    if (state.phase == VoicePhase.needsPermission) {
      await requestMicrophoneAndConnect();
    } else {
      await _connect();
    }
  }

  Future<void> _connect() async {
    if (_connecting) {
      return;
    }
    _connecting = true;
    _reconnectTimer?.cancel();
    state = state.copyWith(phase: VoicePhase.connecting, clearFloorBusy: true);
    try {
      final token = await _api.token(tripId);
      final exclusive = await _api.status(tripId).then((s) => s.exclusiveTalk).catchError((Object _) => false);
      await _closeRoom();
      final room = ref.read(voiceRoomFactoryProvider)();
      _room = room;
      _roomSub = room.events.listen(_onRoomEvent);
      await room.connect(token.livekitUrl, token.token);
      await room.publishMutedMicrophone();
      final routes = await room.availableRoutes();
      final route = routes.contains(AudioRoute.bluetooth)
          ? AudioRoute.bluetooth
          : (routes.contains(AudioRoute.wiredHeadset) ? AudioRoute.wiredHeadset : AudioRoute.speaker);
      await room.setRoute(route);
      _scheduleRotation(token.expiresAt);
      _backoff.reset();
      state = VoiceState(
        phase: VoicePhase.ready,
        routes: routes,
        route: route,
        exclusiveTalk: exclusive,
        activeSpeakers: state.activeSpeakers,
      );
      AppLogger.i('voice', 'connected to ${token.roomName} (exclusiveTalk=$exclusive)');
    } on ApiException catch (e) {
      await _closeRoom();
      state = state.copyWith(phase: _phaseFor(e), errorCode: e.code);
      AppLogger.i('voice', 'voice token refused: ${e.code}');
    } on Object catch (e) {
      await _closeRoom();
      state = state.copyWith(phase: VoicePhase.unavailable, errorCode: 'CONNECT_FAILED');
      AppLogger.w('voice', 'could not join the voice room', e);
    } finally {
      _connecting = false;
    }
  }

  static VoicePhase _phaseFor(ApiException e) => switch (e.code) {
        'VOICE_DISABLED' => VoicePhase.disabled,
        'NOT_TRIP_MEMBER' || 'TRIP_ENDED' || 'TRIP_NOT_FOUND' => VoicePhase.ended,
        _ => VoicePhase.unavailable, // VOICE_UNAVAILABLE, VOICE_RATE_LIMITED, network, 5xx
      };

  /// LiveKit keeps a session alive past token expiry, but any reconnect needs a valid token: rotate at a quiet
  /// moment shortly before it expires.
  void _scheduleRotation(DateTime expiresAt) {
    _rotateTimer?.cancel();
    final wait = expiresAt.subtract(_rotateBeforeExpiry).difference(_scheduler.now());
    _rotateTimer = _scheduler.after(wait.isNegative ? Duration.zero : wait, () {
      if (state.phase == VoicePhase.talking) {
        _rotatePending = true;
      } else {
        unawaited(_connect());
      }
    });
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    state = state.copyWith(phase: VoicePhase.connecting);
    _reconnectTimer = _scheduler.after(_backoff.next(), () => unawaited(_connect()));
  }

  // ------------------------------------------------------------------ room events

  void _onRoomEvent(VoiceRoomEvent e) {
    switch (e) {
      case ActiveSpeakersChanged(:final identities):
        state = state.copyWith(activeSpeakers: identities);
      case PublishPermissionChanged(canPublish: false):
        unawaited(_room?.setMicrophoneOn(false));
        _stopFloorRenewal();
        state = state.copyWith(phase: VoicePhase.mutedByOwner);
      case PublishPermissionChanged(canPublish: true):
        if (state.phase == VoicePhase.mutedByOwner) {
          // the server unpublished our track when it revoked the permission: publish it again (muted)
          unawaited(_room?.publishMutedMicrophone().then((_) {
            state = state.copyWith(phase: VoicePhase.ready);
          }).catchError((Object err) => AppLogger.w('voice', 'republish failed', err)));
        }
      case RoomReconnecting():
        state = state.copyWith(phase: VoicePhase.connecting);
      case RoomReconnected():
        state = state.copyWith(phase: VoicePhase.ready);
      case RoomDisconnected(:final reason):
        _onDisconnected(reason);
    }
  }

  void _onDisconnected(VoiceDisconnect reason) {
    AppLogger.i('voice', 'disconnected: ${reason.name}');
    _stopFloorRenewal();
    switch (reason) {
      case VoiceDisconnect.client:
        break; // our own doing (rotation / leaving)
      case VoiceDisconnect.removed || VoiceDisconnect.roomDeleted:
        unawaited(_closeRoom());
        state = const VoiceState(phase: VoicePhase.ended);
      case VoiceDisconnect.duplicateIdentity:
        unawaited(_closeRoom());
        state = state.copyWith(phase: VoicePhase.unavailable, errorCode: 'DUPLICATE_IDENTITY');
      case VoiceDisconnect.network:
        unawaited(_closeRoom());
        _scheduleReconnect();
    }
  }

  // ------------------------------------------------------------------ push-to-talk

  /// Button held long enough: unmute (after getting the floor in exclusive-talk mode).
  Future<void> startTalking() async {
    if (state.phase != VoicePhase.ready) {
      return;
    }
    if (state.exclusiveTalk) {
      try {
        await _api.requestFloor(tripId);
        state = state.copyWith(clearFloorBusy: true);
        _floorRenewTimer = _scheduler.every(_floorRenewEvery, () {
          unawaited(_api.renewFloor(tripId).catchError((Object err) {
            AppLogger.i('voice', 'floor renew failed: $err');
            return DateTime.now();
          }));
        });
      } on ApiException catch (e) {
        if (e.code == 'FLOOR_TAKEN') {
          state = state.copyWith(floorBusyBy: e.detailsMap['holder'] as String?);
        } else {
          state = state.copyWith(errorCode: e.code);
        }
        return;
      }
    }
    await _room?.setMicrophoneOn(true);
    state = state.copyWith(phase: VoicePhase.talking);
  }

  /// Button released (or the app lost focus, e.g. a phone call): mute and give the floor back.
  Future<void> stopTalking() async {
    if (state.phase != VoicePhase.talking) {
      return;
    }
    await _room?.setMicrophoneOn(false);
    state = state.copyWith(phase: VoicePhase.ready);
    if (state.exclusiveTalk) {
      _stopFloorRenewal();
      unawaited(_api.releaseFloor(tripId).catchError((Object err) => AppLogger.d('voice', 'floor release: $err')));
    }
    if (_rotatePending) {
      _rotatePending = false;
      unawaited(_connect());
    }
  }

  Future<void> setRoute(AudioRoute route) async {
    await _room?.setRoute(route);
    state = state.copyWith(route: route);
  }

  /// Refreshes the list (e.g. a headset was connected).
  Future<void> refreshRoutes() async {
    final room = _room;
    if (room != null) {
      state = state.copyWith(routes: await room.availableRoutes());
    }
  }

  void _stopFloorRenewal() {
    _floorRenewTimer?.cancel();
    _floorRenewTimer = null;
  }

  Future<void> _closeRoom() async {
    _rotateTimer?.cancel();
    _stopFloorRenewal();
    await _roomSub?.cancel();
    _roomSub = null;
    final room = _room;
    _room = null;
    if (room != null) {
      try {
        await room.disconnect();
      } on Object catch (e) {
        AppLogger.d('voice', 'disconnect failed: $e');
      }
    }
  }
}

final voiceControllerProvider =
    NotifierProvider.autoDispose.family<VoiceController, VoiceState, String>(VoiceController.new);
