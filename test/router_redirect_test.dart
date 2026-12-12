import 'package:convoyapp/domain/entities/user.dart';
import 'package:convoyapp/features/auth/auth_controller.dart';
import 'package:convoyapp/router.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const complete = User(id: 'u', phone: '+919876543210', name: 'Aarav', vehicleType: VehicleType.bike);
  const incomplete = User(id: 'u', phone: '+919876543210');

  test('unknown session stays on / goes to splash', () {
    expect(authRedirect(const AuthState.unknown(), AppRoutes.splash), isNull);
    expect(authRedirect(const AuthState.unknown(), AppRoutes.home), AppRoutes.splash);
  });

  test('logged out users can only see login and OTP', () {
    const s = AuthState.unauthenticated();
    expect(authRedirect(s, AppRoutes.login), isNull);
    expect(authRedirect(s, AppRoutes.otp), isNull);
    expect(authRedirect(s, AppRoutes.home), AppRoutes.login);
    expect(authRedirect(s, AppRoutes.splash), AppRoutes.login);
  });

  test('profile setup is forced until the profile is complete', () {
    const s = AuthState.authenticated(incomplete);
    expect(authRedirect(s, AppRoutes.home), AppRoutes.profileSetup);
    expect(authRedirect(s, AppRoutes.profileSetup), isNull);
  });

  test('logged in users never see splash, login or setup', () {
    const s = AuthState.authenticated(complete);
    for (final p in [AppRoutes.splash, AppRoutes.login, AppRoutes.otp, AppRoutes.profileSetup]) {
      expect(authRedirect(s, p), AppRoutes.home, reason: p);
    }
    expect(authRedirect(s, AppRoutes.home), isNull);
    expect(authRedirect(s, '/trips/123/live'), isNull);
  });
}
