import 'dart:async';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';

/// The Android foreground service that keeps location sharing (and, from step 7, voice) alive with the screen locked.
abstract interface class ForegroundServiceApi {
  /// Starts (or updates) the service. [withMicrophone] adds the microphone service type; only pass true when
  /// RECORD_AUDIO is granted (Android 14+ throws otherwise).
  Future<void> start({required String title, required String text, required String stopLabel, required bool withMicrophone});

  Future<void> stop();

  /// Notification button presses ("stop").
  Stream<String> get buttonPresses;
}

class FlutterForegroundServiceApi implements ForegroundServiceApi {
  FlutterForegroundServiceApi() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'convoy_tracking',
        channelName: 'Location sharing',
        channelDescription: 'Shown while ConvoyApp shares your location with your group.',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(showNotification: false),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowWifiLock: true,
        // Tracking runs in the app's main isolate: if the user swipes the app away, stop the service too, so the
        // notification never claims we are sharing when we are not.
        stopWithTask: true,
        allowAutoRestart: false,
      ),
    );
    FlutterForegroundTask.addTaskDataCallback(_onData);
  }

  static const stopButtonId = 'stop';
  static const _serviceId = 4711;

  final _buttons = StreamController<String>.broadcast();

  void _onData(Object data) {
    if (data is String) {
      _buttons.add(data);
    }
  }

  @override
  Stream<String> get buttonPresses => _buttons.stream;

  @override
  Future<void> start({required String title, required String text, required String stopLabel, required bool withMicrophone}) async {
    final buttons = [NotificationButton(id: stopButtonId, text: stopLabel)];
    final types = [ForegroundServiceTypes.location, if (withMicrophone) ForegroundServiceTypes.microphone];
    final ServiceRequestResult result;
    if (await FlutterForegroundTask.isRunningService) {
      result = await FlutterForegroundTask.updateService(
          notificationTitle: title, notificationText: text, notificationButtons: buttons);
    } else {
      result = await FlutterForegroundTask.startService(
        serviceId: _serviceId,
        serviceTypes: types,
        notificationTitle: title,
        notificationText: text,
        notificationButtons: buttons,
        callback: convoyTaskStart,
      );
    }
    if (result is ServiceRequestFailure) {
      AppLogger.w('tracking', 'foreground service request failed', result.error);
      throw StateError('Foreground service could not start');
    }
  }

  @override
  Future<void> stop() async {
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }
}

/// Entry point of the service isolate. It only forwards notification button presses to the app.
@pragma('vm:entry-point')
void convoyTaskStart() {
  FlutterForegroundTask.setTaskHandler(_ConvoyTaskHandler());
}

class _ConvoyTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}

  @override
  void onNotificationButtonPressed(String id) => FlutterForegroundTask.sendDataToMain(id);

  @override
  void onNotificationPressed() => FlutterForegroundTask.launchApp();
}

final foregroundServiceProvider = Provider<ForegroundServiceApi>((ref) => FlutterForegroundServiceApi());
