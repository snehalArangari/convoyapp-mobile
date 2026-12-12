import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_sizes.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/member_avatar.dart';
import '../../domain/entities/live.dart';
import '../../l10n/app_localizations.dart';
import 'member_view.dart';

/// The riders list in the draggable bottom sheet: distance from me, speed, battery, presence and who is speaking.
class MemberSheetContent extends StatelessWidget {
  const MemberSheetContent({
    super.key,
    required this.members,
    required this.scrollController,
    required this.onTapMember,
    required this.now,
    this.onLongPressMember,
    this.selectedUserId,
  });

  final List<MemberView> members;
  final ScrollController scrollController;
  final void Function(MemberView view) onTapMember;
  final void Function(MemberView view)? onLongPressMember;
  final String? selectedUserId;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final speaking = members.where((m) => m.member.speaking).map((m) => m.isMe ? l10n.liveYou : (m.member.name ?? l10n.unnamedRider));
    return ListView(
      controller: scrollController,
      padding: EdgeInsets.zero,
      children: [
        Center(
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: AppSizes.gapS),
            width: 40,
            height: 5,
            decoration: BoxDecoration(color: theme.colorScheme.outline, borderRadius: BorderRadius.circular(3)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.gapM),
          child: Row(children: [
            Text(l10n.liveRiders(members.length), style: theme.textTheme.titleLarge),
            const Spacer(),
            if (speaking.isNotEmpty)
              Flexible(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.record_voice_over, color: Color(0xFF00C853)),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(speaking.join(', '),
                        overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium),
                  ),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: AppSizes.gapS),
        for (final v in members)
          _MemberTile(
            view: v,
            now: now,
            selected: v.member.userId == selectedUserId,
            onTap: () => onTapMember(v),
            onLongPress: onLongPressMember == null ? null : () => onLongPressMember!(v),
          ),
        const SizedBox(height: 140), // room for the push-to-talk button
      ],
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.view, required this.now, required this.selected, required this.onTap, this.onLongPress});

  final MemberView view;
  final DateTime now;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final m = view.member;
    final name = view.isMe ? '${m.name ?? l10n.unnamedRider} (${l10n.liveYou})' : (m.name ?? l10n.unnamedRider);
    final status = switch (m.status) {
      PresenceStatus.online => l10n.liveStatusOnline,
      PresenceStatus.stale => l10n.liveStatusStale,
      PresenceStatus.offline => l10n.liveStatusOffline,
    };
    final details = <String>[
      if (view.distanceFromMe != null) l10n.liveAway(Format.distance(view.distanceFromMe!)),
      if (view.speedKmh != null && !view.isFaded) l10n.liveSpeed(view.speedKmh!),
      if (view.isFaded) l10n.liveLastSeen(relativeAgo(l10n, m.lastUpdate, now)) else status,
    ];
    final battery = m.batteryPercent;
    return Semantics(
      button: true,
      label: l10n.liveFocusRider(name),
      child: ListTile(
        key: Key('member-${m.userId}'),
        selected: selected,
        minVerticalPadding: 10,
        onTap: onTap,
        onLongPress: onLongPress,
        leading: Stack(clipBehavior: Clip.none, children: [
          if (m.speaking)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF00C853), width: 4),
                ),
              ),
            ),
          MemberAvatar(name: m.name, colorHex: m.avatarColor, vehicleType: m.vehicleType, faded: view.isFaded),
        ]),
        title: Text(name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text(details.join(' · '), style: theme.textTheme.bodyLarge),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (m.speaking) Icon(Icons.graphic_eq, color: const Color(0xFF00C853), semanticLabel: l10n.liveSpeaking),
            if (battery != null)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(
                  battery < 15 ? Icons.battery_alert : (battery < 50 ? Icons.battery_3_bar : Icons.battery_full),
                  size: 20,
                  color: battery < 15 ? theme.colorScheme.error : null,
                ),
                Text('$battery%', style: theme.textTheme.bodyLarge),
              ]),
          ],
        ),
      ),
    );
  }
}
