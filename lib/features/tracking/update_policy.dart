/// What to do with a new GPS fix.
enum FixDecision {
  /// Send it now.
  send,

  /// Accuracy worse than [UpdatePolicy.maxAccuracyMeters]: never sent.
  skipInaccurate,

  /// Too soon after the previous update for the current speed.
  wait,
}

/// Adaptive update rate (pure, unit-tested):
/// * moving fast (>= 8 m/s, ~29 km/h): every 2 s
/// * moving slowly (>= 1 m/s): every 5 s
/// * stopped: every 15 s (heartbeat, so the group sees you are still there)
///
/// The backend accepts at most 1 update/s per user, so even the fast rate leaves headroom.
class UpdatePolicy {
  const UpdatePolicy({
    this.fastSpeedMps = 8,
    this.slowSpeedMps = 1,
    this.fastInterval = const Duration(seconds: 2),
    this.slowInterval = const Duration(seconds: 5),
    this.stoppedInterval = const Duration(seconds: 15),
    this.maxAccuracyMeters = 100,
  });

  final double fastSpeedMps;
  final double slowSpeedMps;
  final Duration fastInterval;
  final Duration slowInterval;
  final Duration stoppedInterval;
  final double maxAccuracyMeters;

  Duration intervalFor(double? speedMps) {
    final speed = speedMps ?? 0;
    if (speed >= fastSpeedMps) {
      return fastInterval;
    }
    return speed >= slowSpeedMps ? slowInterval : stoppedInterval;
  }

  FixDecision decide({required double? accuracy, required double? speed, required DateTime? lastSentAt, required DateTime now}) {
    if (accuracy != null && accuracy > maxAccuracyMeters) {
      return FixDecision.skipInaccurate;
    }
    if (lastSentAt == null) {
      return FixDecision.send;
    }
    // small tolerance: GPS callbacks jitter by a few hundred ms
    final due = lastSentAt.add(intervalFor(speed)).subtract(const Duration(milliseconds: 300));
    return now.isBefore(due) ? FixDecision.wait : FixDecision.send;
  }

  /// True when nothing was sent for a full stopped-interval: re-send the last position as a heartbeat.
  bool heartbeatDue({required DateTime? lastSentAt, required DateTime now}) =>
      lastSentAt != null && !now.isBefore(lastSentAt.add(stoppedInterval));
}
