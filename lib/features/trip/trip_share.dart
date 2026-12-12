import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/logging/app_logger.dart';
import '../../core/widgets/dialogs.dart';
import '../../l10n/app_localizations.dart';

/// Copy / share the join code.
abstract final class TripShare {
  static Future<void> copyCode(BuildContext context, String code) async {
    final message = AppLocalizations.of(context).codeCopied;
    await Clipboard.setData(ClipboardData(text: code));
    unawaited(HapticFeedback.selectionClick());
    if (context.mounted) {
      showMessage(context, message);
    }
  }

  static Future<void> share(BuildContext context, {required String tripName, required String code}) async {
    final l10n = AppLocalizations.of(context);
    try {
      await SharePlus.instance.share(ShareParams(text: l10n.shareMessage(tripName, code), subject: l10n.shareSubject));
    } on Object catch (e) {
      AppLogger.w('share', 'Share sheet failed', e);
      if (context.mounted) {
        await copyCode(context, code);
      }
    }
  }
}

/// Large, spaced join code with copy and share buttons.
class JoinCodeCard extends StatelessWidget {
  const JoinCodeCard({super.key, required this.code, required this.tripName});

  final String code;
  final String tripName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Semantics(
              label: l10n.createdCodeLabel(code.split('').join(' ')),
              excludeSemantics: true,
              child: SelectableText(
                code,
                key: const Key('joinCodeText'),
                textAlign: TextAlign.center,
                style: theme.textTheme.displayMedium?.copyWith(
                  letterSpacing: 8,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => TripShare.copyCode(context, code),
                    icon: const Icon(Icons.copy),
                    label: Text(l10n.copyCode),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => TripShare.share(context, tripName: tripName, code: code),
                    icon: const Icon(Icons.share),
                    label: Text(l10n.shareCode),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
