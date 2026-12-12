import 'package:convoyapp/core/config/app_config.dart';
import 'package:convoyapp/core/network/api_exception.dart';
import 'package:convoyapp/core/network/network_providers.dart';
import 'package:convoyapp/data/api/auth_api.dart';
import 'package:convoyapp/data/storage/token_store.dart';
import 'package:convoyapp/domain/entities/auth_tokens.dart';
import 'package:convoyapp/domain/entities/user.dart';
import 'package:convoyapp/features/auth/login_flow.dart';
import 'package:convoyapp/features/auth/otp_screen.dart';
import 'package:convoyapp/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../support/fake_http.dart';

class MockAuthApi extends Mock implements AuthApi {}

void main() {
  const phone = '+919876543210';
  late MockAuthApi api;

  setUp(() => api = MockAuthApi());

  Future<ProviderContainer> pumpOtp(WidgetTester tester) async {
    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(AppConfig.from(api: 'https://api.test')),
      tokenStoreProvider.overrideWithValue(InMemoryTokenStore()),
      authApiProvider.overrideWithValue(api),
    ]);
    addTearDown(container.dispose);
    container.read(pendingLoginProvider.notifier).set(PendingLogin(phone: phone, codeSentAt: DateTime.now()));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OtpScreen(),
      ),
    ));
    await tester.pump();
    return container;
  }

  Future<void> typeCode(WidgetTester tester, String code) async {
    await tester.enterText(find.byKey(const Key('otpField')), code);
    await tester.pump();
  }

  testWidgets('shows the number, six boxes and a locked resend button', (tester) async {
    await pumpOtp(tester);

    expect(find.text('Sent to +91 98765 43210'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'Digit \d of 6')), findsNWidgets(6));
    expect(find.text('Resend code in 30s'), findsOneWidget);
    final resend = tester.widget<OutlinedButton>(find.byKey(const Key('resendButton')));
    expect(resend.onPressed, isNull);
  });

  testWidgets('resend unlocks after 30 seconds and requests a new code', (tester) async {
    when(() => api.requestOtp(phone)).thenAnswer((_) async => const Duration(minutes: 5));
    await pumpOtp(tester);

    await tester.pump(const Duration(seconds: 29));
    expect(find.text('Resend code in 1s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Resend code'), findsOneWidget);

    await tester.tap(find.byKey(const Key('resendButton')));
    await tester.pump();
    verify(() => api.requestOtp(phone)).called(1);
    expect(find.text('Resend code in 30s'), findsOneWidget); // cooldown restarted
    await tester.pump(const Duration(seconds: 31)); // let the timer finish
  });

  testWidgets('the sixth digit submits automatically', (tester) async {
    when(() => api.verifyOtp(phone, '123456')).thenAnswer((_) async => AuthResult(
          tokens: AuthTokens(accessToken: fakeJwt(), refreshToken: 'r'),
          user: User.fromJson(userJson()),
          isNewUser: false,
        ));
    final container = await pumpOtp(tester);

    await typeCode(tester, '12345');
    verifyNever(() => api.verifyOtp(any(), any()));
    await typeCode(tester, '123456');
    await tester.pump();

    verify(() => api.verifyOtp(phone, '123456')).called(1);
    expect(container.read(pendingLoginProvider), isNull);
    await tester.pump(const Duration(seconds: 31));
  });

  testWidgets('wrong code shows remaining attempts and clears the boxes', (tester) async {
    when(() => api.verifyOtp(phone, '000000')).thenThrow(const ApiException(
      kind: ApiErrorKind.unauthorized,
      code: 'INVALID_OTP',
      statusCode: 401,
      details: {'remainingAttempts': 4},
    ));
    await pumpOtp(tester);

    await typeCode(tester, '000000');
    await tester.pump();

    expect(find.text('That code is not correct. 4 attempts left.'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('otpField'))).controller!.text, isEmpty);
    await tester.pump(const Duration(seconds: 31));
  });

  testWidgets('blocked after too many attempts: message and input locked', (tester) async {
    when(() => api.verifyOtp(phone, '999999')).thenThrow(const ApiException(
      kind: ApiErrorKind.rateLimited,
      code: 'OTP_BLOCKED',
      statusCode: 429,
      details: {'retryAfterSeconds': 600},
    ));
    await pumpOtp(tester);

    await typeCode(tester, '999999');
    await tester.pump();

    expect(find.text('Too many wrong codes. Try again in 10 min.'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('otpField'))).enabled, isFalse);
    expect(tester.widget<FilledButton>(find.byKey(const Key('verifyButton'))).onPressed, isNull);
    await tester.pump(const Duration(seconds: 31));
  });
}
