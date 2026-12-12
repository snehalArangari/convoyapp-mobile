import 'package:convoyapp/core/utils/geo.dart';
import 'package:convoyapp/data/ws/live_protocol.dart';
import 'package:convoyapp/data/ws/live_socket.dart';
import 'package:convoyapp/domain/entities/live.dart';
import 'package:convoyapp/features/live/live_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 6, 10);
  const a = LiveMember(userId: 'a', name: 'Aarav', status: PresenceStatus.online, position: GeoPoint(1, 1));
  const b = LiveMember(userId: 'b', name: 'Meera', status: PresenceStatus.offline);

  LiveTripState apply(LiveTripState s, LiveEvent e) => LiveReducer.apply(s, e, now: now);

  LiveTripState withMembers() => apply(const LiveTripState(tripId: 't'), const SnapshotEvent([a, b]));

  test('SNAPSHOT rebuilds the member list but keeps speaking flags', () {
    var s = withMembers();
    expect(s.hasSnapshot, isTrue);
    s = apply(s, const SpeakingEvent(userId: 'b', speaking: true));
    s = apply(s, const SnapshotEvent([b]));
    expect(s.members.keys, ['b']);
    expect(s.members['b']!.speaking, isTrue);
  });

  test('MEMBER_LOCATION moves the member and marks it online', () {
    final s = apply(withMembers(), MemberLocationEvent(
        userId: 'b', position: const GeoPoint(2, 2), speed: 10, heading: 90, batteryPercent: 50, serverTimestamp: now));
    final m = s.members['b']!;
    expect(m.position, const GeoPoint(2, 2));
    expect(m.status, PresenceStatus.online);
    expect(m.lastUpdate, now);
    expect(m.name, 'Meera');
  });

  test('joined / removed / left', () {
    var s = apply(withMembers(), const MembershipEvent(MembershipChange.joined, 'c', 'Kabir'));
    expect(s.members['c']!.status, PresenceStatus.offline);
    s = apply(s, const MembershipEvent(MembershipChange.removed, 'c', 'Kabir'));
    s = apply(s, const MembershipEvent(MembershipChange.left, 'b', 'Meera'));
    expect(s.members.keys, ['a']);
  });

  test('MEMBER_STATUS changes presence only', () {
    final s = apply(withMembers(), const MemberStatusEvent('a', PresenceStatus.stale));
    expect(s.members['a']!.status, PresenceStatus.stale);
    expect(s.members['a']!.position, const GeoPoint(1, 1));
  });

  test('alerts get ids, are bounded and dismissible', () {
    var s = withMembers();
    for (var i = 0; i < 7; i++) {
      s = apply(s, AlertEvent(type: AlertType.lowBattery, userId: 'a', message: 'm$i'));
    }
    expect(s.alerts, hasLength(LiveReducer.maxAlerts));
    expect(s.alerts.last.message, 'm6');
    final id = s.alerts.first.id;
    s = LiveReducer.dismissAlert(s, id);
    expect(s.alerts.map((x) => x.id), isNot(contains(id)));
  });

  test('floor taken / released; leaving holder clears the floor', () {
    var s = apply(withMembers(), FloorTakenEvent(userId: 'a', name: 'Aarav', expiresAt: now));
    expect(s.floor!.userId, 'a');
    s = apply(s, const FloorReleasedEvent(userId: 'b'));
    expect(s.floor, isNotNull); // not the holder
    s = apply(s, const MembershipEvent(MembershipChange.left, 'a', 'Aarav'));
    expect(s.floor, isNull);
  });

  test('TRIP_ENDED is terminal', () {
    expect(apply(withMembers(), const TripEndedEvent()).terminal, LiveTerminalReason.tripEnded);
  });

  test('own fixes update my marker locally', () {
    final s = LiveReducer.applyOwnFix(withMembers(), 'b',
        LocationFix(lat: 3, lng: 4, speed: 5, heading: 6, batteryPercent: 70, timestamp: now));
    expect(s.members['b']!.position, const GeoPoint(3, 4));
    expect(s.members['b']!.status, PresenceStatus.online);
  });
}
