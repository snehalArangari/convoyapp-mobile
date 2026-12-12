import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error/error_text.dart';
import '../../core/theme/app_sizes.dart';
import '../../domain/entities/trip.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import 'join_code.dart';
import 'trip_providers.dart';

/// 6-character code entry: uppercase, only valid characters, friendly hint for O / 0 / I / 1.
class JoinTripScreen extends ConsumerStatefulWidget {
  const JoinTripScreen({super.key, this.onJoined});

  /// Overrides the default navigation (trip details) - used by tests.
  final void Function(Trip trip)? onJoined;

  @override
  ConsumerState<JoinTripScreen> createState() => _JoinTripScreenState();
}

class _JoinTripScreenState extends ConsumerState<JoinTripScreen> {
  final _controller = TextEditingController();
  late final JoinCodeFormatter _formatter;
  bool _busy = false;
  bool _showConfusableHint = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _formatter = JoinCodeFormatter(
      onRejectedConfusable: () {
        if (!_showConfusableHint) {
          setState(() => _showConfusableHint = true);
        }
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _controller.text;
    if (!JoinCode.isValid(code) || _busy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final trip = await ref.read(tripActionsProvider).join(code);
      unawaited(HapticFeedback.mediumImpact());
      if (!mounted) {
        return;
      }
      if (widget.onJoined != null) {
        widget.onJoined!(trip);
      } else {
        context.go(AppRoutes.tripDetailsOf(trip.id));
      }
    } on Object catch (e) {
      if (mounted) {
        unawaited(HapticFeedback.heavyImpact());
        setState(() => _error = ErrorText.of(l10n, e));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final complete = JoinCode.isValid(_controller.text);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.joinTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
            child: ListView(
              padding: const EdgeInsets.all(AppSizes.gapL),
              children: [
                Text(l10n.joinSubtitle, style: theme.textTheme.bodyLarge),
                const SizedBox(height: AppSizes.gapL),
                TextField(
                  key: const Key('joinCodeField'),
                  controller: _controller,
                  enabled: !_busy,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  textCapitalization: TextCapitalization.characters,
                  keyboardType: TextInputType.visiblePassword, // no autocorrect / suggestions
                  autocorrect: false,
                  enableSuggestions: false,
                  inputFormatters: [_formatter],
                  style: theme.textTheme.displaySmall?.copyWith(letterSpacing: 10, fontFamily: 'monospace'),
                  decoration: InputDecoration(
                    labelText: l10n.joinCodeLabel,
                    hintText: 'K7MX2Q',
                    errorText: _error,
                    errorMaxLines: 3,
                    helperText: _showConfusableHint ? l10n.joinConfusableHint : null,
                    helperMaxLines: 3,
                  ),
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _join(),
                ),
                const SizedBox(height: AppSizes.gapL),
                FilledButton(
                  key: const Key('joinButton'),
                  onPressed: complete && !_busy ? _join : null,
                  child: _busy
                      ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
                      : Text(l10n.joinSubmit),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
