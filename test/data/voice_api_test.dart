import 'package:convoyapp/data/api/voice_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'api_clients_test.dart' show MockDio, ok;

void main() {
  test('token and status parse the backend contract', () async {
    final dio = MockDio();
    when(() => dio.post<Object?>('/trips/t1/voice/token')).thenAnswer((_) async => ok({
          'livekitUrl': 'wss://lk.example.com',
          'token': 'eyJ.x.y',
          'roomName': 'trip-t1',
          'identity': 'u1',
          'expiresAt': '2026-12-06T11:00:00Z',
        }, '/token'));
    when(() => dio.get<Object?>('/trips/t1/voice/status')).thenAnswer((_) async => ok({
          'enabled': true,
          'roomName': 'trip-t1',
          'exclusiveTalk': true,
          'floorHolder': 'u2',
          'participants': <Object?>[],
        }, '/status'));

    final api = VoiceApi(dio);
    final t = await api.token('t1');
    expect(t.livekitUrl, 'wss://lk.example.com');
    expect(t.expiresAt, DateTime.utc(2026, 12, 6, 11));
    expect(t.toString(), isNot(contains('eyJ')));
    final s = await api.status('t1');
    expect(s.exclusiveTalk, isTrue);
    expect(s.floorHolder, 'u2');
  });
}
