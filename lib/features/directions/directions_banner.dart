import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_sizes.dart';
import '../../core/utils/format.dart';
import '../../l10n/app_localizations.dart';
import 'directions_controller.dart';
import 'directions_text.dart';
import 'route_models.dart';

/// The next turn at the top of the map: arrow, distance to it, the instruction, and what's left of the trip.
/// Tap it to see every turn.
class DirectionsBanner extends StatelessWidget {
  const DirectionsBanner({
    super.key,
    required this.state,
    required this.destinationName,
    required this.now,
    required this.onShowSteps,
    required this.onRetry,
  });

  final DirectionsState state;
  final String destinationName;
  final DateTime now;
  final VoidCallback onShowSteps;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    switch (state.status) {
      case DirectionsStatus.noDestination:
        return const SizedBox.shrink();
      case DirectionsStatus.waitingForPosition:
        return _StatusCard(icon: Icons.directions, text: l10n.navWaitingForLocation);
      case DirectionsStatus.loading:
        return _StatusCard(text: l10n.navFindingRoute, busy: true);
      case DirectionsStatus.failed:
        return _StatusCard(
          icon: Icons.wrong_location,
          text: state.error == RouteErrorKind.noRoute ? l10n.navNoRoute : l10n.navFailed,
          action: TextButton(key: const Key('directionsRetry'), onPressed: onRetry, child: Text(l10n.navRetry)),
        );
      case DirectionsStatus.arrived:
        return _StatusCard(icon: Icons.flag, text: l10n.navArrived(destinationName));
      case DirectionsStatus.ready:
      case DirectionsStatus.rerouting:
        break;
    }
    final route = state.route;
    final progress = state.progress;
    if (route == null || progress == null || progress.nextStepIndex < 0) {
      return _StatusCard(text: l10n.navFindingRoute, busy: true);
    }
    final step = route.steps[progress.nextStepIndex];
    final instruction = instructionText(l10n, step, destinationName: destinationName);
    final distance = Format.distance(progress.toNextStepMeters);
    final summary = routeSummary(l10n, progress, now, Localizations.localeOf(context).toLanguageTag());
    final fg = theme.colorScheme.onPrimary;
    return Semantics(
      button: true,
      label: '$distance, $instruction. $summary',
      hint: l10n.navShowSteps,
      excludeSemantics: true,
      child: Material(
        key: const Key('directionsBanner'),
        elevation: 4,
        color: theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(AppSizes.radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSizes.radius),
          onTap: onShowSteps,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.gapM, AppSizes.gapS, AppSizes.gapS, AppSizes.gapS),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(maneuverIcon(step), size: 44, color: fg),
                    const SizedBox(width: AppSizes.gapM),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            distance,
                            style: theme.textTheme.headlineSmall?.copyWith(color: fg, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            instruction,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(color: fg, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.format_list_bulleted, color: fg),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  state.status == DirectionsStatus.rerouting ? l10n.navRerouting : summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(color: fg.withValues(alpha: 0.9)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "12 km · 25 min · arrive 15:40".
String routeSummary(AppLocalizations l10n, NavProgress p, DateTime now, String locale) {
  final left = p.remainingTime < const Duration(minutes: 1) ? const Duration(minutes: 1) : p.remainingTime;
  return l10n.navSummary(
    Format.distance(p.remainingMeters),
    Format.duration(left),
    Format.clock(now.add(left), locale),
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.text, this.icon, this.busy = false, this.action});

  final String text;
  final IconData? icon;
  final bool busy;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      key: const Key('directionsStatus'),
      elevation: 4,
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(AppSizes.radius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.gapM, vertical: AppSizes.gapS),
        child: Row(
          children: [
            if (busy)
              const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
            else if (icon != null)
              Icon(icon, size: 28, color: theme.colorScheme.primary),
            const SizedBox(width: AppSizes.gapM),
            Expanded(child: Text(text, style: theme.textTheme.titleMedium)),
            ?action,
          ],
        ),
      ),
    );
  }
}

/// Every remaining turn, with the distance from here to it.
Future<void> showDirectionsSteps(
  BuildContext context, {
  required TripRoute route,
  required NavProgress progress,
  required String destinationName,
}) {
  final l10n = AppLocalizations.of(context);
  final first = progress.nextStepIndex < 0 ? route.steps.length : progress.nextStepIndex;
  final locale = Localizations.localeOf(context).toLanguageTag();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        children: [
          ListTile(
            title: Text(l10n.navStepsTitle(destinationName), style: Theme.of(ctx).textTheme.titleLarge),
            subtitle: Text(routeSummary(l10n, progress, DateTime.now(), locale)),
          ),
          const Divider(),
          for (var i = first; i < route.steps.length; i++)
            ListTile(
              minVerticalPadding: 12,
              leading: Icon(maneuverIcon(route.steps[i]), size: 32),
              title: Text(instructionText(l10n, route.steps[i], destinationName: destinationName)),
              trailing: Text(
                Format.distance((route.stepStartMeters[i] - progress.alongMeters).clamp(0, double.infinity).toDouble()),
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(AppSizes.gapM),
            child: Text(l10n.navCredit, style: Theme.of(ctx).textTheme.bodySmall),
          ),
        ],
      ),
    ),
  );
}
