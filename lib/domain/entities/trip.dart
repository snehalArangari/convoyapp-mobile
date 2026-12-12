import '../../core/utils/json.dart';
import 'user.dart';

enum TripStatus {
  active,
  ended;

  static TripStatus fromWire(String? v) => v == 'ENDED' ? TripStatus.ended : TripStatus.active;
}

enum MemberRole {
  owner,
  member;

  static MemberRole fromWire(String? v) => v == 'OWNER' ? MemberRole.owner : MemberRole.member;
}

/// A destination: name and/or coordinates (the backend requires lat and lng together).
class Destination {
  const Destination({this.name, this.lat, this.lng});

  final String? name;
  final double? lat;
  final double? lng;

  bool get hasPosition => lat != null && lng != null;

  bool get isEmpty => (name == null || name!.trim().isEmpty) && !hasPosition;

  Map<String, Object?> toJson() => {
        if (name != null && name!.trim().isNotEmpty) 'destinationName': name!.trim(),
        if (hasPosition) 'destinationLat': lat,
        if (hasPosition) 'destinationLng': lng,
      };
}

class TripMember {
  const TripMember({
    required this.userId,
    required this.role,
    required this.joinedAt,
    this.name,
    this.vehicleType,
    this.vehicleLabel,
    this.avatarColor,
    this.leftAt,
  });

  final String userId;
  final String? name;
  final VehicleType? vehicleType;
  final String? vehicleLabel;
  final String? avatarColor;
  final MemberRole role;
  final DateTime joinedAt;
  final DateTime? leftAt;

  bool get isOwner => role == MemberRole.owner;

  factory TripMember.fromJson(Map<String, Object?> json) => TripMember(
        userId: Json.string(json, 'userId'),
        name: Json.stringOrNull(json, 'name'),
        vehicleType: VehicleType.fromWire(Json.stringOrNull(json, 'vehicleType')),
        vehicleLabel: Json.stringOrNull(json, 'vehicleLabel'),
        avatarColor: Json.stringOrNull(json, 'avatarColor'),
        role: MemberRole.fromWire(Json.stringOrNull(json, 'role')),
        joinedAt: Json.iso(json, 'joinedAt'),
        leftAt: Json.isoOrNull(json, 'leftAt'),
      );
}

/// `TripDto`: details incl. members (current members for ACTIVE trips, everyone who took part for ENDED ones).
class Trip {
  const Trip({
    required this.id,
    required this.name,
    required this.code,
    required this.status,
    required this.ownerId,
    required this.destination,
    required this.createdAt,
    required this.members,
    this.endedAt,
  });

  final String id;
  final String name;

  /// 6-character join code (A-Z / 2-9 without O, I, 0, 1).
  final String code;
  final TripStatus status;
  final String ownerId;
  final Destination destination;
  final DateTime createdAt;
  final DateTime? endedAt;
  final List<TripMember> members;

  bool get isActive => status == TripStatus.active;

  bool isOwnedBy(String? userId) => userId != null && ownerId == userId;

  TripMember? member(String userId) {
    for (final m in members) {
      if (m.userId == userId) {
        return m;
      }
    }
    return null;
  }

  factory Trip.fromJson(Map<String, Object?> json) => Trip(
        id: Json.string(json, 'id'),
        name: Json.string(json, 'name'),
        code: Json.string(json, 'code'),
        status: TripStatus.fromWire(Json.stringOrNull(json, 'status')),
        ownerId: Json.string(json, 'ownerId'),
        destination: Destination(
          name: Json.stringOrNull(json, 'destinationName'),
          lat: Json.doubleOrNull(json, 'destinationLat'),
          lng: Json.doubleOrNull(json, 'destinationLng'),
        ),
        createdAt: Json.iso(json, 'createdAt'),
        endedAt: Json.isoOrNull(json, 'endedAt'),
        members: [
          for (final m in (json['members'] as List<Object?>?) ?? const <Object?>[])
            TripMember.fromJson(Json.object(m, 'members[]')),
        ],
      );
}

/// `TripSummaryDto` used by the history list (no join code, no member count).
class TripSummary {
  const TripSummary({
    required this.id,
    required this.name,
    required this.status,
    required this.ownerId,
    required this.createdAt,
    this.destinationName,
    this.endedAt,
  });

  final String id;
  final String name;
  final TripStatus status;
  final String ownerId;
  final String? destinationName;
  final DateTime createdAt;
  final DateTime? endedAt;

  factory TripSummary.fromJson(Map<String, Object?> json) => TripSummary(
        id: Json.string(json, 'id'),
        name: Json.string(json, 'name'),
        status: TripStatus.fromWire(Json.stringOrNull(json, 'status')),
        ownerId: Json.string(json, 'ownerId'),
        destinationName: Json.stringOrNull(json, 'destinationName'),
        createdAt: Json.iso(json, 'createdAt'),
        endedAt: Json.isoOrNull(json, 'endedAt'),
      );
}

/// `PageResponse<T>`.
class PageResult<T> {
  const PageResult({required this.items, required this.page, required this.totalElements, required this.last});

  final List<T> items;
  final int page;
  final int totalElements;
  final bool last;

  factory PageResult.fromJson(Map<String, Object?> json, T Function(Map<String, Object?>) item) => PageResult(
        items: [
          for (final e in (json['content'] as List<Object?>?) ?? const <Object?>[]) item(Json.object(e, 'content[]')),
        ],
        page: Json.intOrNull(json, 'page') ?? 0,
        totalElements: Json.intOrNull(json, 'totalElements') ?? 0,
        last: Json.boolOr(json, 'last', fallback: true),
      );
}
