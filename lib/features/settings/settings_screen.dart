import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/member_avatar.dart';
import '../../domain/entities/user.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../auth/auth_controller.dart';
import '../auth/profile_setup_screen.dart';
import '../tracking/permissions_service.dart';
import 'settings_providers.dart';

/// Profile, ride preferences, permission status with fix buttons, battery help, logout.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> with WidgetsBindingObserver {
  PermissionsSnapshot? _perms;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh()); // back from Android settings
    }
  }

  Future<void> _refresh() async {
    final p = await ref.read(permissionsServiceProvider).check();
    if (mounted) {
      setState(() => _perms = p);
    }
  }

  Future<void> _fix(AppPermission? permission) async {
    final service = ref.read(permissionsServiceProvider);
    if (permission == null) {
      await service.openLocationSettings(); // GPS
    } else if (_perms?.of(permission) == PermState.permanentlyDenied) {
      await service.openAppSettings();
    } else {
      await service.request(permission);
    }
    await _refresh();
  }

  Future<void> _logout() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmAction(context,
        title: l10n.settingsLogoutConfirmTitle,
        body: l10n.settingsLogoutConfirmBody,
        confirmLabel: l10n.settingsLogout,
        destructive: true);
    if (ok) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).user;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final config = ref.watch(appConfigProvider);
    final perms = _perms;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSizes.gapS),
        children: [
          _Header(l10n.settingsProfile),
          ListTile(
            minVerticalPadding: 12,
            leading: MemberAvatar(name: user?.name, colorHex: user?.avatarColor, vehicleType: user?.vehicleType),
            title: Text(user?.name ?? '', style: theme.textTheme.titleLarge),
            subtitle: Text([
              user?.phone ?? '',
              if (user?.vehicleLabel != null) user!.vehicleLabel!,
              if (user?.vehicleType != null) (user!.vehicleType == VehicleType.car ? l10n.profileCar : l10n.profileBike),
            ].join(' · ')),
          ),
          ListTile(
            leading: const Icon(Icons.edit),
            title: Text(l10n.settingsEditProfile),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (ctx) => ProfileSetupScreen(title: l10n.settingsEditProfileTitle, onSaved: () => Navigator.of(ctx).pop()),
            )),
          ),
          const Divider(),
          _Header(l10n.settingsRide),
          SwitchListTile(
            key: const Key('keepAwakeSwitch'),
            secondary: const Icon(Icons.light_mode),
            title: Text(l10n.settingsKeepAwake),
            subtitle: Text(l10n.settingsKeepAwakeHint),
            value: settings.keepScreenAwake,
            onChanged: (v) => controller.setKeepScreenAwake(enabled: v),
          ),
          SwitchListTile(
            key: const Key('toggleTalkSwitch'),
            secondary: const Icon(Icons.touch_app),
            title: Text(l10n.settingsToggleTalk),
            subtitle: Text(l10n.settingsToggleTalkHint),
            value: settings.toggleTalk,
            onChanged: (v) => controller.setToggleTalk(enabled: v),
          ),
          const Divider(),
          _Header(l10n.settingsPermissions),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.gapM),
            child: Text(l10n.settingsPermissionsHint, style: theme.textTheme.bodyMedium),
          ),
          if (perms == null)
            const Padding(padding: EdgeInsets.all(AppSizes.gapM), child: Center(child: CircularProgressIndicator()))
          else ...[
            _PermissionRow(Icons.location_on, l10n.permLocation, perms.of(AppPermission.location), () => _fix(AppPermission.location)),
            _PermissionRow(Icons.lock_clock, l10n.permBackground, perms.of(AppPermission.backgroundLocation),
                () => _fix(AppPermission.backgroundLocation)),
            _PermissionRow(Icons.gps_fixed, l10n.permGps, perms.gpsEnabled ? PermState.granted : PermState.denied, () => _fix(null)),
            _PermissionRow(Icons.notifications_active, l10n.permNotifications, perms.of(AppPermission.notifications),
                () => _fix(AppPermission.notifications)),
            _PermissionRow(Icons.mic, l10n.permMicrophone, perms.of(AppPermission.microphone), () => _fix(AppPermission.microphone)),
            _PermissionRow(Icons.bluetooth_audio, l10n.permBluetooth, perms.of(AppPermission.bluetooth),
                () => _fix(AppPermission.bluetooth)),
            _PermissionRow(Icons.battery_charging_full, l10n.permBattery, perms.of(AppPermission.batteryUnrestricted),
                () => _fix(AppPermission.batteryUnrestricted)),
          ],
          ListTile(
            key: const Key('batteryHelpTile'),
            leading: const Icon(Icons.battery_saver),
            title: Text(l10n.settingsBatteryHelp),
            subtitle: Text(l10n.settingsBatteryHelpHint),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.batteryHelp),
          ),
          const Divider(),
          _Header(l10n.settingsAbout),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.appTitle),
            subtitle: Text(config.mockMode ? l10n.settingsMockMode : config.apiBaseUrl.host),
          ),
          const SizedBox(height: AppSizes.gapM),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.gapM),
            child: OutlinedButton.icon(
              key: const Key('logoutButton'),
              onPressed: _logout,
              icon: Icon(Icons.logout, color: theme.colorScheme.error),
              label: Text(l10n.settingsLogout, style: TextStyle(color: theme.colorScheme.error)),
            ),
          ),
          const SizedBox(height: AppSizes.gapXl),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSizes.gapM, AppSizes.gapM, AppSizes.gapM, AppSizes.gapXs),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow(this.icon, this.label, this.state, this.onFix);

  final IconData icon;
  final String label;
  final PermState state;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final granted = state == PermState.granted;
    final status = switch (state) {
      PermState.granted => l10n.permGranted,
      PermState.denied => l10n.permDenied,
      PermState.permanentlyDenied => l10n.permBlocked,
    };
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(status,
          style: TextStyle(color: granted ? Colors.green.shade700 : Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600)),
      trailing: granted
          ? Icon(Icons.check_circle, color: Colors.green.shade600, semanticLabel: status)
          : FilledButton.tonal(onPressed: onFix, child: Text(l10n.permFix)),
    );
  }
}
