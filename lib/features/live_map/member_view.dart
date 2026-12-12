import '../../core/utils/geo.dart';
import '../../domain/entities/live.dart';
import '../../l10n/app_localizations.dart';

/// A rider as the map UI shows it (pure, unit-tested).
class MemberView {
  const MemberView({required this.member, required this.isMe, this.distanceFromMe});

  final LiveMember member;
  final bool isMe;

  /// Metres between this rider and me (null if either position is unknown, or this is me).
  final double? distanceFromMe;

  /// STALE / OFFLINE riders are drawn faded with "last seen".
  bool get isFaded => member.status != PresenceStatus.online;

  int? get speedKmh => member.speed == null ? null : (member.speed! * 3.6).round();

  /// Me first, then by distance (riders without position last), then by name.
  static List<MemberView> build(Iterable<LiveMember> members, String? myUserId) {
    final me = members.where((m) => m.userId == myUserId).firstOrNull;
    final myPos = me?.position;
    final views = [
      for (final m in members)
        MemberView(
          member: m,
          isMe: m.userId == myUserId,
          distanceFromMe:
              m.userId == myUserId || myPos == null || m.position == null ? null : Geo.distanceMeters(myPos, m.position!),
        ),
    ];
    views.sort((a, b) {
      if (a.isMe != b.isMe) {
        return a.isMe ? -1 : 1;
      }
      final da = a.distanceFromMe;
      final db = b.distanceFromMe;
      if (da != null && db != null && da != db) {
        return da.compareTo(db);
      }
      if ((da == null) != (db == null)) {
        return da == null ? 1 : -1;
      }
      return (a.member.name ?? '').compareTo(b.member.name ?? '');
    });
    return views;
  }
}

/// "just now", "45 s ago", "3 min ago", "2 h ago".
String relativeAgo(AppLocalizations l10n, DateTime? time, DateTime now) {
  if (time == null) {
    return l10n.liveWaitingForLocation;
  }
  final d = now.difference(time);
  if (d.inSeconds < 10) {
    return l10n.relJustNow;
  }
  if (d.inSeconds < 60) {
    return l10n.relSecondsAgo(d.inSeconds);
  }
  if (d.inMinutes < 60) {
    return l10n.relMinutesAgo(d.inMinutes);
  }
  return l10n.relHoursAgo(d.inHours);
}
