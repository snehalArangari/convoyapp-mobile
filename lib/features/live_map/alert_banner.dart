import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_sizes.dart';
import '../../core/utils/format.dart';
import '../../domain/entities/live.dart';
import '../../l10n/app_localizations.dart';

/// "Rahul is 2.3 km behind": the server's alert text has no name, so compose a full sentence from the alert type,
/// the rider's name and the numbers. Pure, unit-tested.
String alertText(AppLocalizations l10n, LiveAlert alert, {required String name, int? batteryPercent}) {
  switch (alert.type) {
    case AlertType.leftBehind:
      final d = alert.distanceMeters;
      return d == null ? l10n.alertLeftBehindNoDistance(name) : l10n.alertLeftBehind(name, Format.distance(d.toDouble()));
    case AlertType.backOnTrack:
      return l10n.alertBackOnTrack(name);
    case AlertType.stopped:
      return l10n.alertStopped(name);
    case AlertType.lowBattery:
      final percent = batteryPercent ?? _percentIn(alert.message);
      return percent == null ? l10n.alertLowBatteryNoPercent(name) : l10n.alertLowBattery(name, percent);
    case AlertType.unknown:
      return l10n.alertGeneric(name, alert.message);
  }
}

/// "Battery at 12%" -> 12.
int? _percentIn(String message) {
  final m = RegExp(r'(\d{1,3})\s*%').firstMatch(message);
  return m == null ? null : int.tryParse(m.group(1)!);
}

IconData _icon(AlertType t) => switch (t) {
      AlertType.leftBehind => Icons.directions_run,
      AlertType.backOnTrack => Icons.check_circle,
      AlertType.stopped => Icons.pause_circle,
      AlertType.lowBattery => Icons.battery_alert,
      AlertType.unknown => Icons.info,
    };

/// One alert at a time, newest first. Vibrates when it appears, dismisses itself after [autoDismiss], tap to show
/// the rider on the map.
class AlertBanner extends StatefulWidget {
  const AlertBanner({
    super.key,
    required this.alert,
    required this.text,
    required this.onDismiss,
    required this.onTap,
    this.autoDismiss = const Duration(seconds: 12),
  });

  final LiveAlert alert;
  final String text;
  final VoidCallback onDismiss;
  final VoidCallback onTap;
  final Duration autoDismiss;

  @override
  State<AlertBanner> createState() => _AlertBannerState();
}

class _AlertBannerState extends State<AlertBanner> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _announce();
  }

  @override
  void didUpdateWidget(AlertBanner old) {
    super.didUpdateWidget(old);
    if (old.alert.id != widget.alert.id) {
      _announce();
    }
  }

  void _announce() {
    final serious = widget.alert.type == AlertType.leftBehind || widget.alert.type == AlertType.stopped;
    unawaited(serious ? HapticFeedback.vibrate() : HapticFeedback.mediumImpact());
    _timer?.cancel();
    _timer = Timer(widget.autoDismiss, widget.onDismiss);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final positive = widget.alert.type == AlertType.backOnTrack;
    final bg = positive ? const Color(0xFF2E7D32) : const Color(0xFFE65100);
    return Semantics(
      liveRegion: true,
      child: Material(
        key: Key('alert-${widget.alert.id}'),
        color: bg,
        elevation: 6,
        borderRadius: BorderRadius.circular(AppSizes.radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSizes.radius),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.gapM, AppSizes.gapS, AppSizes.gapXs, AppSizes.gapS),
            child: Row(children: [
              Icon(_icon(widget.alert.type), color: Colors.white, size: 32),
              const SizedBox(width: AppSizes.gapM),
              Expanded(
                child: Text(
                  widget.text,
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: l10n.alertDismiss,
                onPressed: widget.onDismiss,
                icon: Icon(Icons.close, color: scheme.onPrimary),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
