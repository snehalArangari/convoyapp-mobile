import 'package:convoyapp/data/ws/backoff.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_live.dart';

void main() {
  test('doubles up to the cap (with max jitter)', () {
    final b = Backoff(random: FixedRandom(1));
    final delays = [for (var i = 0; i < 8; i++) b.next().inMilliseconds];
    expect(delays, [1000, 2000, 4000, 8000, 16000, 30000, 30000, 30000]);
  });

  test('full jitter stays within [floor, ceiling]', () {
    final low = Backoff(random: FixedRandom(0));
    expect(low.next(), const Duration(milliseconds: 500)); // floor
    final mid = Backoff(random: FixedRandom(0.5));
    mid.next();
    expect(mid.next(), const Duration(seconds: 1)); // half of 2 s
  });

  test('reset starts over', () {
    final b = Backoff(random: FixedRandom(1))
      ..next()
      ..next();
    expect(b.attempt, 2);
    b.reset();
    expect(b.next(), const Duration(seconds: 1));
  });

  test('real randomness never exceeds the cap', () {
    final b = Backoff();
    for (var i = 0; i < 50; i++) {
      expect(b.next(), lessThanOrEqualTo(const Duration(seconds: 30)));
    }
  });
}
