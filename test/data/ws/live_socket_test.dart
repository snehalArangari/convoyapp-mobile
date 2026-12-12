import 'dart:async';
import 'dart:convert';

import 'package:convoyapp/core/network/api_exception.dart';
import 'package:convoyapp/data/ws/backoff.dart';
import 'package:convoyapp/data/ws/live_connection.dart';
import 'package:convoyapp/data/ws/live_protocol.dart';
import 'package:convoyapp/data/ws/live_socket.dart';
import 'package:convoyapp/domain/entities/live.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_live.dart';

void main() {
  late FakeScheduler clock;
  late FakeConnector connector;
  late List<bool> tokenRequests; // forceRefresh flags
  late StreamController<bool> online;
  late LiveSocket socket;
  late List<LiveEvent> events;
  late List<LiveLinkStatus> statuses;

  setUp(() {
    clock = FakeScheduler();
    connector = FakeConnector();
    tokenRequests = [];
    online = StreamController<bool>.broadcast();
    socket = LiveSocket(
      wsBase: Uri.parse('wss://api.test'),
      tripId: 'trip-1',
      connector: connector.call,
      scheduler: clock,
      backoff: Backoff(random: FixedRandom(1)), // deterministic: 1 s, 2 s, 4 s ...
      online: online.stream,
      tokens: ({required bool forceRefresh}) async {
        tokenRequests.add(forceRefresh);
        return forceRefresh ? 'fresh-token' : 'token';
      },
    );
    events = [];
    statuses = [];
    socket.events.listen(events.add);
    socket.statusChanges.listen(statuses.add);
  });

  tearDown(() async {
    await socket.dispose();
    await online.close();
  });

  Future<FakeConnection> start() async {
    final c = FakeConnection();
    connector.willConnect(c);
    socket.start();
    await settle();
    return c;
  }

  test('connects to the trip URL with the access token and forwards events', () async {
    final c = await start();

    expect(connector.uris.single.toString(), 'wss://api.test/ws/v1/trips/trip-1/live?token=token');
    expect(socket.status.state, LiveLinkState.connected);

    c.serverSend('{"type":"SNAPSHOT","members":[]}');
    c.serverSend('{"type":"PONG"}');
    await settle();
    expect(events, [isA<SnapshotEvent>()]); // PONG is consumed internally
  });

  test('pings every 25 s', () async {
    final c = await start();
    await clock.advance(const Duration(seconds: 24));
    expect(c.sent, isEmpty);
    c.serverSend('{"type":"PONG"}'); // keep it alive
    await clock.advance(const Duration(seconds: 1));
    expect(c.sent, ['{"type":"PING"}']);
    c.serverSend('{"type":"PONG"}');
    await clock.advance(const Duration(seconds: 25));
    expect(c.sent, hasLength(2));
  });

  test('network drop -> reconnect with exponential backoff, reset after success', () async {
    final first = await start();
    connector.willFail(const LiveHandshakeException(null)); // 1st retry fails
    connector.willConnect(); // 2nd retry succeeds

    await first.serverClose(); // 1006-like drop, no close code
    await settle();
    expect(socket.status.state, LiveLinkState.reconnecting);

    await clock.advance(const Duration(milliseconds: 999));
    expect(connector.uris, hasLength(1));
    await clock.advance(const Duration(milliseconds: 1)); // 1 s
    expect(connector.uris, hasLength(2));
    await clock.advance(const Duration(seconds: 2)); // then 2 s
    expect(connector.uris, hasLength(3));
    expect(socket.status.state, LiveLinkState.connected);
    expect(statuses.map((s) => s.state), containsAllInOrder([LiveLinkState.reconnecting, LiveLinkState.connected]));
  });

  test('close 4001 TOKEN_EXPIRED -> forced token refresh and immediate reconnect', () async {
    final c = await start();
    connector.willConnect();

    await c.serverClose(4001, 'TOKEN_EXPIRED');
    await clock.advance(Duration.zero);

    expect(tokenRequests, [false, true]);
    expect(connector.uris.last.queryParameters['token'], 'fresh-token');
    expect(socket.status.state, LiveLinkState.connected);
  });

  for (final (code, reason, expected) in [
    (4004, 'TRIP_ENDED', LiveTerminalReason.tripEnded),
    (4003, 'REMOVED_FROM_TRIP', LiveTerminalReason.removed),
    (4003, 'LEFT_TRIP', LiveTerminalReason.left),
  ]) {
    test('close $code $reason is terminal (no reconnect)', () async {
      final c = await start();
      await c.serverClose(code, reason);
      await settle();
      await clock.advance(const Duration(minutes: 5));

      expect(socket.status.state, LiveLinkState.closed);
      expect(socket.status.terminal, expected);
      expect(connector.uris, hasLength(1));
    });
  }

  test('close 4008 IDLE_TIMEOUT reconnects', () async {
    final c = await start();
    connector.willConnect();
    await c.serverClose(4008, 'IDLE_TIMEOUT');
    await clock.advance(const Duration(seconds: 1));
    expect(connector.uris, hasLength(2));
  });

  test('handshake 403 (not a member) is terminal; 401 retries once with a refreshed token', () async {
    connector.willFail(const LiveHandshakeException(401));
    connector.willFail(const LiveHandshakeException(403));
    socket.start();
    await settle();
    await clock.advance(Duration.zero);

    expect(tokenRequests, [false, true]);
    expect(socket.status.terminal, LiveTerminalReason.notMember);
  });

  test('rejected refresh token ends the live session', () async {
    final s = LiveSocket(
      wsBase: Uri.parse('wss://api.test'),
      tripId: 't',
      connector: connector.call,
      scheduler: clock,
      tokens: ({required bool forceRefresh}) async =>
          throw const ApiException(kind: ApiErrorKind.unauthorized, code: 'INVALID_REFRESH_TOKEN'),
    );
    s.start();
    await settle();
    expect(s.status.terminal, LiveTerminalReason.sessionExpired);
    await s.dispose();
  });

  test('offline waits for the network instead of retrying, then reconnects at once', () async {
    final c = await start();
    online.add(false);
    await c.serverClose();
    await settle();
    expect(socket.status.state, LiveLinkState.offline);

    await clock.advance(const Duration(minutes: 2));
    expect(connector.uris, hasLength(1)); // no attempts while offline

    connector.willConnect();
    online.add(true);
    await settle();
    expect(connector.uris, hasLength(2));
    expect(socket.status.state, LiveLinkState.connected);
  });

  test('no data for 70 s -> drop the zombie connection and reconnect', () async {
    final c = await start();
    connector.willConnect();
    await clock.advance(const Duration(seconds: 75)); // pings get no answer

    expect(c.closedByClient, isTrue);
    expect(connector.uris, hasLength(2));
  });

  test('sendLocation only while connected', () async {
    final fix = LocationFix(lat: 18.52, lng: 73.85, speed: 12, timestamp: DateTime.utc(2026, 12, 6, 10));
    expect(socket.sendLocation(fix), isFalse);

    final c = await start();
    expect(socket.sendLocation(fix), isTrue);
    final sent = jsonDecode(c.sent.single) as Map<String, Object?>;
    expect(sent['type'], 'LOCATION_UPDATE');
    expect(sent['clientTimestamp'], fix.timestamp.millisecondsSinceEpoch);

    await c.serverClose();
    await settle();
    expect(socket.sendLocation(fix), isFalse);
  });

  test('dispose closes the connection and stops reconnecting', () async {
    final c = await start();
    await socket.dispose();
    expect(c.closedByClient, isTrue);
    expect(socket.status.terminal, LiveTerminalReason.stopped);
    await clock.advance(const Duration(minutes: 1));
    expect(connector.uris, hasLength(1));
  });

  test('protocol helper builds PING', () => expect(LiveProtocol.ping, '{"type":"PING"}'));
}
