import 'dart:convert';
import 'dart:math' as math;

import '../../core/utils/geo.dart';

/// A simulated rider.
class SimRider {
  SimRider({
    required this.id,
    required this.name,
    required this.vehicle,
    required this.color,
    required this.gapMeters,
    required this.battery,
  });

  final String id;
  final String name;
  final String vehicle;
  final String color;

  /// Distance behind the leader along the route.
  double gapMeters;
  double battery;
  bool speaking = false;
  bool silent = false;
  String status = 'ONLINE';
  double speed = 0;
  ({GeoPoint point, double heading})? last;
}

/// Deterministic convoy simulation on the Mumbai -> Pune expressway, stepped by [tick]. Produces the exact JSON frames
/// the real backend sends (SNAPSHOT, MEMBER_LOCATION, MEMBER_STATUS, ALERT, SPEAKING_*), so mock mode exercises the
/// real protocol parser and state reducer. A 120 s script repeats:
/// * Kabir falls ~2.5 km behind (LEFT_BEHIND at 40 s) and catches up (BACK_ON_TRACK at 95 s);
/// * Meera goes silent from 50 s (STALE at 80 s) and comes back at 90 s;
/// * Sana's battery drains; LOW_BATTERY once below 15 %;
/// * every 20 s somebody "talks" for 4 s.
class MockConvoy {
  MockConvoy({required this.meId, required this.meName, this.meColor = '#F26B1D', this.meVehicle = 'BIKE'})
      : riders = [
          SimRider(id: 'sim-rahul', name: 'Rahul', vehicle: 'BIKE', color: '#E53935', gapMeters: 0, battery: 82),
          SimRider(id: 'sim-meera', name: 'Meera', vehicle: 'CAR', color: '#43A047', gapMeters: 450, battery: 64),
          SimRider(id: 'sim-kabir', name: 'Kabir', vehicle: 'BIKE', color: '#5E35B1', gapMeters: 800, battery: 71),
          SimRider(id: 'sim-sana', name: 'Sana', vehicle: 'BIKE', color: '#FDD835', gapMeters: 1100, battery: 18),
        ];

  final String meId;
  final String meName;
  final String meColor;
  final String meVehicle;
  final List<SimRider> riders;

  static final route = GeoPath(const [
    GeoPoint(19.0180, 73.0990), // Kalamboli
    GeoPoint(18.9210, 73.1900),
    GeoPoint(18.8250, 73.2770), // Khalapur
    GeoPoint(18.7590, 73.3740), // Khandala
    GeoPoint(18.7480, 73.4070), // Lonavala
    GeoPoint(18.7640, 73.5560), // Kamshet
    GeoPoint(18.7350, 73.6750), // Talegaon
    GeoPoint(18.5990, 73.7600), // Wakad
  ]);

  static const _scriptLength = 120;
  static const _leaderSpeed = 20.0; // m/s (72 km/h)

  double _leaderDistance = 2500;
  final double _meGap = 250;
  int _second = 0;
  bool _lowBatteryAlerted = false;
  ({GeoPoint point, double heading})? _me;

  /// When the real device sends LOCATION_UPDATEs we stop simulating "me".
  bool meIsReal = false;

  int get second => _second;

  ({GeoPoint point, double heading}) _at(double gap) =>
      route.at((_leaderDistance - gap) % (route.lengthMeters - 1000));

  /// SNAPSHOT frame (also used for GET /locations).
  List<Map<String, Object?>> members(DateTime now) => [
        _member(meId, meName, meVehicle, meColor, _me ?? _at(_meGap), _leaderSpeed, 76, now, 'ONLINE'),
        for (final r in riders)
          _member(r.id, r.name, r.vehicle, r.color, r.last ?? _at(r.gapMeters), r.speed, r.battery.round(), now,
              r.status),
      ];

  String snapshotFrame(DateTime now) => jsonEncode({'type': 'SNAPSHOT', 'members': members(now)});

  /// Advances the simulation by one second and returns the frames the server would push.
  List<String> tick(DateTime now) {
    _second++;
    final t = _second % _scriptLength;
    final frames = <String>[];
    _leaderDistance += _leaderSpeed;

    for (final r in riders) {
      // --- script
      if (r.id == 'sim-kabir') {
        if (t >= 10 && t < 40) {
          r.gapMeters += 60; // falling behind
        } else if (t >= 70 && t < 95) {
          r.gapMeters = math.max(800, r.gapMeters - 80);
        }
        if (t == 40) {
          frames.add(_alert('LEFT_BEHIND', r.id, '${(r.gapMeters / 1000).toStringAsFixed(1)} km away from the group',
              r.gapMeters.round()));
        } else if (t == 95) {
          frames.add(_alert('BACK_ON_TRACK', r.id, 'Back with the group', 600));
        }
      }
      if (r.id == 'sim-meera') {
        r.silent = t >= 50 && t < 90;
        if (t == 80) {
          r.status = 'STALE';
          frames.add(jsonEncode({'type': 'MEMBER_STATUS', 'userId': r.id, 'status': 'STALE'}));
        } else if (t == 90) {
          r.status = 'ONLINE';
          frames.add(jsonEncode({'type': 'MEMBER_STATUS', 'userId': r.id, 'status': 'ONLINE'}));
        }
      }
      if (r.id == 'sim-sana' && _second % 5 == 0) {
        r.battery = math.max(5, r.battery - 1);
        if (r.battery < 15 && !_lowBatteryAlerted) {
          _lowBatteryAlerted = true;
          frames.add(_alert('LOW_BATTERY', r.id, 'Battery at ${r.battery.round()}%', null));
        }
      }

      // --- movement
      r.speed = _leaderSpeed + 3 * math.sin((_second + r.gapMeters) / 7) - (r.id == 'sim-kabir' && t >= 10 && t < 40 ? 6 : 0);
      if (!r.silent) {
        r.last = _at(r.gapMeters);
        frames.add(_location(r.id, r.last!, r.speed, r.battery.round(), now));
      }
    }

    // --- someone talks every 20 s
    final speaker = riders[(_second ~/ 20) % riders.length];
    if (t % 20 == 3) {
      speaker.speaking = true;
      frames.add(jsonEncode({'type': 'SPEAKING_STARTED', 'userId': speaker.id, 'name': speaker.name}));
    } else if (t % 20 == 7) {
      speaker.speaking = false;
      frames.add(jsonEncode({'type': 'SPEAKING_STOPPED', 'userId': speaker.id, 'name': speaker.name}));
    }

    // --- "me" (mock only: the real server never echoes our own position)
    if (!meIsReal) {
      _me = _at(_meGap);
      frames.add(_location(meId, _me!, _leaderSpeed, 76, now));
    }
    return frames;
  }

  /// Uses the device's real position for "me" from now on.
  void setMe(double lat, double lng, double? heading) {
    meIsReal = true;
    _me = (point: GeoPoint(lat, lng), heading: heading ?? 0);
  }

  static Map<String, Object?> _member(String id, String name, String vehicle, String color,
          ({GeoPoint point, double heading}) at, double speed, int battery, DateTime now, String status) =>
      {
        'userId': id,
        'name': name,
        'vehicleType': vehicle,
        'avatarColor': color,
        'lat': at.point.lat,
        'lng': at.point.lng,
        'speed': speed,
        'heading': at.heading,
        'batteryPercent': battery,
        'lastUpdate': now.millisecondsSinceEpoch,
        'status': status,
      };

  static String _location(String id, ({GeoPoint point, double heading}) at, double speed, int battery, DateTime now) =>
      jsonEncode({
        'type': 'MEMBER_LOCATION',
        'userId': id,
        'lat': double.parse(at.point.lat.toStringAsFixed(6)),
        'lng': double.parse(at.point.lng.toStringAsFixed(6)),
        'speed': double.parse(speed.toStringAsFixed(1)),
        'heading': double.parse(at.heading.toStringAsFixed(1)),
        'batteryPercent': battery,
        'serverTimestamp': now.millisecondsSinceEpoch,
      });

  static String _alert(String type, String userId, String message, int? distance) => jsonEncode({
        'type': 'ALERT',
        'alertType': type,
        'userId': userId,
        'message': message,
        'distanceMeters': ?distance,
      });
}
