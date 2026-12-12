import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_sizes.dart';
import '../../l10n/app_localizations.dart';
import 'voice_controller.dart';

/// The big push-to-talk button (104 dp, glove friendly).
///
/// * Hold mode (default): talking starts after the finger has been down for [minHold] (150 ms, ignores accidental
///   brushes) and stops on release.
/// * Toggle mode: tap to start, tap again to stop.
/// Haptics on start and stop. Raw pointer events are used (not long-press gestures) so it reacts immediately.
class PushToTalkButton extends StatefulWidget {
  const PushToTalkButton({
    super.key,
    required this.phase,
    required this.onStart,
    required this.onStop,
    required this.onRetry,
    required this.onAllowMicrophone,
    this.toggleMode = false,
    this.floorBusyName,
    this.minHold = const Duration(milliseconds: 150),
  });

  final VoicePhase phase;
  final bool toggleMode;

  /// Someone else holds the floor (exclusive-talk mode).
  final String? floorBusyName;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onRetry;
  final VoidCallback onAllowMicrophone;
  final Duration minHold;

  @override
  State<PushToTalkButton> createState() => _PushToTalkButtonState();
}

class _PushToTalkButtonState extends State<PushToTalkButton> {
  Timer? _holdTimer;
  bool _started = false;

  bool get _talking => widget.phase == VoicePhase.talking;

  bool get _canTalk => widget.phase == VoicePhase.ready || _talking;

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  void _start() {
    _started = true;
    unawaited(HapticFeedback.heavyImpact());
    widget.onStart();
  }

  void _stop() {
    _started = false;
    unawaited(HapticFeedback.lightImpact());
    widget.onStop();
  }

  void _onDown(PointerDownEvent _) {
    if (!_canTalk || widget.toggleMode) {
      return;
    }
    _holdTimer?.cancel();
    _holdTimer = Timer(widget.minHold, _start);
  }

  void _onUp() {
    _holdTimer?.cancel();
    if (widget.toggleMode) {
      return; // handled by onTap
    }
    if (_started) {
      _stop();
    }
  }

  void _onTap() {
    switch (widget.phase) {
      case VoicePhase.unavailable || VoicePhase.idle:
        widget.onRetry();
      case VoicePhase.needsPermission:
        widget.onAllowMicrophone();
      case VoicePhase.ready when widget.toggleMode:
        _start();
      case VoicePhase.talking when widget.toggleMode:
        _stop();
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (IconData icon, Color bg, Color fg, String label) = switch (widget.phase) {
      VoicePhase.talking => (Icons.mic, const Color(0xFFD32F2F), Colors.white, widget.toggleMode ? l10n.pttTapToStop : l10n.pttTalking),
      VoicePhase.ready when widget.floorBusyName != null =>
        (Icons.hearing, scheme.secondaryContainer, scheme.onSecondaryContainer, l10n.pttFloorBusy(widget.floorBusyName!)),
      VoicePhase.ready => (Icons.mic_none, scheme.primary, scheme.onPrimary, widget.toggleMode ? l10n.pttTapToTalk : l10n.pttHoldToTalk),
      VoicePhase.connecting || VoicePhase.idle => (Icons.sync, scheme.surfaceContainerHighest, scheme.onSurfaceVariant, l10n.pttConnecting),
      VoicePhase.mutedByOwner => (Icons.mic_off, scheme.surfaceContainerHighest, scheme.onSurfaceVariant, l10n.pttMutedByOwner),
      VoicePhase.needsPermission => (Icons.mic_external_on, scheme.tertiaryContainer, scheme.onTertiaryContainer, l10n.pttAllowMic),
      VoicePhase.unavailable => (Icons.cloud_off, scheme.errorContainer, scheme.onErrorContainer, '${l10n.pttUnavailable} · ${l10n.pttRetry}'),
      VoicePhase.disabled => (Icons.voice_over_off, scheme.surfaceContainerHighest, scheme.onSurfaceVariant, l10n.pttDisabled),
      VoicePhase.ended => (Icons.voice_over_off, scheme.surfaceContainerHighest, scheme.onSurfaceVariant, l10n.pttEnded),
    };
    final busy = widget.phase == VoicePhase.connecting || widget.phase == VoicePhase.idle;

    return Semantics(
      button: true,
      enabled: _canTalk || widget.phase == VoicePhase.unavailable || widget.phase == VoicePhase.needsPermission,
      label: '${l10n.pttButtonLabel}. $label',
      // screen-reader users get toggle behaviour (double tap = start / stop)
      onTap: _canTalk ? () => _talking ? _stop() : _start() : _onTap,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Listener(
            onPointerDown: _onDown,
            onPointerUp: (_) => _onUp(),
            onPointerCancel: (_) => _onUp(),
            child: GestureDetector(
              onTap: _onTap,
              child: AnimatedContainer(
                key: const Key('pttButton'),
                duration: const Duration(milliseconds: 120),
                width: AppSizes.pttButton,
                height: AppSizes.pttButton,
                decoration: BoxDecoration(
                  color: bg,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: (_talking ? const Color(0xFFD32F2F) : Colors.black).withValues(alpha: _talking ? 0.6 : 0.3),
                      blurRadius: _talking ? 24 : 10,
                      spreadRadius: _talking ? 6 : 1,
                    ),
                  ],
                  border: Border.all(color: Colors.white, width: 4),
                ),
                child: busy
                    ? Padding(padding: const EdgeInsets.all(32), child: CircularProgressIndicator(color: fg, strokeWidth: 4))
                    : Icon(icon, size: 52, color: fg),
              ),
            ),
          ),
          const SizedBox(height: AppSizes.gapXs),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(12)),
            child: Text(
              label,
              key: const Key('pttLabel'),
              style: const TextStyle(color: Colors.white, fontSize: AppSizes.mapMinFont, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
