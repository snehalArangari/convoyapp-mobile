import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

enum AppPermission {
  /// Precise location while the app is in use (required to share location).
  location,

  /// "Allow all the time" (recommended: keeps sharing reliable if Android restarts the service in the background).
  backgroundLocation,

  /// Android 13+: needed to show the "sharing your location" notification.
  notifications,

  /// Push-to-talk (step 7).
  microphone,

  /// Android 12+: Bluetooth headsets (step 7).
  bluetooth,

  /// Exempt from battery optimisation ("Unrestricted"), so Android does not stop sharing in your pocket.
  batteryUnrestricted,
}

enum PermState {
  granted,
  denied,

  /// The user chose "Don't ask again": only App settings can change it.
  permanentlyDenied,
}

class PermissionsSnapshot {
  const PermissionsSnapshot({required this.states, required this.gpsEnabled});

  final Map<AppPermission, PermState> states;

  /// Location services (GPS) switched on in the quick settings.
  final bool gpsEnabled;

  PermState of(AppPermission p) => states[p] ?? PermState.denied;

  bool granted(AppPermission p) => of(p) == PermState.granted;

  /// Minimum to share location.
  bool get canTrack => granted(AppPermission.location) && gpsEnabled;
}

/// Platform permissions behind an interface (fakes in tests).
abstract interface class PermissionsService {
  Future<PermissionsSnapshot> check();

  Future<PermState> request(AppPermission permission);

  Future<void> openAppSettings();

  Future<void> openLocationSettings();
}

class DevicePermissions implements PermissionsService {
  const DevicePermissions();

  static Permission _map(AppPermission p) => switch (p) {
        AppPermission.location => Permission.locationWhenInUse,
        AppPermission.backgroundLocation => Permission.locationAlways,
        AppPermission.notifications => Permission.notification,
        AppPermission.microphone => Permission.microphone,
        AppPermission.bluetooth => Permission.bluetoothConnect,
        AppPermission.batteryUnrestricted => Permission.ignoreBatteryOptimizations,
      };

  static PermState _state(PermissionStatus s) => switch (s) {
        PermissionStatus.granted || PermissionStatus.limited || PermissionStatus.provisional => PermState.granted,
        PermissionStatus.permanentlyDenied || PermissionStatus.restricted => PermState.permanentlyDenied,
        PermissionStatus.denied => PermState.denied,
      };

  @override
  Future<PermissionsSnapshot> check() async {
    final states = <AppPermission, PermState>{};
    for (final p in AppPermission.values) {
      states[p] = _state(await _map(p).status);
    }
    return PermissionsSnapshot(states: states, gpsEnabled: await Geolocator.isLocationServiceEnabled());
  }

  @override
  Future<PermState> request(AppPermission permission) async {
    // Android only offers "Allow all the time" after "While using the app" was granted.
    if (permission == AppPermission.backgroundLocation && !await Permission.locationWhenInUse.isGranted) {
      return PermState.denied;
    }
    return _state(await _map(permission).request());
  }

  @override
  Future<void> openAppSettings() async => openAppSettingsPage();

  @override
  Future<void> openLocationSettings() async => Geolocator.openLocationSettings();
}

/// permission_handler's top-level function has the same name as our method.
Future<bool> openAppSettingsPage() => openAppSettings();

final permissionsServiceProvider = Provider<PermissionsService>((ref) => const DevicePermissions());
