import 'package:convoyapp/core/network/api_exception.dart';
import 'package:convoyapp/domain/entities/live.dart';
import 'package:convoyapp/features/tracking/location_sender.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var now = DateTime.utc(2026, 12, 6, 10);
  late bool socketUp;
  late List<LocationFix> viaSocket;
  late List<LocationFix> viaRest;
  late Object? restError;
  late LocationSender sender;

  LocationFix fix(double lat, {Duration age = Duration.zero}) => LocationFix(lat: lat, lng: 73.8, timestamp: now.subtract(age));

  setUp(() {
    now = DateTime.utc(2026, 12, 6, 10);
    socketUp = true;
    viaSocket = [];
    viaRest = [];
    restError = null;
    sender = LocationSender(
      sendOverSocket: (f) {
        if (socketUp) {
          viaSocket.add(f);
        }
        return socketUp;
      },
      postOverRest: (f) async {
        if (restError != null) {
          throw restError!;
        }
        viaRest.add(f);
        return 'ACCEPTED';
      },
      now: () => now,
    );
  });

  test('socket first', () async {
    expect(await sender.send(fix(1)), SendChannel.socket);
    expect(viaSocket, hasLength(1));
    expect(viaRest, isEmpty);
  });

  test('socket down but online -> REST fallback', () async {
    socketUp = false;
    expect(await sender.send(fix(1)), SendChannel.rest);
    expect(viaRest.single.lat, 1);
  });

  test('offline keeps only the LATEST fix, and flushes it once back', () async {
    socketUp = false;
    sender.online = false;
    expect(await sender.send(fix(1)), SendChannel.buffered);
    expect(await sender.send(fix(2)), SendChannel.buffered);
    expect(await sender.send(fix(3)), SendChannel.buffered);
    expect(sender.pending!.lat, 3);
    expect(viaRest, isEmpty);

    sender.online = true;
    socketUp = true;
    expect(await sender.flush(), SendChannel.socket);
    expect(viaSocket.map((f) => f.lat), [3]); // not 1, 2, 3
    expect(sender.pending, isNull);
    expect(await sender.flush(), isNull);
  });

  test('a buffered fix that is too old is dropped (server rejects > 60 s)', () async {
    socketUp = false;
    sender.online = false;
    await sender.send(fix(1));
    now = now.add(const Duration(seconds: 70));
    sender.online = true;
    expect(await sender.flush(), SendChannel.dropped);
    expect(viaRest, isEmpty);
  });

  test('REST network error buffers; REST business error drops', () async {
    socketUp = false;
    restError = const ApiException(kind: ApiErrorKind.network, code: 'NETWORK');
    expect(await sender.send(fix(1)), SendChannel.buffered);
    restError = const ApiException(kind: ApiErrorKind.badRequest, code: 'VALIDATION_FAILED', details: {'reason': 'STALE_UPDATE'});
    expect(await sender.send(fix(2)), SendChannel.dropped);
  });
}
