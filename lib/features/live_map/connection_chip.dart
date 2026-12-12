import 'package:material_ui/material_ui.dart';

import '../../data/ws/live_socket.dart';
import '../../l10n/app_localizations.dart';

/// Connected / Reconnecting / Offline, readable at a glance (colour + icon + text).
class ConnectionChip extends StatelessWidget {
  const ConnectionChip({super.key, required this.link});

  final LiveLinkStatus link;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (label, icon, color) = switch (link.state) {
      LiveLinkState.connected => (l10n.liveConnected, Icons.wifi, const Color(0xFF2E7D32)),
      LiveLinkState.connecting => (l10n.liveConnecting, Icons.sync, const Color(0xFFEF6C00)),
      LiveLinkState.reconnecting => (l10n.liveReconnecting, Icons.sync_problem, const Color(0xFFEF6C00)),
      LiveLinkState.offline => (l10n.liveOffline, Icons.wifi_off, const Color(0xFF616161)),
      LiveLinkState.closed => (l10n.liveClosed, Icons.link_off, const Color(0xFFC62828)),
    };
    return Semantics(
      liveRegion: true,
      label: label,
      excludeSemantics: true,
      child: Container(
        key: const Key('connectionChip'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: Colors.white),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}
