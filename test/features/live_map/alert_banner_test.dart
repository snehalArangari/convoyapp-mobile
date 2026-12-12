import 'package:convoyapp/domain/entities/live.dart';
import 'package:convoyapp/features/live_map/alert_banner.dart';
import 'package:convoyapp/l10n/app_localizations.dart';
import 'package:convoyapp/l10n/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

LiveAlert alert(AlertType type, {String message = '', int? distance, int id = 1}) => LiveAlert(
    id: id, type: type, userId: 'rahul', message: message, distanceMeters: distance, receivedAt: DateTime.utc(2026));

void main() {
  final l10n = AppLocalizationsEn();

  group('alert sentences', () {
    test('left behind with distance', () {
      expect(alertText(l10n, alert(AlertType.leftBehind, distance: 2340), name: 'Rahul'), 'Rahul is 2.3 km behind');
      expect(alertText(l10n, alert(AlertType.leftBehind), name: 'Rahul'), 'Rahul is falling behind');
    });

    test('back on track and stopped', () {
      expect(alertText(l10n, alert(AlertType.backOnTrack), name: 'Rahul'), 'Rahul is back with the group');
      expect(alertText(l10n, alert(AlertType.stopped), name: 'Rahul'), 'Rahul has stopped while the group is moving');
    });

    test('low battery prefers the live value, falls back to the server text', () {
      expect(alertText(l10n, alert(AlertType.lowBattery, message: 'Battery at 12%'), name: 'Sana', batteryPercent: 11),
          "Sana's battery is low (11%)");
      expect(alertText(l10n, alert(AlertType.lowBattery, message: 'Battery at 12%'), name: 'Sana'), "Sana's battery is low (12%)");
      expect(alertText(l10n, alert(AlertType.lowBattery), name: 'Sana'), "Sana's battery is low");
    });

    test('unknown types still show the server message', () {
      expect(alertText(l10n, alert(AlertType.unknown, message: 'Fuel low'), name: 'Kabir'), 'Kabir: Fuel low');
    });
  });

  testWidgets('banner: tap focuses, close dismisses, dismisses itself after a while', (tester) async {
    final calls = <String>[];
    Future<void> pump(LiveAlert a) => tester.pumpWidget(MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AlertBanner(
              alert: a,
              text: 'Rahul is 2.3 km behind',
              autoDismiss: const Duration(seconds: 5),
              onDismiss: () => calls.add('dismiss'),
              onTap: () => calls.add('tap'),
            ),
          ),
        ));

    await pump(alert(AlertType.leftBehind, distance: 2340));
    expect(find.text('Rahul is 2.3 km behind'), findsOneWidget);
    await tester.tap(find.text('Rahul is 2.3 km behind'));
    expect(calls, ['tap']);
    await tester.tap(find.byTooltip('Dismiss'));
    expect(calls, ['tap', 'dismiss']);

    await tester.pump(const Duration(seconds: 5));
    expect(calls, ['tap', 'dismiss', 'dismiss']); // auto
  });
}
