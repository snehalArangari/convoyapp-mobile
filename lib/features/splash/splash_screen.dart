import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error/error_text.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_controller.dart';

/// Restores the stored session (refreshing the access token if needed). The router leaves this screen as soon as the
/// auth status is known; on a network error without a cached profile it shows a retry button.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    setState(() => _error = null);
    try {
      await ref.read(authControllerProvider.notifier).bootstrap();
    } on Object catch (e) {
      if (mounted) {
        setState(() => _error = e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.two_wheeler, size: 96, color: theme.colorScheme.primary, semanticLabel: l10n.appTitle),
              const SizedBox(height: 16),
              Text(l10n.appTitle, style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(l10n.splashTagline, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 32),
              if (_error == null)
                const CircularProgressIndicator()
              else ...[
                Text(ErrorText.of(l10n, _error!), textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _bootstrap,
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.commonRetry),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
