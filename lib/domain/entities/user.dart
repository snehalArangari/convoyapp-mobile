import '../../core/utils/json.dart';

enum VehicleType {
  bike,
  car;

  String get wire => name.toUpperCase();

  static VehicleType? fromWire(String? value) => switch (value) {
        'BIKE' => VehicleType.bike,
        'CAR' => VehicleType.car,
        _ => null,
      };
}

/// The signed-in user's profile (`/api/v1/users/me`).
class User {
  const User({
    required this.id,
    required this.phone,
    this.name,
    this.vehicleType,
    this.vehicleLabel,
    this.avatarColor,
  });

  final String id;
  final String phone;
  final String? name;
  final VehicleType? vehicleType;
  final String? vehicleLabel;

  /// `#RRGGBB`.
  final String? avatarColor;

  /// A new account (or one that skipped setup) has no name / vehicle yet.
  bool get needsProfile => (name == null || name!.trim().isEmpty) || vehicleType == null;

  factory User.fromJson(Map<String, Object?> json) => User(
        id: Json.string(json, 'id'),
        phone: Json.string(json, 'phone'),
        name: Json.stringOrNull(json, 'name'),
        vehicleType: VehicleType.fromWire(Json.stringOrNull(json, 'vehicleType')),
        vehicleLabel: Json.stringOrNull(json, 'vehicleLabel'),
        avatarColor: Json.stringOrNull(json, 'avatarColor'),
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'phone': phone,
        'name': name,
        'vehicleType': vehicleType?.wire,
        'vehicleLabel': vehicleLabel,
        'avatarColor': avatarColor,
      };

  @override
  bool operator ==(Object other) =>
      other is User &&
      other.id == id &&
      other.phone == phone &&
      other.name == name &&
      other.vehicleType == vehicleType &&
      other.vehicleLabel == vehicleLabel &&
      other.avatarColor == avatarColor;

  @override
  int get hashCode => Object.hash(id, phone, name, vehicleType, vehicleLabel, avatarColor);
}

/// Body of `PUT /api/v1/users/me` (full replacement: omitted optional fields are cleared).
class ProfileUpdate {
  const ProfileUpdate({required this.name, required this.vehicleType, this.vehicleLabel, this.avatarColor});

  final String name;
  final VehicleType vehicleType;
  final String? vehicleLabel;
  final String? avatarColor;

  Map<String, Object?> toJson() => {
        'name': name.trim(),
        'vehicleType': vehicleType.wire,
        if (vehicleLabel != null && vehicleLabel!.trim().isNotEmpty) 'vehicleLabel': vehicleLabel!.trim(),
        if (avatarColor != null) 'avatarColor': avatarColor,
      };
}
