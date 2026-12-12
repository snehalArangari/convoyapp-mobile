import 'package:convoyapp/domain/entities/user.dart';
import 'package:convoyapp/features/live_map/rider_marker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('heading buckets: 15 degree steps, none when unknown or standing still', () {
    expect(MarkerSpec.bucketOf(null, 10), isNull);
    expect(MarkerSpec.bucketOf(90, 0.5), isNull);
    expect(MarkerSpec.bucketOf(0, 10), 0);
    expect(MarkerSpec.bucketOf(91, 10), 6);
    expect(MarkerSpec.bucketOf(359, 10), 0);
    expect(MarkerSpec.bucketOf(-15, 10), 23);
  });

  test('anything visible changes the cache key', () {
    const base = MarkerSpec(colorHex: '#E53935', initials: 'RA', label: 'Rahul', vehicleType: VehicleType.bike);
    final variants = {
      base.key,
      const MarkerSpec(colorHex: '#E53935', initials: 'RA', label: 'Rahul', vehicleType: VehicleType.bike, faded: true).key,
      const MarkerSpec(colorHex: '#E53935', initials: 'RA', label: 'Rahul', vehicleType: VehicleType.bike, speakingPhase: 0).key,
      const MarkerSpec(colorHex: '#E53935', initials: 'RA', label: 'Rahul', vehicleType: VehicleType.bike, headingBucket: 3).key,
      const MarkerSpec(colorHex: '#E53935', initials: 'RA', label: 'Rahul', vehicleType: VehicleType.bike, isMe: true).key,
      const MarkerSpec(colorHex: '#E53935', initials: 'RA', label: 'Rahul · 2 min ago', vehicleType: VehicleType.bike).key,
    };
    expect(variants, hasLength(6));
  });

  testWidgets('paints every variant without errors and puts the circle centre on the position', (tester) async {
    for (final spec in const [
      MarkerSpec(colorHex: '#5E35B1', initials: 'KA', label: 'Kabir', vehicleType: VehicleType.car, headingBucket: 6, speakingPhase: 1, isMe: true),
      MarkerSpec(colorHex: null, initials: '?', label: 'Meera · 3 min ago', faded: true),
    ]) {
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Center(child: RiderMarker(spec: spec))));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(RiderMarker)), const Size(RiderMarker.width, RiderMarker.height));
    }
    // flutter_map places the widget so that this alignment point lands on the LatLng
    expect(RiderMarker.alignment.x, 0);
    expect(RiderMarker.alignment.y, closeTo(1 - 2 * 40 / 108, 1e-9));
  });
}
