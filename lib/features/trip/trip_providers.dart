import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api/trip_api.dart';
import '../../domain/entities/trip.dart';
import '../tracking/tracking_controller.dart';

/// The user's ACTIVE trip (or null). Invalidated after any trip action.
final activeTripProvider = FutureProvider.autoDispose<Trip?>((ref) => ref.watch(tripApiProvider).active());

/// Trip details by id (members only; 403 for others).
final tripDetailsProvider = FutureProvider.autoDispose.family<Trip, String>(
  (ref, tripId) => ref.watch(tripApiProvider).get(tripId),
);

/// Paginated history of ended trips.
class TripHistoryState {
  const TripHistoryState({required this.items, required this.hasMore, this.loadingMore = false, this.loadMoreError});

  final List<TripSummary> items;
  final bool hasMore;
  final bool loadingMore;
  final Object? loadMoreError;

  TripHistoryState copyWith({List<TripSummary>? items, bool? hasMore, bool? loadingMore, Object? loadMoreError}) =>
      TripHistoryState(
        items: items ?? this.items,
        hasMore: hasMore ?? this.hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: loadMoreError,
      );
}

class TripHistoryController extends AsyncNotifier<TripHistoryState> {
  static const pageSize = 20;
  int _nextPage = 0;

  @override
  Future<TripHistoryState> build() async {
    _nextPage = 0;
    final page = await ref.watch(tripApiProvider).history(page: 0, size: pageSize);
    _nextPage = 1;
    return TripHistoryState(items: page.items, hasMore: !page.last);
  }

  /// Loads the next page (no-op while loading or at the end). Errors are kept in the state for an inline retry.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) {
      return;
    }
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await ref.read(tripApiProvider).history(page: _nextPage, size: pageSize);
      _nextPage++;
      state = AsyncData(current.copyWith(items: [...current.items, ...page.items], hasMore: !page.last));
    } on Object catch (e) {
      state = AsyncData(current.copyWith(loadMoreError: e));
    }
  }
}

final tripHistoryProvider = AsyncNotifierProvider.autoDispose<TripHistoryController, TripHistoryState>(
  TripHistoryController.new,
);

/// Trip commands. Every successful action refreshes the cached trip state.
class TripActions {
  TripActions(this._ref);

  final Ref _ref;

  TripApi get _api => _ref.read(tripApiProvider);

  Future<Trip> create(String name, Destination destination) async {
    final trip = await _api.create(name: name, destination: destination);
    _refresh(trip.id);
    return trip;
  }

  Future<Trip> join(String code) async {
    final trip = await _api.join(code);
    _refresh(trip.id);
    return trip;
  }

  Future<void> leave(String tripId) async {
    await _api.leave(tripId);
    await _ref.read(trackingControllerProvider.notifier).stop();
    _refresh(tripId, history: true);
  }

  Future<Trip> end(String tripId) async {
    final trip = await _api.end(tripId);
    await _ref.read(trackingControllerProvider.notifier).stop();
    _refresh(tripId, history: true);
    return trip;
  }

  Future<Trip> removeMember(String tripId, String userId) async {
    final trip = await _api.removeMember(tripId, userId);
    _refresh(tripId);
    return trip;
  }

  Future<Trip> updateDestination(String tripId, Destination destination) async {
    final trip = await _api.updateDestination(tripId, destination);
    _refresh(tripId);
    return trip;
  }

  void _refresh(String tripId, {bool history = false}) {
    _ref.invalidate(activeTripProvider);
    _ref.invalidate(tripDetailsProvider(tripId));
    if (history) {
      _ref.invalidate(tripHistoryProvider);
    }
  }
}

final tripActionsProvider = Provider<TripActions>(TripActions.new);
