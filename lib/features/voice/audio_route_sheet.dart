import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'voice_room.dart';

IconData audioRouteIcon(AudioRoute? r) => switch (r) {
      AudioRoute.speaker || null => Icons.volume_up,
      AudioRoute.earpiece => Icons.phone_in_talk,
      AudioRoute.bluetooth => Icons.bluetooth_audio,
      AudioRoute.wiredHeadset => Icons.headset,
    };

String audioRouteLabel(AppLocalizations l10n, AudioRoute r) => switch (r) {
      AudioRoute.speaker => l10n.routeSpeaker,
      AudioRoute.earpiece => l10n.routeEarpiece,
      AudioRoute.bluetooth => l10n.routeBluetooth,
      AudioRoute.wiredHeadset => l10n.routeWired,
    };

/// Speaker / earpiece / Bluetooth / wired selector. Returns the chosen route or null.
Future<AudioRoute?> showAudioRouteSheet(BuildContext context, {required List<AudioRoute> routes, AudioRoute? current}) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<AudioRoute>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.audioRouteTitle, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final r in routes)
            ListTile(
              minVerticalPadding: 14,
              leading: Icon(audioRouteIcon(r), size: 30),
              title: Text(audioRouteLabel(l10n, r), style: const TextStyle(fontSize: 18)),
              trailing: r == current ? const Icon(Icons.check_circle, size: 28) : null,
              onTap: () => Navigator.of(context).pop(r),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
