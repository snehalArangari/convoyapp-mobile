import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error/error_text.dart';
import '../../core/network/token_refresher.dart';
import '../../core/theme/app_sizes.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import 'auth_controller.dart';
import 'login_flow.dart';
import 'phone_number.dart';

class PhoneScreen extends ConsumerStatefulWidget {
  const PhoneScreen({super.key});

  @override
  ConsumerState<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends ConsumerState<PhoneScreen> {
  final _controller = TextEditingController();
  CountryCode _country = CountryCode.india;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _valid => PhoneNumber.isValid(_country, _controller.text);

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (!_valid) {
      setState(() => _error = l10n.loginPhoneInvalid);
      return;
    }
    final phone = PhoneNumber.toE164(_country, _controller.text);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).requestOtp(phone);
      ref.read(pendingLoginProvider.notifier).set(PendingLogin(phone: phone, codeSentAt: DateTime.now()));
      if (mounted) {
        await context.push(AppRoutes.otp);
      }
    } on Object catch (e) {
      if (mounted) {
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
    final expired = ref.watch(authControllerProvider).endReason == SessionEndReason.expired;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
            child: ListView(
              padding: const EdgeInsets.all(AppSizes.gapL),
              children: [
                if (expired) ...[
                  Card(
                    color: theme.colorScheme.secondaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSizes.gapM),
                      child: Text(l10n.loginSessionExpired),
                    ),
                  ),
                  const SizedBox(height: AppSizes.gapL),
                ],
                Text(l10n.loginTitle, style: theme.textTheme.headlineMedium),
                const SizedBox(height: AppSizes.gapS),
                Text(l10n.loginSubtitle, style: theme.textTheme.bodyLarge),
                const SizedBox(height: AppSizes.gapL),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 120,
                      child: DropdownButtonFormField<CountryCode>(
                        initialValue: _country,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: l10n.loginCountry),
                        items: [
                          for (final c in CountryCode.all)
                            DropdownMenuItem(value: c, child: Text('${c.iso} ${c.dialCode}')),
                        ],
                        onChanged: _busy ? null : (c) => setState(() => _country = c ?? _country),
                      ),
                    ),
                    const SizedBox(width: AppSizes.gapS),
                    Expanded(
                      child: TextField(
                        key: const Key('phoneField'),
                        controller: _controller,
                        enabled: !_busy,
                        autofocus: true,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.telephoneNumberNational],
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[\d ]')),
                          LengthLimitingTextInputFormatter(16),
                        ],
                        style: theme.textTheme.titleLarge,
                        decoration: InputDecoration(
                          labelText: l10n.loginPhoneLabel,
                          hintText: l10n.loginPhoneHint,
                          errorText: _error,
                          errorMaxLines: 3,
                        ),
                        onChanged: (_) => setState(() => _error = null),
                        onSubmitted: (_) => _submit(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.gapL),
                FilledButton(
                  key: const Key('sendCodeButton'),
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
                      : Text(l10n.loginSendCode),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
