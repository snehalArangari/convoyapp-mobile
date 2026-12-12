import 'dart:convert';

import '../../core/utils/geo.dart';
import '../../core/utils/json.dart';
import '../../domain/entities/live.dart';
import '../../domain/entities/user.dart';

/// Server -> client messages of `/ws/v1/trips/{tripId}/live` (JSON with a "type" field; timestamps are epoch ms).
sealed class LiveEvent {
  const LiveEvent();
}

class SnapshotEvent extends LiveEvent {
  const SnapshotEvent(this.members);

  final List<LiveMember> members;
}

class MemberLocationEvent extends LiveEvent {
  const MemberLocationEvent({
    required this.userId,
    required this.position,
    required this.serverTimestamp,
    this.speed,
    this.heading,
    this.batteryPercent,
  });

  final String userId;
  final GeoPoint position;
  final double? speed;
  final double? heading;
  final int? batteryPercent;
  final DateTime serverTimestamp;
}

enum MembershipChange { joined, left, removed }

class MembershipEvent extends LiveEvent {
  const MembershipEvent(this.change, this.userId, this.name);

  final MembershipChange change;
  final String userId;
  final String? name;
}

class MemberStatusEvent extends LiveEvent {
  const MemberStatusEvent(this.userId, this.status);

  final String userId;
  final PresenceStatus status;
}

class AlertEvent extends LiveEvent {
  const AlertEvent({required this.type, required this.userId, required this.message, this.distanceMeters});

  final AlertType type;
  final String userId;
  final String message;
  final int? distanceMeters;
}

class TripEndedEvent extends LiveEvent {
  const TripEndedEvent();
}

class SpeakingEvent extends LiveEvent {
  const SpeakingEvent({required this.userId, required this.speaking, this.name});

  final String userId;
  final String? name;
  final bool speaking;
}

class FloorTakenEvent extends LiveEvent {
  const FloorTakenEvent({required this.userId, required this.expiresAt, this.name});

  final String userId;
  final String? name;
  final DateTime expiresAt;
}

class FloorReleasedEvent extends LiveEvent {
  const FloorReleasedEvent({required this.userId, this.reason});

  final String userId;

  /// RELEASED | EXPIRED | LEFT.
  final String? reason;
}

class PongEvent extends LiveEvent {
  const PongEvent();
}

class ServerErrorEvent extends LiveEvent {
  const ServerErrorEvent(this.code, this.message);

  final String code;
  final String? message;
}

/// A type this app version does not know (forward compatibility: ignored, not an error).
class UnknownEvent extends LiveEvent {
  const UnknownEvent(this.type);

  final String type;
}

abstract final class LiveProtocol {
  /// Parses one frame. Throws [FormatException] for invalid JSON or a known type with bad fields.
  static LiveEvent parse(String frame) {
    final decoded = jsonDecode(frame);
    final json = Json.object(decoded, 'frame');
    final type = Json.stringOrNull(json, 'type') ?? '';
    return switch (type) {
      'SNAPSHOT' => SnapshotEvent([
          for (final m in (json['members'] as List<Object?>?) ?? const <Object?>[]) _member(Json.object(m, 'members[]')),
        ]),
      'MEMBER_LOCATION' => MemberLocationEvent(
          userId: Json.string(json, 'userId'),
          position: GeoPoint((json['lat']! as num).toDouble(), (json['lng']! as num).toDouble()),
          speed: Json.doubleOrNull(json, 'speed'),
          heading: Json.doubleOrNull(json, 'heading'),
          batteryPercent: Json.intOrNull(json, 'batteryPercent'),
          serverTimestamp: Json.epochMsOrNull(json, 'serverTimestamp') ?? DateTime.now().toUtc(),
        ),
      'MEMBER_JOINED' => MembershipEvent(MembershipChange.joined, Json.string(json, 'userId'), Json.stringOrNull(json, 'name')),
      'MEMBER_LEFT' => MembershipEvent(MembershipChange.left, Json.string(json, 'userId'), Json.stringOrNull(json, 'name')),
      'MEMBER_REMOVED' =>
        MembershipEvent(MembershipChange.removed, Json.string(json, 'userId'), Json.stringOrNull(json, 'name')),
      'MEMBER_STATUS' =>
        MemberStatusEvent(Json.string(json, 'userId'), PresenceStatus.fromWire(Json.stringOrNull(json, 'status'))),
      'ALERT' => AlertEvent(
          type: AlertType.fromWire(Json.stringOrNull(json, 'alertType')),
          userId: Json.string(json, 'userId'),
          message: Json.stringOrNull(json, 'message') ?? '',
          distanceMeters: Json.intOrNull(json, 'distanceMeters'),
        ),
      'TRIP_ENDED' => const TripEndedEvent(),
      'SPEAKING_STARTED' =>
        SpeakingEvent(userId: Json.string(json, 'userId'), name: Json.stringOrNull(json, 'name'), speaking: true),
      'SPEAKING_STOPPED' =>
        SpeakingEvent(userId: Json.string(json, 'userId'), name: Json.stringOrNull(json, 'name'), speaking: false),
      'FLOOR_TAKEN' => FloorTakenEvent(
          userId: Json.string(json, 'userId'),
          name: Json.stringOrNull(json, 'name'),
          expiresAt: Json.epochMsOrNull(json, 'expiresAt') ?? DateTime.now().toUtc(),
        ),
      'FLOOR_RELEASED' =>
        FloorReleasedEvent(userId: Json.string(json, 'userId'), reason: Json.stringOrNull(json, 'reason')),
      'PONG' => const PongEvent(),
      'ERROR' => ServerErrorEvent(Json.stringOrNull(json, 'code') ?? 'ERROR', Json.stringOrNull(json, 'message')),
      _ => UnknownEvent(type),
    };
  }

  static LiveMember _member(Map<String, Object?> m) {
    final lat = Json.doubleOrNull(m, 'lat');
    final lng = Json.doubleOrNull(m, 'lng');
    return LiveMember(
      userId: Json.string(m, 'userId'),
      name: Json.stringOrNull(m, 'name'),
      vehicleType: VehicleType.fromWire(Json.stringOrNull(m, 'vehicleType')),
      avatarColor: Json.stringOrNull(m, 'avatarColor'),
      position: lat != null && lng != null ? GeoPoint(lat, lng) : null,
      speed: Json.doubleOrNull(m, 'speed'),
      heading: Json.doubleOrNull(m, 'heading'),
      batteryPercent: Json.intOrNull(m, 'batteryPercent'),
      lastUpdate: Json.epochMsOrNull(m, 'lastUpdate'),
      status: PresenceStatus.fromWire(Json.stringOrNull(m, 'status')),
    );
  }

  /// Members of `GET /trips/{id}/locations` share the SNAPSHOT member shape.
  static LiveMember memberFromJson(Map<String, Object?> json) => _member(json);

  static String locationUpdate(LocationFix fix) => jsonEncode({'type': 'LOCATION_UPDATE', ...fix.toJson()});

  static const ping = '{"type":"PING"}';
}
