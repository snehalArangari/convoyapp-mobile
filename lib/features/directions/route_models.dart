import 'dart:math' as math;

import '../../core/utils/geo.dart';

/// What the rider does at the start of a step (OSRM maneuver types, grouped by how we show them).
enum ManeuverKind { depart, turn, continueOn, fork, merge, rampOn, rampOff, roundabout, uturn, arrive }

enum TurnDirection { straight, slightLeft, left, sharpLeft, slightRight, right, sharpRight }

/// One instruction of a route: the maneuver at [location], then [distanceMeters] along [road].
class RouteStep {
  const RouteStep({
    required this.kind,
    required this.location,
    required this.distanceMeters,
    this.direction,
    this.road,
    this.exit,
  });

  final ManeuverKind kind;
  final TurnDirection? direction;
  final GeoPoint location;

  /// Length of this step (from its maneuver to the next maneuver).
  final double distanceMeters;

  /// Road name, or its number (e.g. "NH 48") when it has no name.
  final String? road;

  /// Roundabout exit number.
  final int? exit;
}

/// Why a route could not be fetched.
enum RouteErrorKind { noRoute, network, invalidResponse }

class RouteException implements Exception {
  const RouteException(this.kind);

  final RouteErrorKind kind;

  @override
  String toString() => 'RouteException(${kind.name})';
}

/// A driving route with turn-by-turn steps, and the maths to follow it.
class TripRoute {
  TripRoute({
    required List<GeoPoint> points,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.steps,
  }) : path = GeoPath(points.length == 1 ? [points.first, points.first] : points),
       assert(points.isNotEmpty) {
    _stepStarts = _locateSteps();
  }

  final GeoPath path;
  final double distanceMeters;
  final double durationSeconds;
  final List<RouteStep> steps;
  late final List<double> _stepStarts;

  List<GeoPoint> get points => path.points;

  /// Distance along the route at which each step's maneuver happens.
  List<double> get stepStartMeters => _stepStarts;

  /// Parses an OSRM `/route/v1` response (geometries=geojson, steps=true).
  factory TripRoute.fromOsrm(Map<String, dynamic> json) {
    final code = json['code'];
    if (code == 'NoRoute' || code == 'NoSegment') {
      throw const RouteException(RouteErrorKind.noRoute);
    }
    final routes = json['routes'];
    if (code != 'Ok' || routes is! List || routes.isEmpty) {
      throw const RouteException(RouteErrorKind.invalidResponse);
    }
    try {
      final r = routes.first as Map<String, dynamic>;
      final coords = (r['geometry'] as Map<String, dynamic>)['coordinates'] as List;
      final points = [for (final c in coords) _point(c as List)];
      final steps = <RouteStep>[
        for (final leg in (r['legs'] as List? ?? const []))
          for (final s in ((leg as Map<String, dynamic>)['steps'] as List? ?? const []))
            _step(s as Map<String, dynamic>),
      ];
      if (points.isEmpty) {
        throw const RouteException(RouteErrorKind.invalidResponse);
      }
      return TripRoute(
        points: points,
        distanceMeters: (r['distance'] as num).toDouble(),
        durationSeconds: (r['duration'] as num).toDouble(),
        steps: steps,
      );
    } on RouteException {
      rethrow;
    } on Object {
      throw const RouteException(RouteErrorKind.invalidResponse);
    }
  }

  static GeoPoint _point(List<Object?> c) => GeoPoint((c[1] as num).toDouble(), (c[0] as num).toDouble());

  static RouteStep _step(Map<String, dynamic> s) {
    final m = s['maneuver'] as Map<String, dynamic>;
    final modifier = m['modifier'] as String?;
    var kind = switch (m['type'] as String?) {
      'depart' => ManeuverKind.depart,
      'arrive' => ManeuverKind.arrive,
      'turn' || 'end of road' => ManeuverKind.turn,
      'fork' => ManeuverKind.fork,
      'merge' => ManeuverKind.merge,
      'on ramp' => ManeuverKind.rampOn,
      'off ramp' => ManeuverKind.rampOff,
      'roundabout' || 'rotary' || 'roundabout turn' => ManeuverKind.roundabout,
      _ => ManeuverKind.continueOn, // continue, new name, notification, use lane, exit roundabout
    };
    if (modifier == 'uturn' && (kind == ManeuverKind.turn || kind == ManeuverKind.continueOn)) {
      kind = ManeuverKind.uturn;
    }
    final name = (s['name'] as String?)?.trim() ?? '';
    final ref = (s['ref'] as String?)?.trim() ?? '';
    return RouteStep(
      kind: kind,
      direction: switch (modifier) {
        'straight' => TurnDirection.straight,
        'slight left' => TurnDirection.slightLeft,
        'left' => TurnDirection.left,
        'sharp left' => TurnDirection.sharpLeft,
        'slight right' => TurnDirection.slightRight,
        'right' => TurnDirection.right,
        'sharp right' => TurnDirection.sharpRight,
        _ => null,
      },
      location: _point(m['location'] as List),
      distanceMeters: (s['distance'] as num?)?.toDouble() ?? 0,
      road: name.isNotEmpty ? name : (ref.isNotEmpty ? ref : null),
      exit: (m['exit'] as num?)?.toInt(),
    );
  }

  /// Maneuver locations are route vertices; walk forward to find each one (falls back to the nearest vertex).
  List<double> _locateSteps() {
    final cum = path.cumulativeMeters;
    final starts = <double>[];
    var from = 0;
    for (final step in steps) {
      var best = from;
      var bestD = double.infinity;
      for (var j = from; j < points.length; j++) {
        final d = Geo.distanceMeters(points[j], step.location);
        if (d < bestD) {
          bestD = d;
          best = j;
        }
        if (d < 1) {
          break;
        }
      }
      starts.add(cum[best]);
      from = best;
    }
    return starts;
  }

  /// Where [me] is relative to the route: snapped point, distance off it, what's left and the next instruction.
  NavProgress progressFor(GeoPoint me) {
    final pts = points;
    final cum = path.cumulativeMeters;
    // local flat projection around me (metres) - accurate enough for snapping
    const degToM = Geo.earthRadiusMeters * math.pi / 180;
    final kx = math.cos(me.lat * math.pi / 180) * degToM;
    double x(GeoPoint p) => (p.lng - me.lng) * kx;
    double y(GeoPoint p) => (p.lat - me.lat) * degToM;

    var bestI = 0;
    var bestT = 0.0;
    var bestD2 = double.infinity;
    for (var i = 0; i < pts.length - 1; i++) {
      final ax = x(pts[i]), ay = y(pts[i]);
      final dx = x(pts[i + 1]) - ax, dy = y(pts[i + 1]) - ay;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0);
      final cx = ax + t * dx, cy = ay + t * dy;
      final d2 = cx * cx + cy * cy;
      if (d2 < bestD2) {
        bestD2 = d2;
        bestI = i;
        bestT = t;
      }
    }
    final along = cum[bestI] + bestT * (cum[bestI + 1] - cum[bestI]);
    final remaining = math.max(0.0, path.lengthMeters - along);
    final total = path.lengthMeters;

    var next = steps.isEmpty ? -1 : steps.length - 1;
    for (var i = 1; i < steps.length; i++) {
      if (_stepStarts[i] > along + 3) {
        next = i;
        break;
      }
    }
    return NavProgress(
      segmentIndex: bestI,
      snapped: Geo.lerp(pts[bestI], pts[bestI + 1], bestT),
      alongMeters: along,
      offRouteMeters: math.sqrt(bestD2),
      remainingMeters: remaining,
      remainingTime: Duration(seconds: total <= 0 ? 0 : (durationSeconds * remaining / total).round()),
      nextStepIndex: next,
      toNextStepMeters: next < 0 ? remaining : math.max(0.0, _stepStarts[next] - along),
    );
  }
}

/// The rider's progress along a [TripRoute].
class NavProgress {
  const NavProgress({
    required this.segmentIndex,
    required this.snapped,
    required this.alongMeters,
    required this.offRouteMeters,
    required this.remainingMeters,
    required this.remainingTime,
    required this.nextStepIndex,
    required this.toNextStepMeters,
  });

  /// The route segment (points[i] -> points[i+1]) the rider is on.
  final int segmentIndex;

  /// The rider's position moved onto the route.
  final GeoPoint snapped;
  final double alongMeters;
  final double offRouteMeters;
  final double remainingMeters;
  final Duration remainingTime;

  /// Index into [TripRoute.steps] of the next maneuver (-1 when the route has no steps).
  final int nextStepIndex;
  final double toNextStepMeters;
}
