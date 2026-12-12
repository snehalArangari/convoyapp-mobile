import 'package:convoyapp/data/api/trip_api.dart';
import 'package:convoyapp/domain/entities/trip.dart';
import 'package:convoyapp/features/trip/trip_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../support/trip_fixtures.dart';

class MockTripApi extends Mock implements TripApi {}

PageResult<TripSummary> page(int number, int count, {required bool last}) => PageResult(
  items: [for (var i = 0; i < count; i++) TripSummary.fromJson(summaryJson(number * 100 + i))],
  page: number,
  totalElements: 45,
  last: last,
);

void main() {
  late MockTripApi api;
  late ProviderContainer container;

  setUp(() {
    api = MockTripApi();
    container = ProviderContainer(retry: (_, _) => null, overrides: [tripApiProvider.overrideWithValue(api)]);
    addTearDown(container.dispose);
  });

  test('loads pages until the last one', () async {
    when(() => api.history(page: 0, size: 20)).thenAnswer((_) async => page(0, 20, last: false));
    when(() => api.history(page: 1, size: 20)).thenAnswer((_) async => page(1, 20, last: false));
    when(() => api.history(page: 2, size: 20)).thenAnswer((_) async => page(2, 5, last: true));
    final sub = container.listen(tripHistoryProvider, (_, _) {});
    addTearDown(sub.close);

    await container.read(tripHistoryProvider.future);
    final notifier = container.read(tripHistoryProvider.notifier);
    await notifier.loadMore();
    await notifier.loadMore();
    await notifier.loadMore(); // at the end: no request

    final state = container.read(tripHistoryProvider).value!;
    expect(state.items, hasLength(45));
    expect(state.hasMore, isFalse);
    verifyNever(() => api.history(page: 3, size: 20));
  });

  test('a failed page keeps the loaded items and can be retried', () async {
    when(() => api.history(page: 0, size: 20)).thenAnswer((_) async => page(0, 20, last: false));
    var fail = true;
    when(() => api.history(page: 1, size: 20)).thenAnswer((_) async {
      if (fail) {
        throw Exception('offline');
      }
      return page(1, 3, last: true);
    });
    final sub = container.listen(tripHistoryProvider, (_, _) {});
    addTearDown(sub.close);

    await container.read(tripHistoryProvider.future);
    await container.read(tripHistoryProvider.notifier).loadMore();
    var state = container.read(tripHistoryProvider).value!;
    expect(state.items, hasLength(20));
    expect(state.loadMoreError, isNotNull);

    fail = false;
    await container.read(tripHistoryProvider.notifier).loadMore();
    state = container.read(tripHistoryProvider).value!;
    expect(state.items, hasLength(23));
    expect(state.loadMoreError, isNull);
  });
}
