import 'dart:async';
import 'dart:convert';

import 'package:convoyapp/core/config/app_config.dart';
import 'package:convoyapp/core/network/network_providers.dart';
import 'package:convoyapp/data/storage/token_store.dart';
import 'package:convoyapp/data/ws/live_connection.dart';
import 'package:convoyapp/domain/entities/auth_tokens.dart';
import 'package:convoyapp/features/live/live_providers.dart';
import 'package:convoyapp/features/tracking/device_sources.dart';
import 'package:convoyapp/features/tracking/foreground_service.dart';
import 'package:convoyapp/features/tracking/location_sender.dart';
import 'package:convoyapp/features/tracking/permissions_service.dart';
import 'package:convoyapp/features/tracking/tracking_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_http.dart';
import '../../support/fake_live.dart';

class FakePermissions implements PermissionsService {
  FakePermissions({this.location = PermState.granted, this.microphone = PermState.denied, this.gps = true});

  PermState location;
  PermState microphone;
  bool gps;

  @override
  Future<PermissionsSnapshot> check() async => PermissionsSnapshot(states: {
        AppPermission.location: location,
        AppPermission.microphone: microphone,
      }, gpsEnabled: gps);

  @override
  Future<PermState> request(AppPermission permission) async => PermState.granted;

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<void> openLocationSettings() async {}
}

class FakeService implements ForegroundServiceApi {
  final buttons = StreamController<String>.broadcast();

  Future<void> dispose() => buttons.close();
  final List<bool> starts = []; // withMicrophone per start
  int stops = 0;

  @override
  Future<void> start({required String title, required String text, required String stopLabel, required bool withMicrophone}) async =>
      starts.add(withMicrophone);

  @override
  Future<void> stop() async => stops++;

  @override
  Stream<String> get buttonPresses => buttons.stream;
}

class FakeGps implements LocationSource {
  final controller = StreamController<RawFix>.broadcast();

  Future<void> dispose() => controller.close();

  @override
  Stream<RawFix> fixes() => controller.stream;
}

class FixedBattery implements BatterySource {
  @override
  Future<int?> level() async => 77;
}

void main() {
  late FakePermissions perms;
  late FakeService service;
  late FakeGps gps;
  late FakeConnector connector;
  late FakeHttpAdapter http;
  late ProviderContainer container;
  const texts = TrackingTexts(title: 'Sharing', text: 'with Ride', stopLabel: 'Stop');

  setUp(() {
    perms = FakePermissions();
    service = FakeService();
    gps = FakeGps();
    connector = FakeConnector();
    http = FakeHttpAdapter();
    container = ProviderContainer(retry: (_, _) => null, overrides: [
      appConfigProvider.overrideWithValue(AppConfig.from(api: 'https://api.test')),
      tokenStoreProvider.overrideWithValue(InMemoryTokenStore(tokens: AuthTokens(accessToken: fakeJwt(), refreshToken: 'r'))),
      httpAdapterProvider.overrideWithValue(http),
      liveConnectorProvider.overrideWithValue(connector.call),
      onlineStreamProvider.overrideWithValue(const Stream<bool>.empty()),
      permissionsServiceProvider.overrideWithValue(perms),
      foregroundServiceProvider.overrideWithValue(service),
      locationSourceProvider.overrideWithValue(gps),
      batterySourceProvider.overrideWithValue(FixedBattery()),
    ]);
    addTearDown(container.dispose);
    addTearDown(service.dispose);
    addTearDown(gps.dispose);
  });

  TrackingController tracker() => container.read(trackingControllerProvider.notifier);

  TrackingState state() => container.read(trackingControllerProvider);

  RawFix raw({double accuracy = 6, double speed = 20}) =>
      RawFix(lat: 18.52, lng: 73.85, accuracy: accuracy, speed: speed, heading: 90, timestamp: DateTime.now().toUtc());

  test('without location permission nothing starts', () async {
    perms.location = PermState.denied;
    expect(await tracker().start(tripId: 't1', texts: texts), TrackingPhase.needsPermission);
    expect(service.starts, isEmpty);
    expect(connector.uris, isEmpty);
  });

  test('GPS switched off is reported separately', () async {
    perms.gps = false;
    expect(await tracker().start(tripId: 't1', texts: texts), TrackingPhase.gpsOff);
    expect(service.starts, isEmpty);
  });

  test('starts the service (location only without mic permission) and the live socket', () async {
    connector.willConnect();
    expect(await tracker().start(tripId: 't1', texts: texts), TrackingPhase.running);
    await settle();
    expect(service.starts, [false]);
    expect(connector.uris.single.path, '/ws/v1/trips/t1/live');
    expect(state().backgroundServiceRunning, isTrue);
  });

  test('microphone service type only once RECORD_AUDIO is granted', () async {
    perms.microphone = PermState.granted;
    connector.willConnect();
    await tracker().start(tripId: 't1', texts: texts);
    expect(service.starts, [true]);
  });

  test('fixes go over the socket with battery; inaccurate ones are skipped', () async {
    final conn = FakeConnection();
    connector.willConnect(conn);
    await tracker().start(tripId: 't1', texts: texts);
    await settle();

    gps.controller.add(raw(accuracy: 150));
    await settle();
    expect(conn.sent, isEmpty);
    expect(state().skippedInaccurate, 1);

    gps.controller.add(raw());
    await settle();
    final msg = jsonDecode(conn.sent.single) as Map<String, Object?>;
    expect(msg['type'], 'LOCATION_UPDATE');
    expect(msg['batteryPercent'], 77);
    expect(state().lastChannel, SendChannel.socket);

    gps.controller.add(raw()); // < 2 s later at 72 km/h: waits
    await settle();
    expect(conn.sent, hasLength(1));
  });

  test('socket down -> REST fallback', () async {
    connector.willFail(const LiveHandshakeException(null));
    http.on('POST', '/trips/t1/location', (r) async => FakeResponse.ok({'status': 'ACCEPTED'}));
    await tracker().start(tripId: 't1', texts: texts);
    await settle();

    gps.controller.add(raw());
    await settle();
    expect(http.count('POST', '/trips/t1/location'), 1);
    expect(state().lastChannel, SendChannel.rest);
  });

  test('notification "Stop" pauses sharing and stops the service', () async {
    connector.willConnect();
    await tracker().start(tripId: 't1', texts: texts);
    service.buttons.add(FlutterForegroundServiceApi.stopButtonId);
    await settle();
    expect(state().phase, TrackingPhase.paused);
    expect(service.stops, 1);
  });

  test('trip ended on the server (close 4004) stops tracking', () async {
    final conn = FakeConnection();
    connector.willConnect(conn);
    await tracker().start(tripId: 't1', texts: texts);
    await settle();

    conn.serverSend('{"type":"TRIP_ENDED"}');
    await conn.serverClose(4004, 'TRIP_ENDED');
    await settle();

    expect(state().phase, TrackingPhase.idle);
    expect(service.stops, greaterThanOrEqualTo(1));
  });
}
