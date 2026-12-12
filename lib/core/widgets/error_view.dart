import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../error/error_text.dart';
import '../theme/app_sizes.dart';

/// Friendly error message with a retry button.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry, this.compact = false});

  final Object error;
  final VoidCallback onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final message = Text(ErrorText.of(l10n, error), style: theme.textTheme.bodyLarge, textAlign: TextAlign.center);
    final retry = OutlinedButton.icon(
      onPressed: onRetry,
      icon: const Icon(Icons.refresh),
      label: Text(l10n.commonRetry),
    );
    if (compact) {
      return Row(
        children: [
          Expanded(child: message),
          const SizedBox(width: AppSizes.gapS),
          retry,
        ],
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.gapL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 48, color: theme.colorScheme.outline),
            const SizedBox(height: AppSizes.gapM),
            message,
            const SizedBox(height: AppSizes.gapM),
            retry,
          ],
        ),
      ),
    );
  }
}
