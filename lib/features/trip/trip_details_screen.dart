import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error/error_text.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/member_avatar.dart';
import '../../domain/entities/trip.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../auth/auth_controller.dart';
import 'trip_providers.dart';
import 'trip_share.dart';

/// Trip details: join code, destination, riders, and the trip actions (leave; owner: destination, remove, end).
class TripDetailsScreen extends ConsumerWidget {
  const TripDetailsScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final trip = ref.watch(tripDetailsProvider(tripId));
    return Scaffold(
      appBar: AppBar(title: Text(trip.value?.name ?? l10n.detailsTitle)),
      body: trip.when(
        data: (t) => _TripDetailsBody(trip: t),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(tripDetailsProvider(tripId))),
      ),
    );
  }
}

class _TripDetailsBody extends ConsumerStatefulWidget {
  const _TripDetailsBody({required this.trip});

  final Trip trip;

  @override
  ConsumerState<_TripDetailsBody> createState() => _TripDetailsBodyState();
}

class _TripDetailsBodyState extends ConsumerState<_TripDetailsBody> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on Object catch (e) {
      if (mounted) {
        showMessage(context, ErrorText.of(l10n, e));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _leave(bool isOwner) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: l10n.confirmLeaveTitle,
      body: isOwner ? l10n.confirmLeaveOwnerBody : l10n.confirmLeaveBody,
      confirmLabel: l10n.detailsLeave,
      destructive: true,
    );
    if (!ok || !mounted) {
      return;
    }
    await _run(() async {
      await ref.read(tripActionsProvider).leave(widget.trip.id);
      if (mounted) {
        showMessage(context, l10n.tripLeft);
        context.go(AppRoutes.home);
      }
    });
  }

  Future<void> _end() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: l10n.confirmEndTitle,
      body: l10n.confirmEndBody,
      confirmLabel: l10n.detailsEnd,
      destructive: true,
    );
    if (!ok || !mounted) {
      return;
    }
    await _run(() async {
      await ref.read(tripActionsProvider).end(widget.trip.id);
      if (mounted) {
        showMessage(context, l10n.tripEnded);
        context.go(AppRoutes.home);
      }
    });
  }

  Future<void> _remove(TripMember member) async {
    final l10n = AppLocalizations.of(context);
    final name = member.name ?? l10n.unnamedRider;
    final ok = await confirmAction(
      context,
      title: l10n.confirmRemoveTitle(name),
      body: l10n.confirmRemoveBody,
      confirmLabel: l10n.detailsRemove,
      destructive: true,
    );
    if (!ok || !mounted) {
      return;
    }
    await _run(() async {
      await ref.read(tripActionsProvider).removeMember(widget.trip.id, member.userId);
      if (mounted) {
        showMessage(context, l10n.memberRemoved);
      }
    });
  }

  Future<void> _editDestination() async {
    final l10n = AppLocalizations.of(context);
    final picked = await context.push<Destination>(AppRoutes.pickDestination, extra: widget.trip.destination);
    if (picked == null || !picked.hasPosition || !mounted) {
      return;
    }
    final named = picked.name == null
        ? Destination(name: l10n.detailsDestination, lat: picked.lat, lng: picked.lng)
        : picked;
    await _run(() async {
      await ref.read(tripActionsProvider).updateDestination(widget.trip.id, named);
      if (mounted) {
        showMessage(context, l10n.destinationUpdated);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();
    final trip = widget.trip;
    final me = ref.watch(authControllerProvider).user?.id;
    final isOwner = trip.isOwnedBy(me);
    final d = trip.destination;

    return RefreshIndicator(
      onRefresh: () => ref.refresh(tripDetailsProvider(trip.id).future),
      child: ListView(
        padding: const EdgeInsets.all(AppSizes.gapM),
        children: [
          if (!trip.isActive)
            Card(
              color: theme.colorScheme.surfaceContainerHighest,
              child: ListTile(
                leading: const Icon(Icons.flag_circle),
                title: Text(l10n.detailsEnded),
                subtitle: trip.endedAt == null ? null : Text(Format.dateTime(trip.endedAt!, locale)),
              ),
            )
          else ...[
            FilledButton.icon(
              key: const Key('openLiveMapButton'),
              onPressed: _busy ? null : () => context.go(AppRoutes.liveMapOf(trip.id)),
              icon: const Icon(Icons.map),
              label: Text(l10n.detailsOpenLiveMap),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
            ),
            const SizedBox(height: AppSizes.gapM),
            JoinCodeCard(code: trip.code, tripName: trip.name),
          ],
          const SizedBox(height: AppSizes.gapS),
          Card(
            child: ListTile(
              leading: const Icon(Icons.flag, size: 32),
              title: Text(l10n.detailsDestination),
              subtitle: Text(
                d.name ??
                    (d.hasPosition
                        ? '${d.lat!.toStringAsFixed(4)}, ${d.lng!.toStringAsFixed(4)}'
                        : l10n.homeNoDestination),
                style: theme.textTheme.bodyLarge,
              ),
              trailing: isOwner && trip.isActive
                  ? IconButton(
                      tooltip: l10n.detailsEditDestination,
                      onPressed: _busy ? null : _editDestination,
                      icon: const Icon(Icons.edit_location_alt),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: AppSizes.gapM),
          Text('${l10n.detailsMembers} (${trip.members.length})', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSizes.gapS),
          for (final m in trip.members)
            Card(
              child: ListTile(
                minVerticalPadding: 12,
                leading: MemberAvatar(name: m.name, colorHex: m.avatarColor, vehicleType: m.vehicleType),
                title: Text(
                  m.userId == me
                      ? '${m.name ?? l10n.unnamedRider} (${l10n.detailsYou})'
                      : (m.name ?? l10n.unnamedRider),
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  [if (m.isOwner) l10n.detailsOwner, if (m.vehicleLabel != null) m.vehicleLabel!].join(' · '),
                ),
                trailing: isOwner && trip.isActive && m.userId != me
                    ? IconButton(
                        tooltip: l10n.detailsRemove,
                        onPressed: _busy ? null : () => _remove(m),
                        icon: const Icon(Icons.person_remove),
                      )
                    : null,
              ),
            ),
          if (trip.isActive) ...[
            const SizedBox(height: AppSizes.gapL),
            OutlinedButton.icon(
              key: const Key('leaveTripButton'),
              onPressed: _busy ? null : () => _leave(isOwner),
              icon: const Icon(Icons.logout),
              label: Text(l10n.detailsLeave),
            ),
            if (isOwner) ...[
              const SizedBox(height: AppSizes.gapS),
              FilledButton.icon(
                key: const Key('endTripButton'),
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.error,
                  foregroundColor: theme.colorScheme.onError,
                ),
                onPressed: _busy ? null : _end,
                icon: const Icon(Icons.stop_circle),
                label: Text(l10n.detailsEnd),
              ),
            ],
          ],
          const SizedBox(height: AppSizes.gapXl),
        ],
      ),
    );
  }
}
