import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../core/widgets/member_avatar.dart';
import '../../domain/entities/user.dart';

/// Everything that changes how a rider marker looks.
class MarkerSpec {
  const MarkerSpec({
    required this.colorHex,
    required this.initials,
    required this.label,
    this.vehicleType,
    this.headingBucket,
    this.faded = false,
    this.speakingPhase,
    this.isMe = false,
  });

  /// Heading rounded to 15 degree steps (24 variants), or null when unknown / standing still.
  static int? bucketOf(double? heading, double? speed) {
    if (heading == null || (speed != null && speed < 1)) {
      return null;
    }
    return ((heading % 360) / 15).round() % 24;
  }

  final String? colorHex;
  final String initials;
  final String label;
  final VehicleType? vehicleType;
  final int? headingBucket;
  final bool faded;

  /// null = not speaking; 0 / 1 alternate to make the ring pulse.
  final int? speakingPhase;
  final bool isMe;

  String get key =>
      '$colorHex|$initials|$label|${vehicleType?.name}|$headingBucket|$faded|$speakingPhase|$isMe';
}

/// A rider on the map: coloured circle with initials, heading arrow, vehicle badge, speaking ring and name pill.
/// Drawn with a CustomPainter (repaints only when the spec changes).
class RiderMarker extends StatelessWidget {
  const RiderMarker({super.key, required this.spec});

  final MarkerSpec spec;

  /// Logical size and the circle centre (the point that sits on the rider's position).
  static const width = 132.0;
  static const height = 108.0;
  static const center = Offset(width / 2, 40);

  /// flutter_map alignment that puts [center] exactly on the marker's LatLng.
  static final alignment = Alignment(1.0 - 2 * center.dx / width, 1.0 - 2 * center.dy / height);

  @override
  Widget build(BuildContext context) {
    final painted = CustomPaint(size: const Size(width, height), painter: _RiderPainter(spec));
    return spec.faded ? Opacity(opacity: 0.55, child: painted) : painted;
  }
}

class _RiderPainter extends CustomPainter {
  _RiderPainter(this.spec);

  final MarkerSpec spec;

  @override
  void paint(Canvas canvas, Size size) => _paint(canvas, spec);

  @override
  bool shouldRepaint(_RiderPainter old) => old.spec.key != spec.key;

  static void _paint(Canvas canvas, MarkerSpec spec) {
    final color = spec.faded ? const Color(0xFF9E9E9E) : MemberAvatar.colorOf(spec.colorHex);
    const r = 22.0;

    // speaking ring (pulses between two radii)
    if (spec.speakingPhase != null) {
      canvas.drawCircle(
        RiderMarker.center,
        spec.speakingPhase == 0 ? r + 7 : r + 11,
        Paint()
          ..color = const Color(0xFF00C853).withValues(alpha: spec.speakingPhase == 0 ? 0.9 : 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
    }

    // heading arrow
    if (spec.headingBucket != null) {
      final angle = spec.headingBucket! * 15 * math.pi / 180;
      canvas.save();
      canvas.translate(RiderMarker.center.dx, RiderMarker.center.dy);
      canvas.rotate(angle);
      final arrow = Path()
        ..moveTo(0, -(r + 14))
        ..lineTo(-9, -(r + 2))
        ..lineTo(9, -(r + 2))
        ..close();
      canvas.drawPath(arrow, Paint()..color = color);
      canvas.drawPath(
          arrow,
          Paint()
            ..color = const Color(0xFFFFFFFF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      canvas.restore();
    }

    // body + border (thicker for me)
    canvas.drawCircle(RiderMarker.center, r + 2, Paint()..color = const Color(0x55000000)); // soft shadow
    canvas.drawCircle(RiderMarker.center, r, Paint()..color = color);
    canvas.drawCircle(
      RiderMarker.center,
      r,
      Paint()
        ..color = spec.isMe ? const Color(0xFF1565C0) : const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = spec.isMe ? 5 : 3,
    );

    // initials
    final onColor = color.computeLuminance() > 0.5 ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    _text(canvas, spec.initials, RiderMarker.center, TextStyle(color: onColor, fontSize: 17, fontWeight: FontWeight.w800));

    // vehicle badge
    if (spec.vehicleType != null) {
      const badgeCenter = Offset(RiderMarker.width / 2 + 17, 40 + 17);
      canvas.drawCircle(badgeCenter, 10, Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawCircle(
          badgeCenter,
          10,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
      final icon = spec.vehicleType == VehicleType.car ? Icons.directions_car : Icons.two_wheeler;
      _text(
        canvas,
        String.fromCharCode(icon.codePoint),
        badgeCenter,
        TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: 14, color: const Color(0xFF212121)),
      );
    }

    // name label pill
    final label = TextPainter(
      text: TextSpan(
        text: spec.label,
        style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 14, fontWeight: FontWeight.w700),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: RiderMarker.width - 12);
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(RiderMarker.width / 2, 92), width: label.width + 14, height: label.height + 6),
      const Radius.circular(10),
    );
    canvas.drawRRect(pill, Paint()..color = const Color(0xD9000000));
    label.paint(canvas, Offset(RiderMarker.width / 2 - label.width / 2, 92 - label.height / 2));
  }

  static void _text(Canvas canvas, String text, Offset centerAt, TextStyle style) {
    final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, centerAt - Offset(tp.width / 2, tp.height / 2));
  }
}
