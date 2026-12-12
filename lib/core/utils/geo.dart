import 'dart:math' as math;

/// A WGS-84 position in degrees.
class GeoPoint {
  const GeoPoint(this.lat, this.lng);

  final double lat;
  final double lng;

  @override
  bool operator ==(Object other) => other is GeoPoint && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);

  @override
  String toString() => 'GeoPoint($lat, $lng)';
}

/// Spherical-earth helpers (same Haversine model as the backend's HaversineUtil).
abstract final class Geo {
  static const earthRadiusMeters = 6371008.8;

  static double _rad(double deg) => deg * math.pi / 180;

  static double _deg(double rad) => rad * 180 / math.pi;

  /// Great-circle distance in metres.
  static double distanceMeters(GeoPoint a, GeoPoint b) {
    final dLat = _rad(b.lat - a.lat);
    final dLng = _rad(b.lng - a.lng);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(a.lat)) * math.cos(_rad(b.lat)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * earthRadiusMeters * math.asin(math.min(1, math.sqrt(h)));
  }

  /// Initial bearing from [a] to [b], degrees clockwise from north (0..360).
  static double bearing(GeoPoint a, GeoPoint b) {
    final y = math.sin(_rad(b.lng - a.lng)) * math.cos(_rad(b.lat));
    final x =
        math.cos(_rad(a.lat)) * math.sin(_rad(b.lat)) -
        math.sin(_rad(a.lat)) * math.cos(_rad(b.lat)) * math.cos(_rad(b.lng - a.lng));
    return (_deg(math.atan2(y, x)) + 360) % 360;
  }

  /// Point at [fraction] (0..1) of the straight segment a -> b (fine for short segments).
  static GeoPoint lerp(GeoPoint a, GeoPoint b, double fraction) =>
      GeoPoint(a.lat + (b.lat - a.lat) * fraction, a.lng + (b.lng - a.lng) * fraction);
}

/// A polyline with cumulative distances, for "position at distance d along the route".
class GeoPath {
  GeoPath(this.points) : assert(points.length >= 2) {
    var total = 0.0;
    _cumulative.add(0);
    for (var i = 1; i < points.length; i++) {
      total += Geo.distanceMeters(points[i - 1], points[i]);
      _cumulative.add(total);
    }
  }

  final List<GeoPoint> points;
  final List<double> _cumulative = [];

  double get lengthMeters => _cumulative.last;

  /// Distance from the start to each point (same length as [points]).
  List<double> get cumulativeMeters => _cumulative;

  /// Position and heading at [distance] metres from the start (clamped to the path).
  ({GeoPoint point, double heading}) at(double distance) {
    final d = distance.clamp(0, lengthMeters).toDouble();
    var i = 1;
    while (i < _cumulative.length - 1 && _cumulative[i] < d) {
      i++;
    }
    final segStart = _cumulative[i - 1];
    final segLen = _cumulative[i] - segStart;
    final f = segLen == 0 ? 0.0 : (d - segStart) / segLen;
    return (point: Geo.lerp(points[i - 1], points[i], f), heading: Geo.bearing(points[i - 1], points[i]));
  }
}
