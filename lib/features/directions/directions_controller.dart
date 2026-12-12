import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';
import '../../core/utils/geo.dart';
import '../auth/auth_controller.dart';
import '../live/live_trip_controller.dart';
import '../trip/trip_providers.dart';
import 'route_guide.dart';
import 'route_models.dart';
import 'route_service.dart';

enum DirectionsStatus { noDestination, waitingForPosition, loading, ready, rerouting, arrived, failed }

class DirectionsState {
  const DirectionsState({
    this.enabled = true,
    this.status = DirectionsStatus.waitingForPosition,
    this.route,
    this.progress,
    this.error,
  });

  /// The rider can hide directions with the map button.
  final bool enabled;
  final DirectionsStatus status;
  final TripRoute? route;
  final NavProgress? progress;
  final RouteErrorKind? error;

  /// True when the route line and the next instruction can be shown.
  bool get hasGuidance =>
      enabled &&
      route != null &&
      progress != null &&
      (status == DirectionsStatus.ready || status == DirectionsStatus.rerouting);

  DirectionsState copyWith({
    bool? enabled,
    DirectionsStatus? status,
    TripRoute? route,
    NavProgress? progress,
    RouteErrorKind? error,
    bool clearRoute = false,
  }) => DirectionsState(
    enabled: enabled ?? this.enabled,
    status: status ?? this.status,
    route: clearRoute ? null : (route ?? this.route),
    progress: clearRoute ? null : (progress ?? this.progress),
    error: error,
  );
}

/// My position and the trip destination - the two inputs of directions.
typedef NavInputs = ({GeoPoint? me, GeoPoint? destination});

final navInputsProvider = Provider.autoDispose.family<NavInputs, String>((ref, tripId) {
  final myId = ref.watch(authControllerProvider.select((s) => s.user?.id));
  final me = myId == null ? null : ref.watch(liveTripProvider(tripId).select((s) => s.members[myId]?.position));
  final d = ref.watch(tripDetailsProvider(tripId).select((t) => t.value?.destination));
  return (me: me, destination: d != null && d.hasPosition ? GeoPoint(d.lat!, d.lng!) : null);
});

/// Turn-by-turn directions from this rider's live position to the trip destination.
class DirectionsController extends Notifier<DirectionsState> {
  DirectionsController(this.tripId);

  final String tripId;
  final RouteGuide _guide = RouteGuide();
  bool _fetching = false;
  int _generation = 0;

  @override
  DirectionsState build() {
    ref.listen(navInputsProvider(tripId), (_, next) => _onInputs(next));
    ref.onDispose(() => _generation++);
    scheduleMicrotask(() {
      if (ref.mounted) {
        _onInputs(ref.read(navInputsProvider(tripId)));
      }
    });
    return const DirectionsState();
  }

  void setEnabled({required bool enabled}) {
    state = state.copyWith(enabled: enabled);
    if (enabled) {
      _onInputs(ref.read(navInputsProvider(tripId)));
    }
  }

  void retry() {
    _guide.allowRetryNow();
    _onInputs(ref.read(navInputsProvider(tripId)));
  }

  void _onInputs(NavInputs inputs) {
    if (!state.enabled) {
      return;
    }
    final destination = inputs.destination;
    final me = inputs.me;
    if (destination == null) {
      _generation++;
      _fetching = false;
      _guide.reset();
      state = state.copyWith(status: DirectionsStatus.noDestination, clearRoute: true);
      return;
    }
    if (me == null) {
      if (state.route == null && !_fetching) {
        state = state.copyWith(status: DirectionsStatus.waitingForPosition);
      }
      return;
    }
    final update = _guide.update(me, destination, DateTime.now());
    if (update.arrived) {
      state = state.copyWith(status: DirectionsStatus.arrived, progress: update.progress);
      return;
    }
    if (_guide.route == null && state.route != null) {
      state = state.copyWith(clearRoute: true); // destination changed: the old line is wrong now
    }
    if (update.progress != null && !_fetching) {
      state = state.copyWith(route: _guide.route, progress: update.progress, status: DirectionsStatus.ready);
    } else if (update.progress != null) {
      state = state.copyWith(progress: update.progress, status: state.status, error: state.error);
    }
    if (update.fetch && !_fetching) {
      unawaited(_fetch(me, destination, reroute: _guide.route != null));
    }
  }

  Future<void> _fetch(GeoPoint from, GeoPoint to, {required bool reroute}) async {
    _fetching = true;
    final generation = _generation;
    _guide.markAttempt(DateTime.now());
    state = state.copyWith(status: reroute ? DirectionsStatus.rerouting : DirectionsStatus.loading);
    try {
      final route = await ref.read(routeServiceProvider).route(from, to);
      if (!ref.mounted || generation != _generation) {
        return;
      }
      _guide.setRoute(route, to);
      AppLogger.d(
        'directions',
        'route ${(route.distanceMeters / 1000).toStringAsFixed(1)} km, ${route.steps.length} steps',
      );
      _fetching = false;
      // place the rider on the new route with their latest position
      final latest = ref.read(navInputsProvider(tripId)).me ?? from;
      state = state.copyWith(route: route, progress: route.progressFor(latest), status: DirectionsStatus.ready);
    } on Object catch (e) {
      if (!ref.mounted || generation != _generation) {
        return;
      }
      _fetching = false;
      _guide.markFailed();
      final kind = e is RouteException ? e.kind : RouteErrorKind.network;
      AppLogger.w('directions', 'route request failed: ${kind.name}'); // never the coordinates
      state = reroute
          ? state.copyWith(status: DirectionsStatus.ready) // keep the old line; retried on a later update
          : state.copyWith(status: DirectionsStatus.failed, error: kind);
    }
  }
}

final directionsControllerProvider = NotifierProvider.autoDispose.family<DirectionsController, DirectionsState, String>(
  DirectionsController.new,
);
