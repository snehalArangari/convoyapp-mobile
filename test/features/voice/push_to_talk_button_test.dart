import 'package:convoyapp/features/voice/push_to_talk_button.dart';
import 'package:convoyapp/features/voice/voice_controller.dart';
import 'package:convoyapp/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late List<String> calls;

  setUp(() => calls = []);

  Future<void> pump(WidgetTester tester, VoicePhase phase, {bool toggle = false, String? busy}) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Center(
          child: PushToTalkButton(
            phase: phase,
            toggleMode: toggle,
            floorBusyName: busy,
            onStart: () => calls.add('start'),
            onStop: () => calls.add('stop'),
            onRetry: () => calls.add('retry'),
            onAllowMicrophone: () => calls.add('allowMic'),
          ),
        ),
      ),
    ));
  }

  String label(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('pttLabel'))).data!;

  testWidgets('a quick brush (< 150 ms) does not start talking', (tester) async {
    await pump(tester, VoicePhase.ready);
    expect(label(tester), 'Hold to talk');

    final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('pttButton'))));
    await tester.pump(const Duration(milliseconds: 100));
    await g.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls, isEmpty);
  });

  testWidgets('hold >= 150 ms talks, release stops', (tester) async {
    await pump(tester, VoicePhase.ready);

    final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('pttButton'))));
    await tester.pump(const Duration(milliseconds: 160));
    expect(calls, ['start']);
    await tester.pump(const Duration(seconds: 3)); // keeps talking while held
    expect(calls, ['start']);
    await g.up();
    await tester.pump();
    expect(calls, ['start', 'stop']);
  });

  testWidgets('toggle mode: tap to start, tap to stop', (tester) async {
    await pump(tester, VoicePhase.ready, toggle: true);
    expect(label(tester), 'Tap to talk');
    await tester.tap(find.byKey(const Key('pttButton')));
    await tester.pump();
    expect(calls, ['start']);

    await pump(tester, VoicePhase.talking, toggle: true);
    expect(label(tester), 'Tap to stop');
    await tester.tap(find.byKey(const Key('pttButton')));
    await tester.pump();
    expect(calls, ['start', 'stop']);
  });

  testWidgets('muted by the owner: shows why and cannot talk', (tester) async {
    await pump(tester, VoicePhase.mutedByOwner);
    expect(label(tester), 'Muted by the trip owner');
    final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('pttButton'))));
    await tester.pump(const Duration(milliseconds: 500));
    await g.up();
    await tester.pump();
    expect(calls, isEmpty);
  });

  testWidgets('voice unavailable: tap retries', (tester) async {
    await pump(tester, VoicePhase.unavailable);
    expect(label(tester), 'Voice unavailable · Retry');
    await tester.tap(find.byKey(const Key('pttButton')));
    expect(calls, ['retry']);
  });

  testWidgets('no microphone permission: tap asks for it', (tester) async {
    await pump(tester, VoicePhase.needsPermission);
    expect(label(tester), 'Allow microphone to talk');
    await tester.tap(find.byKey(const Key('pttButton')));
    expect(calls, ['allowMic']);
  });

  testWidgets('connecting, floor busy and accessible label', (tester) async {
    await pump(tester, VoicePhase.connecting);
    expect(label(tester), 'Connecting voice…');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await pump(tester, VoicePhase.ready, busy: 'Rahul');
    expect(label(tester), 'Rahul is talking');
    expect(find.bySemanticsLabel(RegExp('^Push to talk')), findsOneWidget);
  });
}
