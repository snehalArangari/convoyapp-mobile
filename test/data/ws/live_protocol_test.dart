import 'dart:convert';

import 'package:convoyapp/data/ws/live_protocol.dart';
import 'package:convoyapp/domain/entities/live.dart';
import 'package:convoyapp/domain/entities/user.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('SNAPSHOT with positioned and not-yet-positioned members', () {
    final e = LiveProtocol.parse(jsonEncode({
      'type': 'SNAPSHOT',
      'members': [
        {
          'userId': 'a', 'name': 'Aarav', 'vehicleType': 'BIKE', 'avatarColor': '#1E88E5', 'lat': 18.52, 'lng': 73.85,
          'speed': 14.2, 'heading': 88.0, 'batteryPercent': 71, 'lastUpdate': 1767225601000, 'status': 'ONLINE',
        },
        {'userId': 'b', 'name': 'Meera', 'vehicleType': 'CAR', 'status': 'OFFLINE'},
      ],
    })) as SnapshotEvent;
    expect(e.members, hasLength(2));
    expect(e.members[0].position!.lat, 18.52);
    expect(e.members[0].vehicleType, VehicleType.bike);
    expect(e.members[0].lastUpdate, DateTime.fromMillisecondsSinceEpoch(1767225601000, isUtc: true));
    expect(e.members[1].position, isNull);
    expect(e.members[1].status, PresenceStatus.offline);
  });

  test('MEMBER_LOCATION with optional fields omitted', () {
    final e = LiveProtocol.parse('{"type":"MEMBER_LOCATION","userId":"a","lat":1,"lng":2,"serverTimestamp":1000}')
        as MemberLocationEvent;
    expect(e.position.lng, 2.0);
    expect(e.speed, isNull);
    expect(e.serverTimestamp.millisecondsSinceEpoch, 1000);
  });

  test('membership, status, alerts, voice and floor events', () {
    expect((LiveProtocol.parse('{"type":"MEMBER_REMOVED","userId":"b","name":"Meera"}') as MembershipEvent).change,
        MembershipChange.removed);
    expect((LiveProtocol.parse('{"type":"MEMBER_STATUS","userId":"b","status":"STALE"}') as MemberStatusEvent).status,
        PresenceStatus.stale);
    final alert = LiveProtocol.parse(
        '{"type":"ALERT","alertType":"LEFT_BEHIND","userId":"b","message":"2.4 km away","distanceMeters":2400}') as AlertEvent;
    expect(alert.type, AlertType.leftBehind);
    expect(alert.distanceMeters, 2400);
    expect((LiveProtocol.parse('{"type":"SPEAKING_STOPPED","userId":"b"}') as SpeakingEvent).speaking, isFalse);
    expect((LiveProtocol.parse('{"type":"FLOOR_TAKEN","userId":"b","expiresAt":5000}') as FloorTakenEvent).expiresAt
        .millisecondsSinceEpoch, 5000);
    expect((LiveProtocol.parse('{"type":"FLOOR_RELEASED","userId":"b","reason":"EXPIRED"}') as FloorReleasedEvent).reason,
        'EXPIRED');
    expect(LiveProtocol.parse('{"type":"TRIP_ENDED"}'), isA<TripEndedEvent>());
    expect(LiveProtocol.parse('{"type":"ERROR","code":"STALE_UPDATE","message":"x"}'), isA<ServerErrorEvent>());
  });

  test('unknown types are tolerated, broken frames are rejected', () {
    expect((LiveProtocol.parse('{"type":"WEATHER","x":1}') as UnknownEvent).type, 'WEATHER');
    expect(() => LiveProtocol.parse('not json'), throwsFormatException);
    expect(() => LiveProtocol.parse('{"type":"MEMBER_STATUS"}'), throwsFormatException);
  });

  test('LOCATION_UPDATE serialization clamps speed / heading and uses epoch ms', () {
    final fix = LocationFix(
        lat: 18.5, lng: 73.8, speed: -1, heading: 370, accuracy: 6, batteryPercent: 80, timestamp: DateTime.utc(2026));
    final json = jsonDecode(LiveProtocol.locationUpdate(fix)) as Map<String, Object?>;
    expect(json, {
      'type': 'LOCATION_UPDATE',
      'lat': 18.5,
      'lng': 73.8,
      'speed': 0,
      'heading': 10.0,
      'accuracy': 6.0,
      'batteryPercent': 80,
      'clientTimestamp': DateTime.utc(2026).millisecondsSinceEpoch,
    });
  });

  test('fix freshness (server rejects > 60 s old)', () {
    final now = DateTime.utc(2026, 1, 1, 12);
    expect(LocationFix(lat: 0, lng: 0, timestamp: now.subtract(const Duration(seconds: 30))).isFreshAt(now), isTrue);
    expect(LocationFix(lat: 0, lng: 0, timestamp: now.subtract(const Duration(seconds: 58))).isFreshAt(now), isFalse);
  });
}
