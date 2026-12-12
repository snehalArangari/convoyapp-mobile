import 'dart:async';

import 'package:convoyapp/core/config/app_config.dart';
import 'package:convoyapp/core/network/api_exception.dart';
import 'package:convoyapp/core/network/network_providers.dart';
import 'package:convoyapp/data/api/voice_api.dart';
import 'package:convoyapp/data/storage/token_store.dart';
import 'package:convoyapp/features/live/live_providers.dart';
import 'package:convoyapp/features/tracking/permissions_service.dart';
import 'package:convoyapp/features/voice/voice_controller.dart';
import 'package:convoyapp/features/voice/voice_room.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../support/fake_live.dart';
import '../tracking/tracking_controller_test.dart' show FakePermissions;

class MockVoiceApi extends Mock implements VoiceApi {}

class FakeVoiceRoom implements VoiceRoom {
  final events$ = StreamController<VoiceRoomEvent>.broadcast(sync: true);
  final List<String> log = [];
  List<AudioRoute> routes = const [AudioRoute.speaker, AudioRoute.earpiece];
  bool micOn = false;

  @override
  Stream<VoiceRoomEvent> get events => events$.stream;

  @override
  Future<void> connect(String url, String token) async => log.add('connect $url $token');

  @override
  Future<void> publishMutedMicrophone() async => log.add('publishMuted');

  @override
  Future<void> setMicrophoneOn(bool on) async {
    micOn = on;
    log.add('mic $on');
  }

  @override
  Future<List<AudioRoute>> availableRoutes() async => routes;

  @override
  Future<void> setRoute(AudioRoute route) async => log.add('route ${route.name}');

  @override
  Future<void> disconnect() async {
    log.add('disconnect');
    await events$.close();
  }
}

void main() {
  const tripId = 't1';
  late MockVoiceApi api;
  late FakePermissions perms;
  late FakeScheduler clock;
  late List<FakeVoiceRoom> rooms;
  late ProviderContainer container;
  late int tokenCalls;

  VoiceToken token({Duration validFor = const Duration(hours: 1)}) => VoiceToken(
        livekitUrl: 'wss://lk.test',
        token: 'jwt-${++tokenCalls}',
        roomName: 'trip-$tripId',
        identity: 'me',
        expiresAt: clock.current.add(validFor),
      );

  setUp(() {
    api = MockVoiceApi();
    perms = FakePermissions(microphone: PermState.granted);
    clock = FakeScheduler();
    rooms = [];
    tokenCalls = 0;
    when(() => api.token(tripId)).thenAnswer((_) async => token());
    when(() => api.status(tripId)).thenAnswer((_) async => const VoiceStatus(enabled: true, exclusiveTalk: false));
    container = ProviderContainer(retry: (_, _) => null, overrides: [
      appConfigProvider.overrideWithValue(AppConfig.from(api: 'https://api.test')),
      tokenStoreProvider.overrideWithValue(InMemoryTokenStore()),
      voiceApiProvider.overrideWithValue(api),
      permissionsServiceProvider.overrideWithValue(perms),
      liveSchedulerProvider.overrideWithValue(clock),
      voiceRoomFactoryProvider.overrideWithValue(() {
        final r = FakeVoiceRoom();
        rooms.add(r);
        return r;
      }),
    ]);
    final sub = container.listen(voiceControllerProvider(tripId), (_, _) {});
    addTearDown(sub.close);
    addTearDown(container.dispose);
  });

  VoiceController voice() => container.read(voiceControllerProvider(tripId).notifier);

  VoiceState state() => container.read(voiceControllerProvider(tripId));

  test('without microphone permission it does not fetch a token', () async {
    perms.microphone = PermState.denied;
    await voice().connect();
    expect(state().phase, VoicePhase.needsPermission);
    verifyNever(() => api.token(any()));
  });

  test('connects, publishes the microphone MUTED and picks the speaker', () async {
    await voice().connect();
    expect(state().phase, VoicePhase.ready);
    expect(rooms.single.log, ['connect wss://lk.test jwt-1', 'publishMuted', 'route speaker']);
    expect(rooms.single.micOn, isFalse);
  });

  test('a Bluetooth headset is preferred when present', () async {
    container.read(voiceRoomFactoryProvider); // ensure override in place
    await voice().connect();
    rooms.single.routes = const [AudioRoute.speaker, AudioRoute.bluetooth];
    await voice().refreshRoutes();
    await voice().setRoute(AudioRoute.bluetooth);
    expect(state().route, AudioRoute.bluetooth);
  });

  test('backend says voice unavailable / disabled -> friendly state, map unaffected, retry works', () async {
    when(() => api.token(tripId)).thenThrow(const ApiException(kind: ApiErrorKind.server, code: 'VOICE_UNAVAILABLE', statusCode: 503));
    await voice().connect();
    expect(state().phase, VoicePhase.unavailable);
    expect(rooms, isEmpty);

    when(() => api.token(tripId)).thenThrow(const ApiException(kind: ApiErrorKind.server, code: 'VOICE_DISABLED', statusCode: 503));
    await voice().retry();
    expect(state().phase, VoicePhase.disabled);

    when(() => api.token(tripId)).thenAnswer((_) async => token());
    await voice().retry();
    expect(state().phase, VoicePhase.ready);
  });

  test('push-to-talk toggles the microphone only while held', () async {
    await voice().connect();
    await voice().startTalking();
    expect(state().phase, VoicePhase.talking);
    expect(rooms.single.micOn, isTrue);
    rooms.single.events$.add(const ActiveSpeakersChanged({'me'}));
    expect(state().activeSpeakers, {'me'});

    await voice().stopTalking();
    expect(state().phase, VoicePhase.ready);
    expect(rooms.single.micOn, isFalse);
  });

  test('owner mute: mic off, talking refused; unmute republishes', () async {
    await voice().connect();
    await voice().startTalking();
    rooms.single.events$.add(const PublishPermissionChanged(canPublish: false));
    await settle();
    expect(state().phase, VoicePhase.mutedByOwner);
    expect(rooms.single.micOn, isFalse);

    await voice().startTalking();
    expect(rooms.single.micOn, isFalse);

    rooms.single.events$.add(const PublishPermissionChanged(canPublish: true));
    await settle();
    expect(state().phase, VoicePhase.ready);
    expect(rooms.single.log.where((l) => l == 'publishMuted'), hasLength(2));
  });

  group('floor control (exclusive talk)', () {
    setUp(() {
      when(() => api.status(tripId)).thenAnswer((_) async => const VoiceStatus(enabled: true, exclusiveTalk: true));
    });

    test('someone else holds the floor: stay muted and show who', () async {
      when(() => api.requestFloor(tripId)).thenThrow(const ApiException(
          kind: ApiErrorKind.conflict, code: 'FLOOR_TAKEN', statusCode: 409, details: {'holder': 'rahul', 'expiresInMs': 12000}));
      await voice().connect();
      await voice().startTalking();
      expect(state().phase, VoicePhase.ready);
      expect(state().floorBusyBy, 'rahul');
      expect(rooms.single.micOn, isFalse);
    });

    test('granted floor is renewed while held and released afterwards', () async {
      when(() => api.requestFloor(tripId)).thenAnswer((_) async => clock.current.add(const Duration(seconds: 30)));
      when(() => api.renewFloor(tripId)).thenAnswer((_) async => clock.current.add(const Duration(seconds: 30)));
      when(() => api.releaseFloor(tripId)).thenAnswer((_) async {});
      await voice().connect();
      await voice().startTalking();
      expect(state().phase, VoicePhase.talking);

      await clock.advance(const Duration(seconds: 41));
      verify(() => api.renewFloor(tripId)).called(2);

      await voice().stopTalking();
      await settle();
      verify(() => api.releaseFloor(tripId)).called(1);
      await clock.advance(const Duration(minutes: 1));
      verifyNever(() => api.renewFloor(tripId));
    });
  });

  test('network drop -> reconnect with backoff', () async {
    await voice().connect();
    rooms.single.events$.add(const RoomDisconnected(VoiceDisconnect.network));
    await settle();
    expect(state().phase, VoicePhase.connecting);

    await clock.advance(const Duration(seconds: 3));
    expect(rooms, hasLength(2));
    expect(state().phase, VoicePhase.ready);
  });

  test('removed from the trip / room deleted -> voice ends, no reconnect', () async {
    await voice().connect();
    rooms.single.events$.add(const RoomDisconnected(VoiceDisconnect.removed));
    await settle();
    await clock.advance(const Duration(minutes: 5));
    expect(state().phase, VoicePhase.ended);
    expect(rooms, hasLength(1));
  });

  test('token rotation before expiry waits until the button is released', () async {
    when(() => api.token(tripId)).thenAnswer((_) async => token(validFor: const Duration(minutes: 10)));
    await voice().connect();
    await voice().startTalking();

    await clock.advance(const Duration(minutes: 8, seconds: 1)); // 2 min before expiry
    expect(rooms, hasLength(1)); // not while talking

    await voice().stopTalking();
    await settle();
    expect(rooms, hasLength(2));
    expect(tokenCalls, 2);
    expect(state().phase, VoicePhase.ready);
  });
}
