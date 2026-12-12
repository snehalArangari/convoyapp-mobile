import 'dart:math' as math;

/// Exponential backoff with "full jitter": delay = random(0, min(cap, base * 2^attempt)), with a small floor so
/// a reconnect storm never hammers the server. Reset after a successful connection.
class Backoff {
  Backoff({
    this.base = const Duration(seconds: 1),
    this.cap = const Duration(seconds: 30),
    this.floor = const Duration(milliseconds: 500),
    math.Random? random,
  }) : _random = random ?? math.Random();

  final Duration base;
  final Duration cap;
  final Duration floor;
  final math.Random _random;
  int _attempt = 0;

  int get attempt => _attempt;

  /// The delay before the next attempt (and advances the attempt counter).
  Duration next() {
    final exp = base.inMilliseconds * math.pow(2, math.min(_attempt, 16));
    final ceiling = math.min(cap.inMilliseconds, exp.toInt());
    _attempt++;
    final jittered = (_random.nextDouble() * ceiling).round();
    return Duration(milliseconds: math.max(floor.inMilliseconds, jittered));
  }

  void reset() => _attempt = 0;
}
