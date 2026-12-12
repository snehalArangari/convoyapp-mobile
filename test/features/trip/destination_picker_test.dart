import 'package:convoyapp/core/utils/geo.dart';
import 'package:convoyapp/domain/entities/trip.dart';
import 'package:convoyapp/features/live_map/map_tiles.dart';
import 'package:convoyapp/features/tracking/device_sources.dart';
import 'package:convoyapp/features/tracking/permissions_service.dart';
import 'package:convoyapp/features/trip/destination_picker_screen.dart';
import 'package:convoyapp/features/trip/place_search.dart';
import 'package:convoyapp/l10n/app_localizations.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_http.dart';

class FakePlaces implements PlaceSearch {
  final queries = <String>[];
  GeoPoint? lastNear;
  bool fail = false;

  @override
  Future<List<PlaceResult>> search(String query, {GeoPoint? near}) async {
    queries.add(query);
    lastNear = near;
    if (fail) {
      throw const PlaceSearchException();
    }
    return const [
      PlaceResult(name: 'Lonavala', detail: 'Town · Maharashtra, India', point: GeoPoint(18.755, 73.402)),
      PlaceResult(name: 'Lonavala', detail: 'Station · Maharashtra, India', point: GeoPoint(18.750, 73.407)),
    ];
  }
}

class FakeHere implements CurrentLocation {
  int calls = 0;

  @override
  Future<GeoPoint?> current() async {
    calls++;
    return const GeoPoint(18.52, 73.85);
  }
}

class FakePerms implements PermissionsService {
  FakePerms(this.location);

  PermState location;
  final requested = <AppPermission>[];

  @override
  Future<PermissionsSnapshot> check() async =>
      PermissionsSnapshot(states: {AppPermission.location: location}, gpsEnabled: true);

  @override
  Future<PermState> request(AppPermission permission) async {
    requested.add(permission);
    location = PermState.granted;
    return location;
  }

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<void> openLocationSettings() async {}
}

void main() {
  group('PhotonPlaceSearch', () {
    test('parses names, place type and area; skips unusable features', () {
      final results = PhotonPlaceSearch.parsePhoton({
        'features': [
          {
            'geometry': {
              'coordinates': [73.402, 18.755],
            },
            'properties': {
              'name': 'Lonavala',
              'osm_value': 'town',
              'county': 'Mawal',
              'state': 'Maharashtra',
              'country': 'India',
            },
          },
          {
            'geometry': {
              'coordinates': [73.85, 18.52],
            },
            'properties': {'street': 'FC Road', 'housenumber': '12', 'city': 'Pune', 'osm_value': 'bus_station'},
          },
          {
            'geometry': {
              'coordinates': [1, 2],
            },
            'properties': <String, Object?>{},
          }, // no name
          {
            'properties': {'name': 'No geometry'},
          },
        ],
      });
      expect(results.map((r) => r.name), ['Lonavala', 'FC Road 12']);
      expect(results[0].detail, 'Town · Mawal, Maharashtra, India');
      expect(results[0].point, const GeoPoint(18.755, 73.402));
      expect(results[1].detail, 'Bus station · Pune');
    });

    test('sends the text and a rounded position for ranking', () async {
      final http = FakeHttpAdapter()
        ..on('GET', '/api/', (_) async => const FakeResponse(200, {'features': <Object>[]}));
      final search = PhotonPlaceSearch(Dio(BaseOptions(baseUrl: 'https://photon.test'))..httpClientAdapter = http);
      await search.search('Lonavala', near: const GeoPoint(18.523456, 73.857891));
      final q = http.requests.single.queryParameters;
      expect(q['q'], 'Lonavala');
      expect(q['lat'], '18.52');
      expect(q['lon'], '73.86');
    });

    test('network errors become PlaceSearchException', () async {
      final search = PhotonPlaceSearch(
        Dio(BaseOptions(baseUrl: 'https://photon.test'))..httpClientAdapter = FakeHttpAdapter(),
      );
      await expectLater(search.search('x y z'), throwsA(isA<PlaceSearchException>()));
    });
  });

  group('DestinationPickerScreen', () {
    late FakePlaces places;
    late FakeHere here;

    /// Opens the picker from a button and returns a getter for what it popped.
    Future<Destination? Function()> open(WidgetTester tester, FakePerms perms) async {
      Destination? result;
      places = FakePlaces();
      here = FakeHere();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mapTilesEnabledProvider.overrideWithValue(false),
            placeSearchProvider.overrideWithValue(places),
            currentLocationProvider.overrideWithValue(here),
            permissionsServiceProvider.overrideWithValue(perms),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      result = await Navigator.of(context)
                          .push<Destination>(MaterialPageRoute(builder: (_) => const DestinationPickerScreen()));
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return () => result;
    }

    testWidgets('typing searches after a pause; choosing a place fills the name and returns its position', (
      tester,
    ) async {
      final result = await open(tester, FakePerms(PermState.granted));
      expect(find.byKey(const ValueKey('me')), findsOneWidget, reason: 'blue dot when location is allowed');

      await tester.enterText(find.byKey(const Key('pickerSearch')), 'Lo');
      await tester.pump(const Duration(seconds: 1));
      expect(places.queries, isEmpty, reason: 'needs 3 letters');

      await tester.enterText(find.byKey(const Key('pickerSearch')), 'Lona');
      await tester.enterText(find.byKey(const Key('pickerSearch')), 'Lonavala');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(places.queries, ['Lonavala'], reason: 'one request after the typing pause');
      expect(places.lastNear, const GeoPoint(18.52, 73.85), reason: 'ranked near me');
      expect(find.text('Station · Maharashtra, India'), findsOneWidget);

      await tester.tap(find.text('Station · Maharashtra, India'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byKey(const Key('pickerName'))).controller!.text, 'Lonavala');

      await tester.tap(find.byKey(const Key('pickerUse')));
      await tester.pumpAndSettle();
      final d = result();
      expect(d?.name, 'Lonavala');
      expect(d?.lat, closeTo(18.750, 1e-6));
      expect(d?.lng, closeTo(73.407, 1e-6));
    });

    testWidgets('without permission it does not ask on open; the my-location button asks', (tester) async {
      final perms = FakePerms(PermState.denied);
      await open(tester, perms);
      expect(perms.requested, isEmpty);
      expect(here.calls, 0);
      expect(find.byKey(const ValueKey('me')), findsNothing);

      await tester.tap(find.byKey(const Key('pickerMyLocation')));
      await tester.pumpAndSettle();
      expect(perms.requested, [AppPermission.location]);
      expect(find.byKey(const ValueKey('me')), findsOneWidget);
    });

    testWidgets('a failed search says so', (tester) async {
      await open(tester, FakePerms(PermState.granted));
      places.fail = true;
      await tester.enterText(find.byKey(const Key('pickerSearch')), 'Lonavala');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.text('Search failed. Check your internet and try again.'), findsOneWidget);
    });
  });
}
