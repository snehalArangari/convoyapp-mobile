import 'package:convoyapp/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('app boots into the splash screen with localized strings', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ConvoyApp()));
    await tester.pump();

    expect(find.text('ConvoyApp'), findsOneWidget);
    expect(find.text('Ride together. Talk together.'), findsOneWidget);
  });
}
