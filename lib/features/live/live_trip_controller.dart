import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/logging/app_logger.dart';
import '../../core/network/network_providers.dart';
import '../../data/api/location_api.dart';
import '../../data/ws/live_protocol.dart';
import '../../data/ws/live_socket.dart';
import '../../domain/entities/live.dart';
import '../auth/auth_controller.dart';
import 'live_providers.dart';
import 'live_state.dart';

/// Live state of one trip. Owns the trip's [LiveSocket] for as long as something watches it (the live map, the
/// tracking service), and folds incoming events into [LiveTripState] via [LiveReducer].
class LiveTripController extends Notifier<LiveTripState> {
  LiveTripController(this.tripId);

  final String tripId;
  LiveSocket? _socket;

  @override
  LiveTripState build() {
    final config = ref.watch(appConfigProvider);
    final refresher = ref.watch(tokenRefresherProvider);
    final socket = LiveSocket(
      wsBase: config.wsBaseUrl,
      tripId: tripId,
      connector: ref.watch(liveConnectorProvider),
      scheduler: ref.watch(liveSchedulerProvider),
      online: ref.watch(onlineStreamProvider),
      tokens: ({required bool forceRefresh}) async =>
          (forceRefresh ? await refresher.refresh() : await refresher.ensureFresh()).accessToken,
    );
    _socket = socket;

    final eventsSub = socket.events.listen(_onEvent);
    final statusSub = socket.statusChanges.listen((link) {
      state = state.copyWith(link: link, terminal: link.terminal == LiveTerminalReason.stopped ? null : link.terminal);
    });
    ref.onDispose(() {
      unawaited(eventsSub.cancel());
      unawaited(statusSub.cancel());
      unawaited(socket.dispose());
      _socket = null;
    });
    socket.start();
    return LiveTripState(tripId: tripId, link: socket.status);
  }

  void _onEvent(LiveEvent event) {
    state = LiveReducer.apply(state, event, now: DateTime.now().toUtc());
    if (event is MembershipEvent && event.change == MembershipChange.joined) {
      unawaited(_refreshMemberDetails());
    }
  }

  /// MEMBER_JOINED only carries a name; fetch vehicle / colour / position of everyone via REST.
  Future<void> _refreshMemberDetails() async {
    try {
      final fresh = await ref.read(locationApiProvider).locations(tripId);
      final merged = {...state.members};
      for (final m in fresh) {
        final old = merged[m.userId];
        merged[m.userId] = old == null ? m : m.copyWith(speaking: old.speaking);
      }
      state = state.copyWith(members: merged);
    } on Object catch (e) {
      AppLogger.d('live', 'member refresh failed: $e');
    }
  }

  /// Sends this device's fix over the socket (returns false when not connected, so the tracker can fall back to
  /// REST) and shows it on our own marker immediately.
  bool sendLocation(LocationFix fix) {
    final me = ref.read(authControllerProvider).user?.id;
    if (me != null) {
      state = LiveReducer.applyOwnFix(state, me, fix);
    }
    return _socket?.sendLocation(fix) ?? false;
  }

  void dismissAlert(int alertId) => state = LiveReducer.dismissAlert(state, alertId);
}

final liveTripProvider =
    NotifierProvider.autoDispose.family<LiveTripController, LiveTripState, String>(LiveTripController.new);
