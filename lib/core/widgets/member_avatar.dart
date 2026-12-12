import 'package:material_ui/material_ui.dart';

import '../../domain/entities/user.dart';

/// Coloured circle with initials and a vehicle badge. The same look is used for map markers (step 5).
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({
    super.key,
    required this.name,
    this.colorHex,
    this.vehicleType,
    this.size = 48,
    this.faded = false,
  });

  final String? name;
  final String? colorHex;
  final VehicleType? vehicleType;
  final double size;

  /// STALE / OFFLINE members are drawn faded.
  final bool faded;

  static String initials(String? name) {
    final parts = (name ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) {
      return '?';
    }
    final first = parts.first.characters.first;
    final second = parts.length > 1 ? parts.last.characters.first : '';
    return (first + second).toUpperCase();
  }

  static Color colorOf(String? hex, {Color fallback = const Color(0xFF757575)}) {
    if (hex == null || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(hex)) {
      return fallback;
    }
    return Color(int.parse('FF${hex.substring(1)}', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    final color = colorOf(colorHex);
    final onColor = color.computeLuminance() > 0.5 ? Colors.black : Colors.white;
    final badge = size * 0.42;
    return Opacity(
      opacity: faded ? 0.45 : 1,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(
              radius: size / 2,
              backgroundColor: color,
              child: Text(
                initials(name),
                style: TextStyle(color: onColor, fontWeight: FontWeight.bold, fontSize: size * 0.38),
              ),
            ),
            if (vehicleType != null)
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: badge,
                  height: badge,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 1.5),
                  ),
                  child: Icon(
                    vehicleType == VehicleType.car ? Icons.directions_car : Icons.two_wheeler,
                    size: badge * 0.7,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
