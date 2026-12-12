import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_sizes.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/error_view.dart';
import '../../domain/entities/trip.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../auth/auth_controller.dart';
import '../trip/trip_providers.dart';

/// Home: "Resume trip" when a trip is active, Create / Join, and the paginated history of ended trips.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).user;
    final active = ref.watch(activeTripProvider);
    final history = ref.watch(tripHistoryProvider);
    final hasActive = active.value != null;

    Future<void> refresh() async {
      ref
        ..invalidate(activeTripProvider)
        ..invalidate(tripHistoryProvider);
      await ref.read(activeTripProvider.future).catchError((Object _) => null);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            tooltip: l10n.homeSettings,
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'logout') {
                unawaited(ref.read(authControllerProvider.notifier).logout());
              }
            },
            itemBuilder: (context) => [PopupMenuItem(value: 'logout', child: Text(l10n.homeLogout))],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(AppSizes.gapM),
              sliver: SliverList.list(
                children: [
                  Text(l10n.homeGreeting(user?.name ?? ''), style: theme.textTheme.headlineSmall),
                  const SizedBox(height: AppSizes.gapM),
                  active.when(
                    data: (trip) => trip == null ? const SizedBox.shrink() : _ActiveTripCard(trip: trip),
                    loading: () => const Padding(
                      padding: EdgeInsets.all(AppSizes.gapL),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(activeTripProvider)),
                  ),
                  if (!hasActive) ...[
                    const SizedBox(height: AppSizes.gapS),
                    FilledButton.icon(
                      key: const Key('createTripHomeButton'),
                      onPressed: () => context.push(AppRoutes.createTrip),
                      icon: const Icon(Icons.add_road),
                      label: Text(l10n.homeCreateTrip),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
                    ),
                    const SizedBox(height: AppSizes.gapS),
                    OutlinedButton.icon(
                      key: const Key('joinTripHomeButton'),
                      onPressed: () => context.push(AppRoutes.joinTrip),
                      icon: const Icon(Icons.group_add),
                      label: Text(l10n.homeJoinTrip),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(64)),
                    ),
                  ],
                  const SizedBox(height: AppSizes.gapL),
                  Text(l10n.homeHistory, style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSizes.gapS),
                ],
              ),
            ),
            ...history.when(
              data: (h) => [
                if (h.items.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSizes.gapM),
                    sliver: SliverToBoxAdapter(child: Text(l10n.homeHistoryEmpty, style: theme.textTheme.bodyLarge)),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSizes.gapM),
                  sliver: SliverList.builder(
                    itemCount: h.items.length,
                    itemBuilder: (context, i) {
                      if (i == h.items.length - 1 && h.hasMore && !h.loadingMore && h.loadMoreError == null) {
                        // reached the end: fetch the next page after this frame
                        WidgetsBinding.instance.addPostFrameCallback(
                            (_) => unawaited(ref.read(tripHistoryProvider.notifier).loadMore()));
                      }
                      return _HistoryTile(trip: h.items[i]);
                    },
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSizes.gapM),
                    child: h.loadingMore
                        ? const Center(child: CircularProgressIndicator())
                        : h.loadMoreError != null
                            ? ErrorView(
                                error: h.loadMoreError!,
                                compact: true,
                                onRetry: () => ref.read(tripHistoryProvider.notifier).loadMore(),
                              )
                            : const SizedBox.shrink(),
                  ),
                ),
              ],
              loading: () => [const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator()))],
              error: (e, _) => [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSizes.gapM),
                    child: ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(tripHistoryProvider)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveTripCard extends StatelessWidget {
  const _ActiveTripCard({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      key: const Key('activeTripCard'),
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.gapM),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.radio_button_checked, color: theme.colorScheme.primary),
              const SizedBox(width: AppSizes.gapS),
              Text(l10n.homeActiveTrip, style: theme.textTheme.labelLarge),
            ]),
            const SizedBox(height: AppSizes.gapS),
            Text(trip.name, style: theme.textTheme.headlineSmall?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
            const SizedBox(height: AppSizes.gapXs),
            Text(
              '${trip.destination.name ?? l10n.homeNoDestination} · ${l10n.homeMembers(trip.members.length)}',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSizes.gapM),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    key: const Key('resumeTripButton'),
                    onPressed: () => context.go(AppRoutes.liveMapOf(trip.id)),
                    icon: const Icon(Icons.map),
                    label: Text(l10n.homeResumeTrip),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
                  ),
                ),
                const SizedBox(width: AppSizes.gapS),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => context.push(AppRoutes.tripDetailsOf(trip.id)),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(64)),
                    child: Text(l10n.homeTripDetails),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.trip});

  final TripSummary trip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final ended = trip.endedAt;
    return Card(
      child: ListTile(
        minVerticalPadding: 12,
        leading: const Icon(Icons.history, size: 32),
        title: Text(trip.name, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text([
          trip.destinationName ?? l10n.homeNoDestination,
          if (ended != null) l10n.homeTripEndedOn(Format.date(ended, locale)),
          if (ended != null) Format.duration(ended.difference(trip.createdAt)),
        ].join(' · ')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.tripDetailsOf(trip.id)),
      ),
    );
  }
}
