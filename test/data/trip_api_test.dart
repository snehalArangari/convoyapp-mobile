import 'package:convoyapp/core/network/api_exception.dart';
import 'package:convoyapp/data/api/trip_api.dart';
import 'package:convoyapp/domain/entities/trip.dart';
import 'package:convoyapp/domain/entities/user.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../support/trip_fixtures.dart';
import 'api_clients_test.dart' show MockDio, httpError, ok;

void main() {
  late MockDio dio;
  late TripApi api;

  setUp(() {
    dio = MockDio();
    api = TripApi(dio);
  });

  group('parsing', () {
    test('trip with members and destination', () {
      final t = Trip.fromJson(tripJson(members: [memberJson(), memberJson(userId: 'u-2', role: 'MEMBER', name: 'Meera')]));
      expect(t.code, 'K7MX2Q');
      expect(t.isActive, isTrue);
      expect(t.destination.hasPosition, isTrue);
      expect(t.members, hasLength(2));
      expect(t.members.first.isOwner, isTrue);
      expect(t.members.first.vehicleType, VehicleType.bike);
      expect(t.isOwnedBy('u-1'), isTrue);
      expect(t.isOwnedBy('u-2'), isFalse);
      expect(t.member('u-2')!.name, 'Meera');
    });

    test('ended trip without destination', () {
      final t = Trip.fromJson(tripJson(status: 'ENDED', withDestination: false));
      expect(t.isActive, isFalse);
      expect(t.endedAt, isNotNull);
      expect(t.destination.isEmpty, isTrue);
    });
  });

  test('create sends only the fields that are set', () async {
    when(() => dio.post<Object?>('/trips', data: any(named: 'data'))).thenAnswer((_) async => ok(tripJson(), '/trips'));

    await api.create(name: '  Sunday ride ');
    await api.create(name: 'Ride', destination: const Destination(name: 'Lonavala', lat: 18.75, lng: 73.4));

    final bodies = verify(() => dio.post<Object?>('/trips', data: captureAny(named: 'data'))).captured;
    expect(bodies[0], {'name': 'Sunday ride'});
    expect(bodies[1], {'name': 'Ride', 'destinationName': 'Lonavala', 'destinationLat': 18.75, 'destinationLng': 73.4});
  });

  test('join posts the code; 409 TRIP_FULL keeps maxMembers', () async {
    when(() => dio.post<Object?>('/trips/join', data: {'code': 'K7MX2Q'}))
        .thenAnswer((_) async => ok(tripJson(), '/trips/join'));
    when(() => dio.post<Object?>('/trips/join', data: {'code': 'FULL22'}))
        .thenThrow(httpError(409, 'TRIP_FULL', '/trips/join', details: {'maxMembers': 20}));

    expect((await api.join('K7MX2Q')).id, 't-1');
    await expectLater(
      api.join('FULL22'),
      throwsA(isA<ApiException>()
          .having((e) => e.kind, 'kind', ApiErrorKind.conflict)
          .having((e) => e.detailsMap['maxMembers'], 'max', 20)),
    );
  });

  test('active() returns the first trip of the list, or null', () async {
    when(() => dio.get<Object?>('/trips/active')).thenAnswer((_) async => ok([tripJson()], '/trips/active'));
    expect((await api.active())!.id, 't-1');

    when(() => dio.get<Object?>('/trips/active')).thenAnswer((_) async => ok(<Object?>[], '/trips/active'));
    expect(await api.active(), isNull);
  });

  test('history() parses the page envelope', () async {
    when(() => dio.get<Object?>('/trips/history', queryParameters: {'page': 0, 'size': 20}))
        .thenAnswer((_) async => ok({
              'content': [summaryJson(1), summaryJson(2)],
              'page': 0,
              'size': 20,
              'totalElements': 2,
              'totalPages': 1,
              'last': true,
            }, '/trips/history'));

    final page = await api.history();
    expect(page.items.map((t) => t.name), ['Ride 1', 'Ride 2']);
    expect(page.last, isTrue);
    expect(page.items.first.status, TripStatus.ended);
  });

  test('leave / end / remove / destination hit the right endpoints', () async {
    when(() => dio.post<Object?>('/trips/t-1/leave')).thenAnswer((_) async => ok(null, '/trips/t-1/leave'));
    when(() => dio.post<Object?>('/trips/t-1/end')).thenAnswer((_) async => ok(tripJson(status: 'ENDED'), '/end'));
    when(() => dio.delete<Object?>('/trips/t-1/members/u-2')).thenAnswer((_) async => ok(tripJson(), '/members'));
    when(() => dio.put<Object?>('/trips/t-1/destination', data: any(named: 'data')))
        .thenAnswer((_) async => ok(tripJson(), '/destination'));

    await api.leave('t-1');
    expect((await api.end('t-1')).isActive, isFalse);
    await api.removeMember('t-1', 'u-2');
    await api.updateDestination('t-1', const Destination(name: ' Goa ', lat: 15.3, lng: 74.1));

    final body = verify(() => dio.put<Object?>('/trips/t-1/destination', data: captureAny(named: 'data'))).captured.single;
    expect(body, {'destinationName': 'Goa', 'destinationLat': 15.3, 'destinationLng': 74.1});
  });

  test('network errors become ApiException(network)', () async {
    when(() => dio.get<Object?>('/trips/active'))
        .thenThrow(DioException.connectionError(requestOptions: RequestOptions(path: '/trips/active'), reason: 'x'));
    await expectLater(api.active(), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.network)));
  });
}
