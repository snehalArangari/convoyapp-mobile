import 'package:convoyapp/core/config/app_config.dart';
import 'package:convoyapp/core/network/network_providers.dart';
import 'package:convoyapp/data/storage/token_store.dart';
import 'package:convoyapp/domain/entities/auth_tokens.dart';
import 'package:convoyapp/domain/entities/user.dart';
import 'package:convoyapp/features/settings/battery_help_screen.dart';
import 'package:convoyapp/features/settings/settings_providers.dart';
import 'package:convoyapp/features/settings/settings_screen.dart';
import 'package:convoyapp/features/tracking/permissions_service.dart';
import 'package:convoyapp/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_http.dart';

class RecordingPermissions implements PermissionsService {
  final Map<AppPermission, PermState> states = {
    for (final p in AppPermission.values) p: PermState.granted,
  };
  final List<String> calls = [];

  @override
  Future<PermissionsSnapshot> check() async => PermissionsSnapshot(states: Map.of(states), gpsEnabled: true);

  @override
  Future<PermState> request(AppPermission p) async {
    calls.add('request ${p.name}');
    return states[p] = PermState.granted;
  }

  @override
  Future<void> openAppSettings() async => calls.add('appSettings');

  @override
  Future<void> openLocationSettings() async => calls.add('locationSettings');
}

void main() {
  test('settings start from the stored values and persist every change', () async {
    final store = InMemorySettingsStore();
    final c = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(store),
      initialSettingsProvider.overrideWithValue(const AppSettings(keepScreenAwake: false)),
    ]);
    addTearDown(c.dispose);

    expect(c.read(keepScreenAwakeProvider), isFalse);
    expect(c.read(toggleTalkModeProvider), isFalse);

    c.read(settingsProvider.notifier).setToggleTalk(enabled: true);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(toggleTalkModeProvider), isTrue);
    expect(store.saved.toggleTalk, isTrue);
    expect(store.saved.keepScreenAwake, isFalse);
  });

  group('screens', () {
    late RecordingPermissions perms;
    late InMemorySettingsStore store;
    late ProviderContainer container;

    setUp(() {
      perms = RecordingPermissions();
      store = InMemorySettingsStore();
      container = ProviderContainer(retry: (_, _) => null, overrides: [
        appConfigProvider.overrideWithValue(AppConfig.from(api: 'https://api.test')),
        tokenStoreProvider.overrideWithValue(InMemoryTokenStore(
          tokens: AuthTokens(accessToken: fakeJwt(), refreshToken: 'r'),
          user: User.fromJson(userJson()),
        )),
        httpAdapterProvider.overrideWithValue(FakeHttpAdapter()),
        permissionsServiceProvider.overrideWithValue(perms),
        settingsStoreProvider.overrideWithValue(store),
      ]);
      addTearDown(container.dispose);
    });

    Future<void> pump(WidgetTester tester, Widget screen) async {
      // a tall phone so every settings row is built
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: screen,
        ),
      ));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('ride switches change and persist the settings', (tester) async {
      await pump(tester, const SettingsScreen());

      await tester.tap(find.byKey(const Key('toggleTalkSwitch')));
      await tester.pump();
      expect(container.read(toggleTalkModeProvider), isTrue);
      expect(store.saved.toggleTalk, isTrue);

      await tester.tap(find.byKey(const Key('keepAwakeSwitch')));
      await tester.pump();
      expect(container.read(keepScreenAwakeProvider), isFalse);
    });

    testWidgets('permissions that are not granted get a Fix button; blocked ones open App settings', (tester) async {
      perms.states[AppPermission.microphone] = PermState.denied;
      perms.states[AppPermission.backgroundLocation] = PermState.permanentlyDenied;
      await pump(tester, const SettingsScreen());

      expect(find.text('Not allowed'), findsOneWidget);
      expect(find.text('Blocked: open settings'), findsOneWidget);
      final fixes = find.widgetWithText(FilledButton, 'Fix');
      expect(fixes, findsNWidgets(2));

      Finder fixIn(String row) => find.descendant(of: find.widgetWithText(ListTile, row), matching: find.byType(FilledButton));
      await tester.tap(fixIn('Location all the time')); // blocked -> App settings
      await tester.pump();
      await tester.tap(fixIn('Microphone')); // denied -> system prompt
      await tester.pump();
      expect(perms.calls, ['appSettings', 'request microphone']);
    });

    testWidgets('battery help: Vivo first, steps expand, Allow asks for unrestricted battery', (tester) async {
      perms.states[AppPermission.batteryUnrestricted] = PermState.denied;
      await pump(tester, const BatteryHelpScreen());

      final brandTitles = tester.widgetList<ExpansionTile>(find.byType(ExpansionTile)).map((t) => (t.title as Text).data);
      expect(brandTitles.first, 'Vivo / iQOO');

      await tester.tap(find.text('Vivo / iQOO'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Background power consumption management'), findsOneWidget);

      await tester.tap(find.byKey(const Key('batteryAllowButton')));
      await tester.pump();
      expect(perms.calls, ['request batteryUnrestricted']);
    });
  });
}
