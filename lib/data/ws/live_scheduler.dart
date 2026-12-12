import 'dart:async';

/// Time + timers behind an interface so the socket manager's reconnect/ping logic is unit-testable without waiting.
abstract interface class LiveScheduler {
  DateTime now();

  LiveTimer after(Duration delay, void Function() callback);

  LiveTimer every(Duration period, void Function() callback);
}

abstract interface class LiveTimer {
  void cancel();
}

class RealLiveScheduler implements LiveScheduler {
  const RealLiveScheduler();

  @override
  DateTime now() => DateTime.now().toUtc();

  @override
  LiveTimer after(Duration delay, void Function() callback) => _RealTimer(Timer(delay, callback));

  @override
  LiveTimer every(Duration period, void Function() callback) => _RealTimer(Timer.periodic(period, (_) => callback()));
}

class _RealTimer implements LiveTimer {
  _RealTimer(this._timer);

  final Timer _timer;

  @override
  void cancel() => _timer.cancel();
}
