import '../../core/utils/geo.dart';
import 'user.dart';

/// Server-side presence: ONLINE (update < 30 s), STALE (< 2 min), OFFLINE.
enum PresenceStatus {
  online,
  stale,
  offline;

  static PresenceStatus fromWire(String? v) => switch (v) {
        'ONLINE' => PresenceStatus.online,
        'STALE' => PresenceStatus.stale,
        _ => PresenceStatus.offline,
      };
}

enum AlertType {
  leftBehind,
  stopped,
  lowBattery,
  backOnTrack,
  unknown;

  static AlertType fromWire(String? v) => switch (v) {
        'LEFT_BEHIND' => AlertType.leftBehind,
        'STOPPED' => AlertType.stopped,
        'LOW_BATTERY' => AlertType.lowBattery,
        'BACK_ON_TRACK' => AlertType.backOnTrack,
        _ => AlertType.unknown,
      };
}

/// A rider on the live map.
class LiveMember {
  const LiveMember({
    required this.userId,
    required this.status,
    this.name,
    this.vehicleType,
    this.avatarColor,
    this.position,
    this.speed,
    this.heading,
    this.batteryPercent,
    this.lastUpdate,
    this.speaking = false,
  });

  final String userId;
  final String? name;
  final VehicleType? vehicleType;
  final String? avatarColor;

  /// Null until the member shares a location.
  final GeoPoint? position;

  /// m/s.
  final double? speed;

  /// Degrees clockwise from north.
  final double? heading;
  final int? batteryPercent;
  final DateTime? lastUpdate;
  final PresenceStatus status;
  final bool speaking;

  LiveMember copyWith({
    String? name,
    VehicleType? vehicleType,
    String? avatarColor,
    GeoPoint? position,
    double? speed,
    double? heading,
    int? batteryPercent,
    DateTime? lastUpdate,
    PresenceStatus? status,
    bool? speaking,
  }) =>
      LiveMember(
        userId: userId,
        name: name ?? this.name,
        vehicleType: vehicleType ?? this.vehicleType,
        avatarColor: avatarColor ?? this.avatarColor,
        position: position ?? this.position,
        speed: speed ?? this.speed,
        heading: heading ?? this.heading,
        batteryPercent: batteryPercent ?? this.batteryPercent,
        lastUpdate: lastUpdate ?? this.lastUpdate,
        status: status ?? this.status,
        speaking: speaking ?? this.speaking,
      );
}

/// An ALERT received over the live channel, with a local id for banner dismissal.
class LiveAlert {
  const LiveAlert({
    required this.id,
    required this.type,
    required this.userId,
    required this.message,
    required this.receivedAt,
    this.distanceMeters,
  });

  final int id;
  final AlertType type;
  final String userId;

  /// Server text without the rider's name (e.g. "2.4 km away from the group"); the UI composes its own sentence.
  final String message;
  final int? distanceMeters;
  final DateTime receivedAt;
}

/// One location fix sent by this device (LOCATION_UPDATE / REST fallback body).
class LocationFix {
  const LocationFix({
    required this.lat,
    required this.lng,
    required this.timestamp,
    this.speed,
    this.heading,
    this.accuracy,
    this.batteryPercent,
  });

  final double lat;
  final double lng;
  final double? speed;
  final double? heading;
  final double? accuracy;
  final int? batteryPercent;

  /// When the fix was taken on the device (becomes clientTimestamp, epoch ms).
  final DateTime timestamp;

  /// The backend rejects clientTimestamp older than 60 s.
  bool isFreshAt(DateTime now) => now.difference(timestamp) < const Duration(seconds: 55);

  Map<String, Object?> toJson() => {
        'lat': lat,
        'lng': lng,
        if (speed != null) 'speed': speed! < 0 ? 0 : speed,
        if (heading != null && heading! >= 0) 'heading': heading! % 360,
        if (accuracy != null) 'accuracy': accuracy,
        if (batteryPercent != null) 'batteryPercent': batteryPercent,
        'clientTimestamp': timestamp.millisecondsSinceEpoch,
      };
}
