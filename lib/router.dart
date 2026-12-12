import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'domain/entities/trip.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/otp_screen.dart';
import 'features/auth/phone_screen.dart';
import 'features/auth/profile_setup_screen.dart';
import 'features/home/home_screen.dart';
import 'features/live_map/live_map_screen.dart';
import 'features/settings/battery_help_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/splash/splash_screen.dart';
import 'features/trip/create_trip_screen.dart';
import 'features/trip/destination_picker_screen.dart';
import 'features/trip/join_trip_screen.dart';
import 'features/trip/trip_details_screen.dart';

/// Route paths.
abstract final class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const otp = '/login/otp';
  static const profileSetup = '/profile/setup';
  static const home = '/home';
  static const createTrip = '/trips/create';
  static const joinTrip = '/trips/join';
  static const pickDestination = '/trips/pick-destination';
  static const tripDetails = '/trips/:tripId';
  static const liveMap = '/trips/:tripId/live';
  static const settings = '/settings';
  static const batteryHelp = '/settings/battery';

  static String tripDetailsOf(String tripId) => '/trips/$tripId';

  static String liveMapOf(String tripId) => '/trips/$tripId/live';
}

/// Pure redirect rules (unit-testable):
/// * unknown session        -> splash
/// * logged out             -> login (OTP screen allowed)
/// * logged in, no profile  -> profile setup
/// * logged in              -> never splash / login / profile setup
String? authRedirect(AuthState auth, String location) {
  final onSplash = location == AppRoutes.splash;
  final onLogin = location == AppRoutes.login || location == AppRoutes.otp;
  final onProfileSetup = location == AppRoutes.profileSetup;

  switch (auth.status) {
    case AuthStatus.unknown:
      return onSplash ? null : AppRoutes.splash;
    case AuthStatus.unauthenticated:
      return onLogin ? null : AppRoutes.login;
    case AuthStatus.authenticated:
      if (auth.needsProfile) {
        return onProfileSetup ? null : AppRoutes.profileSetup;
      }
      return onSplash || onLogin || onProfileSetup ? AppRoutes.home : null;
  }
}

/// Bridges Riverpod auth state changes to go_router's refreshListenable.
class _AuthRefresh extends ChangeNotifier {
  void notify() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh();
  ref.listen(authControllerProvider, (_, _) => refresh.notify());

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) => authRedirect(ref.read(authControllerProvider), state.matchedLocation),
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (context, state) => const SplashScreen()),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const PhoneScreen(),
        routes: [GoRoute(path: 'otp', builder: (context, state) => const OtpScreen())],
      ),
      GoRoute(path: AppRoutes.profileSetup, builder: (context, state) => const ProfileSetupScreen()),
      GoRoute(path: AppRoutes.home, builder: (context, state) => const HomeScreen()),
      // static /trips/* paths first, so they are not taken for a trip id
      GoRoute(path: AppRoutes.createTrip, builder: (context, state) => const CreateTripScreen()),
      GoRoute(path: AppRoutes.joinTrip, builder: (context, state) => const JoinTripScreen()),
      GoRoute(
        path: AppRoutes.pickDestination,
        builder: (context, state) => DestinationPickerScreen(initial: state.extra is Destination ? state.extra! as Destination : null),
      ),
      GoRoute(
        path: AppRoutes.tripDetails,
        builder: (context, state) => TripDetailsScreen(tripId: state.pathParameters['tripId']!),
        routes: [
          GoRoute(
            path: 'live',
            builder: (context, state) => LiveMapScreen(tripId: state.pathParameters['tripId']!),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'battery',
            builder: (context, state) => const BatteryHelpScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

