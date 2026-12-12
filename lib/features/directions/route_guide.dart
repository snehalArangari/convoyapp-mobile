import '../../core/utils/geo.dart';
import 'route_models.dart';

/// The result of one position update.
class GuideUpdate {
  const GuideUpdate({this.progress, this.fetch = false, this.arrived = false, this.offRoute = false});

  final NavProgress? progress;

  /// A (new) route should be requested now.
  final bool fetch;
  final bool arrived;
  final bool offRoute;
}

/// Decides, for each new position, whether to fetch a route, reroute, or announce arrival (pure, unit-tested).
///
/// - no route yet: fetch (again after [retryAfterFailure] if the last try failed)
/// - destination changed: drop the route and fetch at once
/// - more than [offRouteMeters] off the route for [offRouteReadings] updates in a row: reroute, at most every
///   [minRefetchGap] (keeps us well inside the public OSRM server's fair-use limits)
/// - within [arriveMeters] of the destination, or less than [arriveRemainingMeters] of route left: arrived (sticky
///   until the destination changes, so GPS jitter at the end does not start rerouting)
class RouteGuide {
  RouteGuide({
    this.offRouteMeters = 60,
    this.offRouteReadings = 2,
    this.minRefetchGap = const Duration(seconds: 20),
    this.retryAfterFailure = const Duration(seconds: 30),
    this.arriveMeters = 40,
    this.arriveRemainingMeters = 30,
  });

  final double offRouteMeters;
  final int offRouteReadings;
  final Duration minRefetchGap;
  final Duration retryAfterFailure;
  final double arriveMeters;
  final double arriveRemainingMeters;

  TripRoute? _route;
  GeoPoint? _routeDestination;
  GeoPoint? _arrivedAt;
  int _offReadings = 0;
  DateTime? _lastAttempt;
  bool _lastFailed = false;

  TripRoute? get route => _route;

  GuideUpdate update(GeoPoint me, GeoPoint destination, DateTime now) {
    if (_routeDestination != null && _routeDestination != destination) {
      _route = null;
      _routeDestination = null;
      _offReadings = 0;
      _lastAttempt = null;
      _lastFailed = false;
    }
    if (_arrivedAt != null && _arrivedAt != destination) {
      _arrivedAt = null;
    }
    final route = _route;
    final progress = route?.progressFor(me);
    if (_arrivedAt == destination ||
        Geo.distanceMeters(me, destination) <= arriveMeters ||
        (progress != null && progress.remainingMeters <= arriveRemainingMeters)) {
      _arrivedAt = destination;
      return GuideUpdate(progress: progress, arrived: true);
    }
    final due =
        _lastAttempt == null || now.difference(_lastAttempt!) >= (_lastFailed ? retryAfterFailure : minRefetchGap);
    if (progress == null) {
      return GuideUpdate(fetch: due);
    }
    _offReadings = progress.offRouteMeters > offRouteMeters ? _offReadings + 1 : 0;
    final off = _offReadings >= offRouteReadings;
    return GuideUpdate(progress: progress, offRoute: off, fetch: off && due);
  }

  void markAttempt(DateTime now) => _lastAttempt = now;

  void markFailed() => _lastFailed = true;

  void setRoute(TripRoute route, GeoPoint destination) {
    _route = route;
    _routeDestination = destination;
    _offReadings = 0;
    _lastFailed = false;
  }

  /// "Retry" pressed: allow a request right away.
  void allowRetryNow() => _lastAttempt = null;

  void reset() {
    _route = null;
    _routeDestination = null;
    _arrivedAt = null;
    _offReadings = 0;
    _lastAttempt = null;
    _lastFailed = false;
  }
}
