import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_sizes.dart';
import '../../l10n/app_localizations.dart';
import 'tracking_controller.dart';

/// Shown on the live map when this device is NOT sharing its location, with the one action that fixes it.
class TrackingBanner extends StatelessWidget {
  const TrackingBanner({super.key, required this.state, required this.onFix});

  final TrackingState state;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final (String? text, String action) = switch (state.phase) {
      TrackingPhase.needsPermission || TrackingPhase.idle => (l10n.trackingOffBanner, l10n.trackingFix),
      TrackingPhase.gpsOff => (l10n.trackingGpsOffBanner, l10n.trackingTurnOnGps),
      TrackingPhase.paused => (l10n.trackingPausedBanner, l10n.trackingResume),
      TrackingPhase.running when !state.backgroundServiceRunning => (l10n.trackingNoBackgroundService, ''),
      TrackingPhase.starting || TrackingPhase.running => (null, ''),
    };
    if (text == null) {
      return const SizedBox.shrink();
    }
    return Material(
      key: const Key('trackingBanner'),
      color: theme.colorScheme.errorContainer,
      elevation: 4,
      borderRadius: BorderRadius.circular(AppSizes.radius),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSizes.gapM, AppSizes.gapXs, AppSizes.gapXs, AppSizes.gapXs),
        child: Row(children: [
          Icon(Icons.location_off, color: theme.colorScheme.onErrorContainer),
          const SizedBox(width: AppSizes.gapS),
          Expanded(
            child: Text(text,
                style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onErrorContainer, fontWeight: FontWeight.w600)),
          ),
          if (action.isNotEmpty) TextButton(onPressed: onFix, child: Text(action)),
        ]),
      ),
    );
  }
}
