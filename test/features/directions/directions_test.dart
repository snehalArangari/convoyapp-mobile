import 'package:convoyapp/core/utils/geo.dart';
import 'package:convoyapp/features/directions/directions_banner.dart';
import 'package:convoyapp/features/directions/directions_controller.dart';
import 'package:convoyapp/features/directions/directions_text.dart';
import 'package:convoyapp/features/directions/route_guide.dart';
import 'package:convoyapp/features/directions/route_models.dart';
import 'package:convoyapp/features/directions/route_service.dart';
import 'package:convoyapp/l10n/app_localizations.dart';
import 'package:convoyapp/l10n/app_localizations_en.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_http.dart';

// A -> B -> C east along latitude 18.5 (2 x ~1054 m), then left (north) C -> D (~1112 m).
const a = GeoPoint(18.5, 73.80);
const b = GeoPoint(18.5, 73.81);
const c = GeoPoint(18.5, 73.82);
const d = GeoPoint(18.51, 73.82);

Map<String, dynamic> osrmStep(
  String type,
  GeoPoint at,
  double distance, {
  String? modifier,
  String name = '',
  String? ref,
  int? exit,
}) => {
  'distance': distance,
  'duration': distance / 10,
  'name': name,
  'ref': ?ref,
  'maneuver': {
    'type': type,
    'modifier': ?modifier,
    'location': [at.lng, at.lat],
    'exit': ?exit,
  },
};

Map<String, dynamic> osrmResponse({List<Map<String, dynamic>>? steps}) => {
  'code': 'Ok',
  'routes': [
    {
      'distance': 3221.0,
      'duration': 322.1,
      'geometry': {
        'type': 'LineString',
        'coordinates': [
          for (final p in [a, b, c, d]) [p.lng, p.lat],
        ],
      },
      'legs': [
        {
          'steps':
              steps ??
              [
                osrmStep('depart', a, 2109, modifier: 'straight', name: 'FC Road'),
                osrmStep('turn', c, 1112, modifier: 'left', name: '', ref: 'SH 27'),
                osrmStep('arrive', d, 0),
              ],
        },
      ],
    },
  ],
};

TripRoute sampleRoute() => TripRoute.fromOsrm(osrmResponse());

void main() {
  final l10n = AppLocalizationsEn();

  group('TripRoute.fromOsrm', () {
    test('reads points as lat/lng, totals and steps', () {
      final r = sampleRoute();
      expect(r.points, [a, b, c, d]);
      expect(r.distanceMeters, 3221);
      expect(r.durationSeconds, 322.1);
      expect(r.steps.map((s) => s.kind), [ManeuverKind.depart, ManeuverKind.turn, ManeuverKind.arrive]);
      expect(r.steps[0].road, 'FC Road');
      expect(r.steps[1].road, 'SH 27', reason: 'falls back to the road number');
      expect(r.steps[1].direction, TurnDirection.left);
      expect(r.steps[2].road, isNull);
    });

    test('places each maneuver along the route', () {
      final starts = sampleRoute().stepStartMeters;
      expect(starts[0], 0);
      expect(starts[1], closeTo(2109, 5));
      expect(starts[2], closeTo(3221, 5));
    });

    test('maps roundabouts, u-turns, forks and unknown types', () {
      final r = TripRoute.fromOsrm(
        osrmResponse(
          steps: [
            osrmStep('roundabout', a, 10, modifier: 'right', exit: 2, name: 'Ring Rd'),
            osrmStep('continue', b, 10, modifier: 'uturn'),
            osrmStep('fork', b, 10, modifier: 'slight left'),
            osrmStep('new name', c, 10, modifier: 'straight', name: 'JM Road'),
            osrmStep('something new', c, 10),
          ],
        ),
      );
      expect(r.steps.map((s) => s.kind), [
        ManeuverKind.roundabout,
        ManeuverKind.uturn,
        ManeuverKind.fork,
        ManeuverKind.continueOn,
        ManeuverKind.continueOn,
      ]);
      expect(r.steps[0].exit, 2);
    });

    test('NoRoute and broken responses become RouteExceptions', () {
      expect(
        () => TripRoute.fromOsrm({'code': 'NoRoute', 'routes': <Object>[]}),
        throwsA(isA<RouteException>().having((e) => e.kind, 'kind', RouteErrorKind.noRoute)),
      );
      expect(
        () => TripRoute.fromOsrm({
          'code': 'Ok',
          'routes': [
            {'geometry': 'oops'},
          ],
        }),
        throwsA(isA<RouteException>().having((e) => e.kind, 'kind', RouteErrorKind.invalidResponse)),
      );
    });
  });

  group('progressFor', () {
    test('snaps a nearby position onto the route and finds the next turn', () {
      final r = sampleRoute();
      // halfway A -> B, about 22 m north of the road
      final p = r.progressFor(const GeoPoint(18.5002, 73.805));
      expect(p.segmentIndex, 0);
      expect(p.snapped.lat, closeTo(18.5, 1e-9));
      expect(p.offRouteMeters, closeTo(22, 1));
      expect(p.alongMeters, closeTo(527, 5));
      expect(p.nextStepIndex, 1);
      expect(p.toNextStepMeters, closeTo(2109 - 527, 5));
      expect(p.remainingMeters, closeTo(3221 - 527, 5));
      expect(p.remainingTime.inSeconds, closeTo(322.1 * (3221 - 527) / 3221, 2));
    });

    test('after the turn the next instruction is the arrival', () {
      final p = sampleRoute().progressFor(const GeoPoint(18.505, 73.82));
      expect(p.segmentIndex, 2);
      expect(p.nextStepIndex, 2);
      expect(p.toNextStepMeters, closeTo(556, 5));
      expect(p.offRouteMeters, lessThan(1));
    });
  });

  group('RouteGuide', () {
    final t0 = DateTime.utc(2026, 12, 9, 10);
    const near = GeoPoint(18.5, 73.805); // on the road
    const far = GeoPoint(18.502, 73.805); // ~220 m off it

    test('fetches at first, not again while waiting, retries 30 s after a failure', () {
      final g = RouteGuide();
      expect(g.update(near, d, t0).fetch, isTrue);
      g.markAttempt(t0);
      expect(g.update(near, d, t0.add(const Duration(seconds: 5))).fetch, isFalse);
      g.markFailed();
      expect(g.update(near, d, t0.add(const Duration(seconds: 25))).fetch, isFalse);
      expect(g.update(near, d, t0.add(const Duration(seconds: 31))).fetch, isTrue);
      g.allowRetryNow();
      expect(g.update(near, d, t0.add(const Duration(seconds: 32))).fetch, isTrue);
    });

    test('on the route: progress, no fetch; off it twice in a row: reroute (rate limited)', () {
      final g = RouteGuide()
        ..markAttempt(t0)
        ..setRoute(sampleRoute(), d);
      final onRoute = g.update(near, d, t0.add(const Duration(seconds: 30)));
      expect(onRoute.progress, isNotNull);
      expect(onRoute.fetch, isFalse);
      expect(
        g.update(far, d, t0.add(const Duration(seconds: 31))).fetch,
        isFalse,
        reason: 'one reading may be GPS noise',
      );
      final second = g.update(far, d, t0.add(const Duration(seconds: 32)));
      expect(second.offRoute, isTrue);
      expect(second.fetch, isTrue);
      g.markAttempt(t0.add(const Duration(seconds: 32)));
      expect(g.update(far, d, t0.add(const Duration(seconds: 40))).fetch, isFalse, reason: 'at most every 20 s');
    });

    test('a new destination drops the route and fetches at once', () {
      final g = RouteGuide()
        ..markAttempt(t0)
        ..setRoute(sampleRoute(), d);
      final u = g.update(near, const GeoPoint(18.6, 73.9), t0.add(const Duration(seconds: 1)));
      expect(g.route, isNull);
      expect(u.fetch, isTrue);
    });

    test('arrival is sticky until the destination changes', () {
      final g = RouteGuide()..setRoute(sampleRoute(), d);
      expect(g.update(const GeoPoint(18.5099, 73.82), d, t0).arrived, isTrue);
      // GPS jumps 300 m away: still arrived, no rerouting
      final jitter = g.update(const GeoPoint(18.507, 73.82), d, t0.add(const Duration(minutes: 1)));
      expect(jitter.arrived, isTrue);
      expect(jitter.fetch, isFalse);
    });
  });

  group('instructionText', () {
    RouteStep step(ManeuverKind kind, {TurnDirection? dir, String? road, int? exit}) =>
        RouteStep(kind: kind, location: a, distanceMeters: 0, direction: dir, road: road, exit: exit);

    test('reads like a navigation app', () {
      String text(RouteStep s) => instructionText(l10n, s, destinationName: 'Lonavala');
      expect(text(step(ManeuverKind.turn, dir: TurnDirection.left, road: 'MG Road')), 'Turn left onto MG Road');
      expect(text(step(ManeuverKind.turn, dir: TurnDirection.slightRight)), 'Turn slightly right');
      expect(text(step(ManeuverKind.turn, dir: TurnDirection.straight, road: 'NH 48')), 'Continue on NH 48');
      expect(
        text(step(ManeuverKind.roundabout, exit: 2, road: 'Ring Rd')),
        'At the roundabout, take exit 2 onto Ring Rd',
      );
      expect(text(step(ManeuverKind.fork, dir: TurnDirection.slightLeft)), 'Keep left');
      expect(text(step(ManeuverKind.uturn)), 'Make a U-turn');
      expect(text(step(ManeuverKind.rampOff, road: 'Pune')), 'Take the exit to Pune');
      expect(text(step(ManeuverKind.depart, road: 'FC Road')), 'Start on FC Road');
      expect(text(step(ManeuverKind.arrive)), 'Arrive at Lonavala');
    });

    test('icons follow the direction', () {
      expect(maneuverIcon(step(ManeuverKind.turn, dir: TurnDirection.left)), Icons.turn_left);
      expect(maneuverIcon(step(ManeuverKind.turn, dir: TurnDirection.sharpRight)), Icons.turn_sharp_right);
      expect(maneuverIcon(step(ManeuverKind.arrive)), Icons.flag);
    });
  });

  group('OsrmRouteService', () {
    OsrmRouteService service(FakeHttpAdapter http) =>
        OsrmRouteService(Dio(BaseOptions(baseUrl: 'https://osrm.test'))..httpClientAdapter = http);

    test('asks for a driving route lng,lat;lng,lat with steps and full geometry', () async {
      final http = FakeHttpAdapter()
        ..on(
          'GET',
          '/route/v1/driving/73.800000,18.500000;73.820000,18.510000',
          (_) async => FakeResponse(200, osrmResponse()),
        );
      final r = await service(http).route(a, d);
      expect(r.steps, hasLength(3));
      final q = http.requests.single.queryParameters;
      expect(q['steps'], 'true');
      expect(q['geometries'], 'geojson');
      expect(q['overview'], 'full');
    });

    test('HTTP 400 NoRoute -> noRoute; anything else -> network', () async {
      final http = FakeHttpAdapter()
        ..on(
          'GET',
          '/route/v1/driving/73.800000,18.500000;73.820000,18.510000',
          (_) async => const FakeResponse(400, {'code': 'NoRoute', 'message': 'Impossible route'}),
        );
      await expectLater(
        service(http).route(a, d),
        throwsA(isA<RouteException>().having((e) => e.kind, 'kind', RouteErrorKind.noRoute)),
      );
      await expectLater(
        service(FakeHttpAdapter()).route(a, d),
        throwsA(isA<RouteException>().having((e) => e.kind, 'kind', RouteErrorKind.network)),
      );
    });
  });

  group('DirectionsBanner', () {
    Widget host(DirectionsState state, {VoidCallback? onRetry, VoidCallback? onSteps}) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: DirectionsBanner(
          state: state,
          destinationName: 'Lonavala',
          now: DateTime(2026, 12, 9, 15),
          onRetry: onRetry ?? () {},
          onShowSteps: onSteps ?? () {},
        ),
      ),
    );

    testWidgets('shows the next turn, its distance and what is left', (tester) async {
      final route = sampleRoute();
      var opened = 0;
      await tester.pumpWidget(
        host(
          DirectionsState(
            status: DirectionsStatus.ready,
            route: route,
            progress: route.progressFor(const GeoPoint(18.5, 73.805)),
          ),
          onSteps: () => opened++,
        ),
      );
      expect(find.text('Turn left onto SH 27'), findsOneWidget);
      expect(find.text('1.6 km'), findsOneWidget);
      expect(find.textContaining('2.7 km · 4 min · arrive 15:04'), findsOneWidget);
      expect(find.byIcon(Icons.turn_left), findsOneWidget);
      await tester.tap(find.byKey(const Key('directionsBanner')));
      expect(opened, 1);
    });

    testWidgets('failure offers Retry; arrival says so', (tester) async {
      var retried = 0;
      await tester.pumpWidget(
        host(
          const DirectionsState(status: DirectionsStatus.failed, error: RouteErrorKind.network),
          onRetry: () => retried++,
        ),
      );
      await tester.tap(find.byKey(const Key('directionsRetry')));
      expect(retried, 1);

      await tester.pumpWidget(host(const DirectionsState(status: DirectionsStatus.arrived)));
      expect(find.text('You have arrived at Lonavala'), findsOneWidget);
    });
  });
}
