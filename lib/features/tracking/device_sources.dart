import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/utils/geo.dart';

/// One raw GPS reading.
class RawFix {
  const RawFix({
    required this.lat,
    required this.lng,
    required this.timestamp,
    this.accuracy,
    this.speed,
    this.heading,
  });

  final double lat;
  final double lng;
  final double? accuracy;
  final double? speed;
  final double? heading;
  final DateTime timestamp;
}

/// GPS stream behind an interface (fakes in tests, simulated in mock mode on an emulator).
abstract interface class LocationSource {
  Stream<RawFix> fixes();
}

class GeolocatorSource implements LocationSource {
  const GeolocatorSource();

  @override
  Stream<RawFix> fixes() =>
      Geolocator.getPositionStream(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0, // the update policy decides what to send
          intervalDuration: const Duration(seconds: 2),
        ),
      ).map(
        (p) => RawFix(
          lat: p.latitude,
          lng: p.longitude,
          accuracy: p.accuracy,
          // Android reports -1 / 0 when unknown
          speed: p.speed >= 0 ? p.speed : null,
          heading: p.heading >= 0 && p.speed > 0.5 ? p.heading : null,
          timestamp: p.timestamp.toUtc(),
        ),
      );
}

abstract interface class BatterySource {
  Future<int?> level();
}

class DeviceBattery implements BatterySource {
  DeviceBattery() : _battery = Battery();

  final Battery _battery;

  @override
  Future<int?> level() async {
    try {
      return await _battery.batteryLevel;
    } on Object {
      return null;
    }
  }
}

final locationSourceProvider = Provider<LocationSource>((ref) => const GeolocatorSource());

final batterySourceProvider = Provider<BatterySource>((ref) => DeviceBattery());

/// One "where am I now" reading (no stream), e.g. to centre a map. Null when there is no fix in time.
// ignore: one_member_abstracts
abstract interface class CurrentLocation {
  Future<GeoPoint?> current();
}

class GeolocatorCurrentLocation implements CurrentLocation {
  const GeolocatorCurrentLocation();

  @override
  Future<GeoPoint?> current() async {
    try {
      final fresh = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)),
      );
      return GeoPoint(fresh.latitude, fresh.longitude);
    } on Object {
      // no fix in 10 s (indoors): the last known position is better than nothing
      try {
        final last = await Geolocator.getLastKnownPosition();
        return last == null ? null : GeoPoint(last.latitude, last.longitude);
      } on Object {
        return null;
      }
    }
  }
}

final currentLocationProvider = Provider<CurrentLocation>((ref) => const GeolocatorCurrentLocation());
