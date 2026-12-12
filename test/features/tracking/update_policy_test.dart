import 'package:convoyapp/features/tracking/update_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const policy = UpdatePolicy();
  final t0 = DateTime.utc(2026, 12, 6, 10);

  test('interval by speed: fast 2 s, slow 5 s, stopped 15 s', () {
    expect(policy.intervalFor(25), const Duration(seconds: 2)); // 90 km/h
    expect(policy.intervalFor(8), const Duration(seconds: 2));
    expect(policy.intervalFor(4), const Duration(seconds: 5)); // walking a bike
    expect(policy.intervalFor(0.3), const Duration(seconds: 15));
    expect(policy.intervalFor(null), const Duration(seconds: 15));
  });

  test('first fix is always sent; inaccurate fixes never', () {
    expect(policy.decide(accuracy: 8, speed: 20, lastSentAt: null, now: t0), FixDecision.send);
    expect(policy.decide(accuracy: 150, speed: 20, lastSentAt: null, now: t0), FixDecision.skipInaccurate);
    expect(policy.decide(accuracy: 100, speed: 20, lastSentAt: null, now: t0), FixDecision.send);
  });

  test('waits for the interval of the current speed (with GPS jitter tolerance)', () {
    expect(policy.decide(accuracy: 5, speed: 20, lastSentAt: t0, now: t0.add(const Duration(seconds: 1))), FixDecision.wait);
    expect(policy.decide(accuracy: 5, speed: 20, lastSentAt: t0, now: t0.add(const Duration(milliseconds: 1800))),
        FixDecision.send);
    expect(policy.decide(accuracy: 5, speed: 3, lastSentAt: t0, now: t0.add(const Duration(seconds: 3))), FixDecision.wait);
    expect(policy.decide(accuracy: 5, speed: 3, lastSentAt: t0, now: t0.add(const Duration(seconds: 5))), FixDecision.send);
    expect(policy.decide(accuracy: 5, speed: 0, lastSentAt: t0, now: t0.add(const Duration(seconds: 10))), FixDecision.wait);
  });

  test('heartbeat after 15 s of silence', () {
    expect(policy.heartbeatDue(lastSentAt: null, now: t0), isFalse);
    expect(policy.heartbeatDue(lastSentAt: t0, now: t0.add(const Duration(seconds: 14))), isFalse);
    expect(policy.heartbeatDue(lastSentAt: t0, now: t0.add(const Duration(seconds: 15))), isTrue);
  });
}
