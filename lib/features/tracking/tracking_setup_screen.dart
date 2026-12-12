import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_sizes.dart';
import '../../l10n/app_localizations.dart';
import 'permissions_service.dart';

/// Step-by-step rationale + permission requests, in the right order:
/// 1. location (required) -> 2. "Allow all the time" (recommended) -> 3. notifications -> 4. GPS on.
/// Re-checks when the user comes back from Android settings. Pops `true` when sharing can start.
class TrackingSetupScreen extends ConsumerStatefulWidget {
  const TrackingSetupScreen({super.key});

  @override
  ConsumerState<TrackingSetupScreen> createState() => _TrackingSetupScreenState();
}

class _TrackingSetupScreenState extends ConsumerState<TrackingSetupScreen> with WidgetsBindingObserver {
  PermissionsSnapshot? _snapshot;
  bool _busy = false;

  PermissionsService get _perms => ref.read(permissionsServiceProvider);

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
    final s = await _perms.check();
    if (mounted) {
      setState(() => _snapshot = s);
    }
  }

  Future<void> _request(AppPermission p) async {
    setState(() => _busy = true);
    try {
      final current = _snapshot?.of(p);
      if (current == PermState.permanentlyDenied) {
        await _perms.openAppSettings();
      } else {
        await _perms.request(p);
      }
      await _refresh();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final s = _snapshot;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.setupTitle)),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(AppSizes.gapM),
                children: [
                  Text(l10n.setupIntro, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: AppSizes.gapM),
                  _Step(
                    key: const Key('setup-location'),
                    icon: Icons.location_on,
                    title: l10n.setupLocationTitle,
                    body: l10n.setupLocationBody,
                    state: s.of(AppPermission.location),
                    onPressed: _busy ? null : () => _request(AppPermission.location),
                  ),
                  _Step(
                    key: const Key('setup-background'),
                    icon: Icons.lock_clock,
                    title: l10n.setupBackgroundTitle,
                    body: l10n.setupBackgroundBody,
                    state: s.of(AppPermission.backgroundLocation),
                    // Android only offers it after the foreground permission was granted
                    onPressed: _busy || !s.granted(AppPermission.location)
                        ? null
                        : () => _request(AppPermission.backgroundLocation),
                  ),
                  _Step(
                    key: const Key('setup-notifications'),
                    icon: Icons.notifications_active,
                    title: l10n.setupNotificationsTitle,
                    body: l10n.setupNotificationsBody,
                    state: s.of(AppPermission.notifications),
                    onPressed: _busy ? null : () => _request(AppPermission.notifications),
                  ),
                  _Step(
                    key: const Key('setup-gps'),
                    icon: Icons.gps_fixed,
                    title: l10n.setupGpsTitle,
                    body: l10n.setupGpsBody,
                    state: s.gpsEnabled ? PermState.granted : PermState.denied,
                    actionLabel: l10n.setupTurnOn,
                    onPressed: _busy ? null : () => unawaited(_perms.openLocationSettings()),
                  ),
                  const SizedBox(height: AppSizes.gapL),
                  FilledButton.icon(
                    key: const Key('startSharingButton'),
                    onPressed: s.canTrack ? () => Navigator.of(context).pop(true) : null,
                    icon: const Icon(Icons.share_location),
                    label: Text(l10n.setupStart),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
                  ),
                  TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.setupNotNow)),
                ],
              ),
            ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.state,
    required this.onPressed,
    this.actionLabel,
  });

  final IconData icon;
  final String title;
  final String body;
  final PermState state;
  final VoidCallback? onPressed;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final granted = state == PermState.granted;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.gapM),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 32, color: theme.colorScheme.primary),
            const SizedBox(width: AppSizes.gapM),
            Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
            if (granted) Icon(Icons.check_circle, color: Colors.green.shade600, size: 32, semanticLabel: l10n.setupDone),
          ]),
          const SizedBox(height: AppSizes.gapS),
          Text(body, style: theme.textTheme.bodyLarge),
          if (state == PermState.permanentlyDenied) ...[
            const SizedBox(height: AppSizes.gapS),
            Text(l10n.setupDeniedForever, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.error)),
          ],
          if (!granted) ...[
            const SizedBox(height: AppSizes.gapS),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: onPressed,
                child: Text(state == PermState.permanentlyDenied ? l10n.setupOpenSettings : (actionLabel ?? l10n.setupAllow)),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
