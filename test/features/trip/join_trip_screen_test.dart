import 'package:convoyapp/core/network/api_exception.dart';
import 'package:convoyapp/data/api/trip_api.dart';
import 'package:convoyapp/domain/entities/trip.dart';
import 'package:convoyapp/features/trip/join_trip_screen.dart';
import 'package:convoyapp/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../support/trip_fixtures.dart';
import 'trip_history_test.dart' show MockTripApi;

void main() {
  late MockTripApi api;
  Trip? joined;

  setUp(() {
    api = MockTripApi();
    joined = null;
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [tripApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: JoinTripScreen(onJoined: (t) => joined = t),
        ),
      ),
    );
    await tester.pump();
  }

  Finder field() => find.byKey(const Key('joinCodeField'));

  String fieldText(WidgetTester tester) => tester.widget<TextField>(field()).controller!.text;

  bool joinEnabled(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byKey(const Key('joinButton'))).onPressed != null;

  testWidgets('uppercases input and enables Join only with 6 valid characters', (tester) async {
    await pump(tester);

    await tester.enterText(field(), 'k7mx2');
    await tester.pump();
    expect(fieldText(tester), 'K7MX2');
    expect(joinEnabled(tester), isFalse);

    await tester.enterText(field(), 'k7mx2q');
    await tester.pump();
    expect(fieldText(tester), 'K7MX2Q');
    expect(joinEnabled(tester), isTrue);
  });

  testWidgets('O, 0, I and 1 are refused with an explanation', (tester) async {
    await pump(tester);

    await tester.enterText(field(), 'K7MXO');
    await tester.pump();

    expect(fieldText(tester), 'K7MX');
    expect(find.text('Codes never contain O, 0, I or 1. Try a similar letter or number.'), findsOneWidget);
  });

  testWidgets('successful join hands the trip over', (tester) async {
    when(() => api.join('K7MX2Q')).thenAnswer((_) async => trip());
    await pump(tester);

    await tester.enterText(field(), 'K7MX2Q');
    await tester.pump();
    await tester.tap(find.byKey(const Key('joinButton')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(joined?.id, 't-1');
  });

  testWidgets('friendly messages for business errors', (tester) async {
    when(() => api.join('FULL22')).thenThrow(
      const ApiException(kind: ApiErrorKind.conflict, code: 'TRIP_FULL', statusCode: 409, details: {'maxMembers': 20}),
    );
    when(() => api.join('BUSY22'))
        .thenThrow(const ApiException(kind: ApiErrorKind.conflict, code: 'ALREADY_IN_ACTIVE_TRIP', statusCode: 409));
    when(() => api.join('NNNNNN'))
        .thenThrow(const ApiException(kind: ApiErrorKind.notFound, code: 'TRIP_NOT_FOUND', statusCode: 404));
    await pump(tester);

    Future<void> tryCode(String code) async {
      await tester.enterText(field(), code);
      await tester.pump();
      await tester.tap(find.byKey(const Key('joinButton')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tryCode('FULL22');
    expect(find.text('This trip is full (20 riders).'), findsOneWidget);
    await tryCode('BUSY22');
    expect(
      find.text('You are already in an active trip. Leave it before joining or creating another.'),
      findsOneWidget,
    );
    await tryCode('NNNNNN');
    expect(find.text('No trip found with this code. Check it and try again.'), findsOneWidget);
    expect(joined, isNull);
  });
}
