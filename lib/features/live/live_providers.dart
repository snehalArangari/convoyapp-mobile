import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ws/live_connection.dart';
import '../../data/ws/live_scheduler.dart';

/// How to open a live WebSocket. Mock mode replaces it with the simulated convoy.
final liveConnectorProvider = Provider<LiveConnector>((ref) => connectIo);

final liveSchedulerProvider = Provider<LiveScheduler>((ref) => const RealLiveScheduler());

/// true = some network is available. Tests override this with an empty stream.
final onlineStreamProvider = Provider<Stream<bool>>((ref) => Connectivity()
    .onConnectivityChanged
    .map((results) => results.any((r) => r != ConnectivityResult.none))
    .distinct());
