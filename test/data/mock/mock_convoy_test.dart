import 'package:convoyapp/core/utils/geo.dart';
import 'package:convoyapp/data/mock/mock_backend.dart';
import 'package:convoyapp/data/mock/mock_convoy.dart';
import 'package:convoyapp/data/ws/live_connection.dart';
import 'package:convoyapp/data/ws/live_protocol.dart';
import 'package:convoyapp/domain/entities/live.dart';
import 'package:convoyapp/domain/entities/trip.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 6, 10);

  test('every frame the simulation produces parses with the real protocol parser', () {
    final convoy = MockConvoy(meId: 'me', meName: 'Me');
    final snapshot = LiveProtocol.parse(convoy.snapshotFrame(now)) as SnapshotEvent;
    expect(snapshot.members, hasLength(5));
    for (var i = 0; i < 130; i++) {
      for (final f in convoy.tick(now.add(Duration(seconds: i)))) {
        expect(() => LiveProtocol.parse(f), returnsNormally, reason: f);
      }
    }
  });

  test('riders move along the route and the script fires its alerts', () {
    final convoy = MockConvoy(meId: 'me', meName: 'Me');
    final alerts = <AlertType>[];
    GeoPoint? firstRahul;
    GeoPoint? lastRahul;
    for (var i = 1; i <= 100; i++) {
      for (final f in convoy.tick(now.add(Duration(seconds: i)))) {
        final e = LiveProtocol.parse(f);
        if (e is AlertEvent) {
          alerts.add(e.type);
        }
        if (e is MemberLocationEvent && e.userId == 'sim-rahul') {
          firstRahul ??= e.position;
          lastRahul = e.position;
        }
      }
    }
    expect(Geo.distanceMeters(firstRahul!, lastRahul!), greaterThan(1500)); // ~20 m/s for 100 s
    expect(alerts, containsAllInOrder([AlertType.leftBehind, AlertType.backOnTrack]));
    expect(alerts, contains(AlertType.lowBattery));
  });

  test('mock backend: OTP 123456 logs in and you are in an active trip', () async {
    final backend = MockBackend(latency: Duration.zero);
    final wrong = await backend.handle('POST', '/auth/otp/verify', {'phone': '+919876543210', 'otp': '000000'});
    expect(wrong.status, 401);
    final ok = await backend.handle('POST', '/auth/otp/verify', {'phone': '+919876543210', 'otp': MockBackend.otp});
    expect(ok.status, 200);

    final active = await backend.handle('GET', '/trips/active', null);
    final list = (active.body! as Map)['data']! as List;
    final trip = Trip.fromJson((list.single as Map).cast<String, Object?>());
    expect(trip.members, hasLength(5));
    expect(trip.isOwnedBy(MockBackend.meId), isTrue);
  });

  test('mock live connection: snapshot first, then the trip end closes with 4004', () async {
    final backend = MockBackend(latency: Duration.zero);
    await backend.handle('POST', '/auth/otp/verify', {'otp': MockBackend.otp});
    final conn = await backend.connect(Uri.parse('ws://mock/ws/v1/trips/${MockBackend.tripId}/live?token=x'));
    final frames = <String>[];
    final done = conn.messages.listen(frames.add).asFuture<void>();

    await Future<void>.delayed(Duration.zero);
    expect(LiveProtocol.parse(frames.first), isA<SnapshotEvent>());

    await backend.handle('POST', '/trips/${MockBackend.tripId}/end', null);
    await done;
    expect(conn.closeCode, 4004);
    expect(frames.map(LiveProtocol.parse), contains(isA<TripEndedEvent>()));

    await expectLater(backend.connect(Uri.parse('ws://mock/ws/v1/trips/${MockBackend.tripId}/live')),
        throwsA(isA<LiveHandshakeException>().having((e) => e.statusCode, 'status', 403)));
  });
}
