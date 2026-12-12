import 'package:convoyapp/core/utils/geo.dart';
import 'package:convoyapp/data/ws/live_socket.dart';
import 'package:convoyapp/domain/entities/live.dart';
import 'package:convoyapp/domain/entities/user.dart';
import 'package:convoyapp/features/live_map/connection_chip.dart';
import 'package:convoyapp/features/live_map/member_sheet.dart';
import 'package:convoyapp/features/live_map/member_view.dart';
import 'package:convoyapp/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

void main() {
  final now = DateTime.utc(2026, 12, 6, 12);
  final members = [
    const LiveMember(
        userId: 'me', name: 'Aarav', status: PresenceStatus.online, position: GeoPoint(18.50, 73.80), batteryPercent: 76),
    LiveMember(
      userId: 'rahul',
      name: 'Rahul',
      vehicleType: VehicleType.bike,
      status: PresenceStatus.online,
      position: const GeoPoint(18.52, 73.80),
      speed: 20,
      batteryPercent: 12,
      speaking: true,
      lastUpdate: now,
    ),
    LiveMember(
      userId: 'meera',
      name: 'Meera',
      status: PresenceStatus.stale,
      position: const GeoPoint(18.55, 73.80),
      lastUpdate: now.subtract(const Duration(minutes: 2)),
    ),
  ];

  testWidgets('rider rows show distance, speed, battery, speaking and last seen', (tester) async {
    MemberView? tapped;
    await tester.pumpWidget(_app(MemberSheetContent(
      members: MemberView.build(members, 'me'),
      scrollController: ScrollController(),
      now: now,
      onTapMember: (v) => tapped = v,
    )));

    expect(find.text('3 riders'), findsOneWidget);
    expect(find.text('Aarav (You)'), findsOneWidget);
    expect(find.text('2.2 km away · 72 km/h · Online'), findsOneWidget);
    expect(find.text('5.6 km away · Last seen 2 min ago'), findsOneWidget);
    expect(find.text('12%'), findsOneWidget);
    expect(find.byIcon(Icons.battery_alert), findsOneWidget);
    expect(find.text('Rahul'), findsWidgets); // row title + "speaking now" header
    expect(find.byIcon(Icons.record_voice_over), findsOneWidget);

    await tester.tap(find.byKey(const Key('member-meera')));
    expect(tapped?.member.userId, 'meera');
  });

  testWidgets('connection chip states', (tester) async {
    for (final (state, label) in [
      (LiveLinkState.connected, 'Connected'),
      (LiveLinkState.reconnecting, 'Reconnecting'),
      (LiveLinkState.offline, 'Offline'),
      (LiveLinkState.closed, 'Disconnected'),
    ]) {
      await tester.pumpWidget(_app(ConnectionChip(link: LiveLinkStatus(state))));
      expect(find.text(label), findsOneWidget, reason: state.name);
    }
  });
}
