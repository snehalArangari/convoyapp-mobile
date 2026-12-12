import '../../core/utils/geo.dart';
import '../../data/ws/live_protocol.dart';
import '../../data/ws/live_socket.dart';
import '../../domain/entities/live.dart';

/// Current floor holder (exclusive-talk mode).
class FloorHolder {
  const FloorHolder({required this.userId, required this.expiresAt, this.name});

  final String userId;
  final String? name;
  final DateTime expiresAt;
}

/// Everything the live map shows, rebuilt from SNAPSHOT and kept current by incremental events.
class LiveTripState {
  const LiveTripState({
    required this.tripId,
    this.link = const LiveLinkStatus(LiveLinkState.connecting),
    this.members = const {},
    this.alerts = const [],
    this.floor,
    this.terminal,
    this.hasSnapshot = false,
    this.nextAlertId = 1,
  });

  final String tripId;
  final LiveLinkStatus link;

  /// userId -> member, in SNAPSHOT order (owner / earliest joiner first).
  final Map<String, LiveMember> members;

  /// Unacknowledged alerts, newest last (bounded).
  final List<LiveAlert> alerts;
  final FloorHolder? floor;

  /// Set once the trip is over for this user (ended, removed, left, ...): the UI leaves the map.
  final LiveTerminalReason? terminal;

  /// False until the first SNAPSHOT: the UI shows a loading state instead of an empty map.
  final bool hasSnapshot;
  final int nextAlertId;

  List<LiveMember> get memberList => members.values.toList(growable: false);

  Set<String> get speaking => {for (final m in members.values) if (m.speaking) m.userId};

  LiveTripState copyWith({
    LiveLinkStatus? link,
    Map<String, LiveMember>? members,
    List<LiveAlert>? alerts,
    FloorHolder? floor,
    bool clearFloor = false,
    LiveTerminalReason? terminal,
    bool? hasSnapshot,
    int? nextAlertId,
  }) =>
      LiveTripState(
        tripId: tripId,
        link: link ?? this.link,
        members: members ?? this.members,
        alerts: alerts ?? this.alerts,
        floor: clearFloor ? null : (floor ?? this.floor),
        terminal: terminal ?? this.terminal,
        hasSnapshot: hasSnapshot ?? this.hasSnapshot,
        nextAlertId: nextAlertId ?? this.nextAlertId,
      );
}

/// Pure state transitions for live events.
abstract final class LiveReducer {
  static const maxAlerts = 5;

  static LiveTripState apply(LiveTripState s, LiveEvent event, {required DateTime now}) {
    switch (event) {
      case SnapshotEvent(:final members):
        // Rebuild from scratch (after every (re)connect), keeping who is speaking: that is not part of SNAPSHOT.
        final speaking = s.speaking;
        return s.copyWith(
          hasSnapshot: true,
          members: {for (final m in members) m.userId: speaking.contains(m.userId) ? m.copyWith(speaking: true) : m},
        );

      case final MemberLocationEvent e:
        final existing = s.members[e.userId] ?? LiveMember(userId: e.userId, status: PresenceStatus.online);
        return _put(
          s,
          existing.copyWith(
            position: e.position,
            speed: e.speed,
            heading: e.heading,
            batteryPercent: e.batteryPercent,
            lastUpdate: e.serverTimestamp,
            status: PresenceStatus.online,
          ),
        );

      case MembershipEvent(change: MembershipChange.joined, :final userId, :final name):
        if (s.members.containsKey(userId)) {
          return s;
        }
        return _put(s, LiveMember(userId: userId, name: name, status: PresenceStatus.offline));

      case MembershipEvent(:final userId):
        final next = Map.of(s.members)..remove(userId);
        final floorGone = s.floor?.userId == userId;
        return s.copyWith(members: next, clearFloor: floorGone);

      case MemberStatusEvent(:final userId, :final status):
        final m = s.members[userId];
        return m == null ? s : _put(s, m.copyWith(status: status));

      case final AlertEvent e:
        final alert = LiveAlert(
          id: s.nextAlertId,
          type: e.type,
          userId: e.userId,
          message: e.message,
          distanceMeters: e.distanceMeters,
          receivedAt: now,
        );
        final alerts = [...s.alerts, alert];
        return s.copyWith(
          alerts: alerts.length > maxAlerts ? alerts.sublist(alerts.length - maxAlerts) : alerts,
          nextAlertId: s.nextAlertId + 1,
        );

      case SpeakingEvent(:final userId, :final speaking):
        final m = s.members[userId];
        return m == null ? s : _put(s, m.copyWith(speaking: speaking));

      case final FloorTakenEvent e:
        return s.copyWith(floor: FloorHolder(userId: e.userId, name: e.name, expiresAt: e.expiresAt));

      case FloorReleasedEvent(:final userId):
        return s.floor?.userId == userId ? s.copyWith(clearFloor: true) : s;

      case TripEndedEvent():
        return s.copyWith(terminal: LiveTerminalReason.tripEnded);

      case PongEvent() || ServerErrorEvent() || UnknownEvent():
        return s;
    }
  }

  /// Applies this device's own fix locally (the server never echoes our updates back).
  static LiveTripState applyOwnFix(LiveTripState s, String myUserId, LocationFix fix) {
    final me = s.members[myUserId];
    if (me == null) {
      return s;
    }
    return _put(
      s,
      me.copyWith(
        position: GeoPoint(fix.lat, fix.lng),
        speed: fix.speed,
        heading: fix.heading,
        batteryPercent: fix.batteryPercent,
        lastUpdate: fix.timestamp.toUtc(),
        status: PresenceStatus.online,
      ),
    );
  }

  static LiveTripState dismissAlert(LiveTripState s, int alertId) =>
      s.copyWith(alerts: s.alerts.where((a) => a.id != alertId).toList());

  static LiveTripState _put(LiveTripState s, LiveMember m) => s.copyWith(members: {...s.members, m.userId: m});
}
