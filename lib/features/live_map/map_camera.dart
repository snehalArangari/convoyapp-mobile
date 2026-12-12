import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart' show LatLngBounds;
import 'package:latlong2/latlong.dart';

import '../../core/utils/geo.dart';

/// Pure camera math for "fit all" (unit-tested without a map). Not named MapCamera: flutter_map has that class.
abstract final class MapFraming {
  /// Default view when nobody has a position yet (India).
  static const fallbackCenter = LatLng(20.5937, 78.9629);
  static const fallbackZoom = 4.5;

  /// Smallest box around [points], padded so a single rider or a tight group is not zoomed in to street level.
  /// Returns null when there is nothing to show.
  static LatLngBounds? boundsOf(Iterable<GeoPoint> points, {double minSpanDegrees = 0.01}) {
    final list = points.toList();
    if (list.isEmpty) {
      return null;
    }
    var south = list.first.lat;
    var north = list.first.lat;
    var west = list.first.lng;
    var east = list.first.lng;
    for (final p in list.skip(1)) {
      south = math.min(south, p.lat);
      north = math.max(north, p.lat);
      west = math.min(west, p.lng);
      east = math.max(east, p.lng);
    }
    final latPad = math.max(0, (minSpanDegrees - (north - south)) / 2);
    final lngPad = math.max(0, (minSpanDegrees - (east - west)) / 2);
    return LatLngBounds(LatLng(south - latPad, west - lngPad), LatLng(north + latPad, east + lngPad));
  }

  static LatLng toLatLng(GeoPoint p) => LatLng(p.lat, p.lng);
}
