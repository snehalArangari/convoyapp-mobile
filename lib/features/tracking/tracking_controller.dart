import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';
import '../../data/api/location_api.dart';
import '../../domain/entities/live.dart';
import '../auth/auth_controller.dart';
import '../live/live_providers.dart';
import '../live/live_state.dart';
import '../live/live_trip_controller.dart';
import 'device_sources.dart';
import 'foreground_service.dart';
import 'location_sender.dart';
import 'permissions_service.dart';
import 'update_policy.dart';

enum TrackingPhase {
  idle,

  /// Location permission missing: show the setup screen.
  needsPermission,

  /// Location services (GPS) are switched off.
  gpsOff,
  starting,
  running,

  /// The user pressed "Stop" in the notification; they can resume from the map.
  paused,
}

class TrackingState {
  const TrackingState({
    this.phase = TrackingPhase.idle,
    this.tripId,
    this.lastFix,
    this.lastSentAt,
    this.lastChannel,
    this.sent = 0,
    this.skippedInaccurate = 0,
    this.backgroundServiceRunning = false,
  });

  final TrackingPhase phase;
  final String? tripId;
  final LocationFix? lastFix;
  final DateTime? lastSentAt;
  final SendChannel? lastChannel;
  final int sent;
  final int skippedInaccurate;

  /// False if the foreground service could not start (tracking then only works while the app is visible).
  final bool backgroundServiceRunning;

  TrackingState copyWith({
    TrackingPhase? phase,
    String? tripId,
    LocationFix? lastFix,
    DateTime? lastSentAt,
    SendChannel? lastChannel,
    int? sent,
    int? skippedInaccurate,
    bool? backgroundServiceRunning,
  }) =>
      TrackingState(
        phase: phase ?? this.phase,
        tripId: tripId ?? this.tripId,
        lastFix: lastFix ?? this.lastFix,
        lastSentAt: lastSentAt ?? this.lastSentAt,
        lastChannel: lastChannel ?? this.lastChannel,
        sent: sent ?? this.sent,
        skippedInaccurate: skippedInaccurate ?? this.skippedInaccurate,
        backgroundServiceRunning: backgroundServiceRunning ?? this.backgroundServiceRunning,
      );
}

/// Localized notification texts (the controller has no BuildContext).
class TrackingTexts {
  const TrackingTexts({required this.title, required this.text, required this.stopLabel});

  final String title;
  final String text;
  final String stopLabel;
}

/// Shares this device's location for one ACTIVE trip:
/// GPS stream -> [UpdatePolicy] (2 s / 5 s / 15 s, skip > 100 m accuracy) -> [LocationSender]
/// (socket, REST fallback, latest-only offline buffer), inside an Android foreground service.
///
/// Stops on: trip ended / removed / left (live socket terminal), logout, notification "Stop", or [stop].
class TrackingController extends Notifier<TrackingState> {
  final UpdatePolicy policy = const UpdatePolicy();

  StreamSubscription<RawFix>? _fixSub;
  StreamSubscription<String>? _buttonSub;
  StreamSubscription<bool>? _onlineSub;
  ProviderSubscription<LiveTripState>? _liveSub;
  Timer? _heartbeat;
  Timer? _batteryTimer;
  LocationSender? _sender;
  RawFix? _lastRaw;
  int? _battery;
  bool _sending = false;
  TrackingTexts? _texts;
  bool _serviceHasMicrophone = false;

  @override
  TrackingState build() {
    ref.listen(authControllerProvider.select((s) => s.status), (_, status) {
      if (status == AuthStatus.unauthenticated) {
        unawaited(stop());
      }
    });
    ref.onDispose(_teardown);
    return const TrackingState();
  }

  /// Starts sharing for [tripId]. Returns the resulting phase (needsPermission / gpsOff tell the UI what to fix).
  Future<TrackingPhase> start({required String tripId, required TrackingTexts texts}) async {
    if (state.tripId == tripId && (state.phase == TrackingPhase.running || state.phase == TrackingPhase.starting)) {
      return state.phase;
    }
    if (state.phase == TrackingPhase.running) {
      await stop();
    }
    final perms = await ref.read(permissionsServiceProvider).check();
    if (!perms.granted(AppPermission.location)) {
      state = TrackingState(phase: TrackingPhase.needsPermission, tripId: tripId);
      return state.phase;
    }
    if (!perms.gpsEnabled) {
      state = TrackingState(phase: TrackingPhase.gpsOff, tripId: tripId);
      return state.phase;
    }
    state = TrackingState(phase: TrackingPhase.starting, tripId: tripId);

    // 1) foreground service (keeps us alive with the screen locked)
    final service = ref.read(foregroundServiceProvider);
    var serviceRunning = true;
    _texts = texts;
    try {
      await service.start(
        title: texts.title,
        text: texts.text,
        stopLabel: texts.stopLabel,
        withMicrophone: perms.granted(AppPermission.microphone),
      );
      _serviceHasMicrophone = perms.granted(AppPermission.microphone);
    } on Object catch (e) {
      serviceRunning = false;
      AppLogger.w('tracking', 'no foreground service; sharing only while the app is open', e);
    }
    _buttonSub = service.buttonPresses.listen((id) {
      if (id == FlutterForegroundServiceApi.stopButtonId) {
        unawaited(pause());
      }
    });

    // 2) live link: keep the trip's socket alive, stop when the trip is over for us, flush when reconnected
    _liveSub = ref.listen<LiveTripState>(liveTripProvider(tripId), (prev, next) {
      if (next.terminal != null) {
        unawaited(stop());
      } else if (next.link.isConnected && !(prev?.link.isConnected ?? false)) {
        unawaited(_flush());
      }
    });
    _sender = LocationSender(
      sendOverSocket: (fix) => ref.read(liveTripProvider(tripId).notifier).sendLocation(fix),
      postOverRest: (fix) => ref.read(locationApiProvider).post(tripId, fix),
    );
    _onlineSub = ref.read(onlineStreamProvider).listen((online) {
      _sender?.online = online;
      if (online) {
        unawaited(_flush());
      }
    });

    // 3) battery + GPS + heartbeat
    _battery = await ref.read(batterySourceProvider).level();
    _batteryTimer = Timer.periodic(const Duration(minutes: 1), (_) async {
      _battery = await ref.read(batterySourceProvider).level();
    });
    _fixSub = ref.read(locationSourceProvider).fixes().listen(
          (raw) => unawaited(_onFix(raw)),
          onError: (Object e) => AppLogger.w('tracking', 'location stream error', e),
        );
    _heartbeat = Timer.periodic(const Duration(seconds: 5), (_) => unawaited(_onHeartbeat()));

    state = state.copyWith(phase: TrackingPhase.running, backgroundServiceRunning: serviceRunning);
    AppLogger.i('tracking', 'started for trip $tripId (background service: $serviceRunning)');
    return state.phase;
  }

  Future<void> _onFix(RawFix raw) async {
    if (state.phase != TrackingPhase.running) {
      return;
    }
    final now = DateTime.now().toUtc();
    switch (policy.decide(accuracy: raw.accuracy, speed: raw.speed, lastSentAt: state.lastSentAt, now: now)) {
      case FixDecision.skipInaccurate:
        state = state.copyWith(skippedInaccurate: state.skippedInaccurate + 1);
      case FixDecision.wait:
        _lastRaw = raw;
      case FixDecision.send:
        _lastRaw = raw;
        await _send(_toFix(raw, raw.timestamp));
    }
  }

  /// While stopped the GPS may go quiet: re-send the last position every 15 s so the group sees us as ONLINE.
  Future<void> _onHeartbeat() async {
    final raw = _lastRaw;
    final now = DateTime.now().toUtc();
    if (state.phase != TrackingPhase.running || raw == null || !policy.heartbeatDue(lastSentAt: state.lastSentAt, now: now)) {
      return;
    }
    await _send(_toFix(raw, now));
  }

  LocationFix _toFix(RawFix raw, DateTime timestamp) => LocationFix(
        lat: raw.lat,
        lng: raw.lng,
        speed: raw.speed,
        heading: raw.heading,
        accuracy: raw.accuracy,
        batteryPercent: _battery,
        timestamp: timestamp,
      );

  Future<void> _send(LocationFix fix) async {
    final sender = _sender;
    if (sender == null || _sending) {
      return;
    }
    _sending = true;
    try {
      final channel = await sender.send(fix);
      state = state.copyWith(
        lastFix: fix,
        lastSentAt: DateTime.now().toUtc(),
        lastChannel: channel,
        sent: channel == SendChannel.socket || channel == SendChannel.rest ? state.sent + 1 : state.sent,
      );
    } finally {
      _sending = false;
    }
  }

  Future<void> _flush() async {
    final channel = await _sender?.flush();
    if (channel != null) {
      state = state.copyWith(lastChannel: channel);
    }
  }

  /// Voice was enabled after sharing started: restart the service with the microphone type, otherwise Android
  /// cuts the microphone when the screen turns off. No-op when not running or already done.
  Future<void> ensureMicrophoneServiceType() async {
    final texts = _texts;
    if (state.phase != TrackingPhase.running || _serviceHasMicrophone || texts == null) {
      return;
    }
    if (!(await ref.read(permissionsServiceProvider).check()).granted(AppPermission.microphone)) {
      return;
    }
    final service = ref.read(foregroundServiceProvider);
    try {
      await service.stop();
      await service.start(title: texts.title, text: texts.text, stopLabel: texts.stopLabel, withMicrophone: true);
      _serviceHasMicrophone = true;
    } on Object catch (e) {
      AppLogger.w('tracking', 'could not add the microphone service type', e);
    }
  }

  /// User pressed "Stop" in the notification: stop sharing but stay in the trip.
  Future<void> pause() async {
    final trip = state.tripId;
    await _teardownAsync();
    state = TrackingState(phase: TrackingPhase.paused, tripId: trip);
    AppLogger.i('tracking', 'paused by the user');
  }

  /// Leave / end / logout / trip over.
  Future<void> stop() async {
    if (state.phase == TrackingPhase.idle) {
      return;
    }
    await _teardownAsync();
    state = const TrackingState();
    AppLogger.i('tracking', 'stopped');
  }

  Future<void> _teardownAsync() async {
    _teardown();
    try {
      await ref.read(foregroundServiceProvider).stop();
    } on Object catch (e) {
      AppLogger.w('tracking', 'could not stop foreground service', e);
    }
  }

  void _teardown() {
    unawaited(_fixSub?.cancel());
    unawaited(_buttonSub?.cancel());
    unawaited(_onlineSub?.cancel());
    _liveSub?.close();
    _heartbeat?.cancel();
    _batteryTimer?.cancel();
    _fixSub = null;
    _buttonSub = null;
    _onlineSub = null;
    _liveSub = null;
    _heartbeat = null;
    _batteryTimer = null;
    _sender = null;
    _lastRaw = null;
    _serviceHasMicrophone = false;
  }
}

final trackingControllerProvider = NotifierProvider<TrackingController, TrackingState>(TrackingController.new);
