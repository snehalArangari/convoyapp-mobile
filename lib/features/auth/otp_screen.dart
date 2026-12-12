import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error/error_text.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_sizes.dart';
import '../../l10n/app_localizations.dart';
import 'auth_controller.dart';
import 'login_flow.dart';
import 'phone_number.dart';

/// 6-box OTP entry. A single hidden text field drives the boxes, so paste and SMS autofill work.
/// Auto-submits on the 6th digit. Resend is locked for [resendCooldown] after each send.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, this.resendCooldown = const Duration(seconds: 30)});

  final Duration resendCooldown;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  static const _length = 6;

  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _timer;
  int _secondsLeft = 0;
  bool _busy = false;
  String? _error;
  bool _locked = false; // OTP_BLOCKED: no more attempts until the block expires

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _secondsLeft = widget.resendCooldown.inSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _secondsLeft = _secondsLeft > 0 ? _secondsLeft - 1 : 0);
      if (_secondsLeft == 0) {
        t.cancel();
      }
    });
  }

  Future<void> _verify() async {
    final login = ref.read(pendingLoginProvider);
    final code = _controller.text;
    if (login == null || code.length != _length || _busy || _locked) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).verifyOtp(login.phone, code);
      ref.read(pendingLoginProvider.notifier).clear();
      unawaited(HapticFeedback.mediumImpact());
      // the router redirect takes the user to profile setup or home
    } on Object catch (e) {
      if (!mounted) {
        return;
      }
      unawaited(HapticFeedback.heavyImpact());
      setState(() {
        _error = ErrorText.of(l10n, e);
        _locked = e is ApiException && e.code == 'OTP_BLOCKED';
        _controller.clear();
      });
      _focus.requestFocus();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _resend() async {
    final login = ref.read(pendingLoginProvider);
    if (login == null || _secondsLeft > 0 || _busy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).requestOtp(login.phone);
      ref.read(pendingLoginProvider.notifier).set(PendingLogin(phone: login.phone, codeSentAt: DateTime.now()));
      _controller.clear();
      _startCooldown();
      messenger.showSnackBar(SnackBar(content: Text(l10n.otpResent)));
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
    final login = ref.watch(pendingLoginProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.otpTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
            child: ListView(
              padding: const EdgeInsets.all(AppSizes.gapL),
              children: [
                if (login != null)
                  Text(l10n.otpSentTo(PhoneNumber.pretty(login.phone)), style: theme.textTheme.titleMedium),
                TextButton(
                  onPressed: _busy ? null : () => context.pop(),
                  style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
                  child: Text(l10n.otpChangeNumber),
                ),
                const SizedBox(height: AppSizes.gapM),
                _OtpBoxes(
                  controller: _controller,
                  focusNode: _focus,
                  enabled: !_busy && !_locked,
                  hasError: _error != null,
                  label: l10n.otpFieldLabel,
                  digitLabel: l10n.otpDigitLabel,
                  onCompleted: _verify,
                  onChanged: () => setState(() => _error = null),
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSizes.gapM),
                  Text(
                    _error!,
                    key: const Key('otpError'),
                    style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.error),
                  ),
                ],
                const SizedBox(height: AppSizes.gapL),
                FilledButton(
                  key: const Key('verifyButton'),
                  onPressed: _busy || _locked || _controller.text.length != _length ? null : _verify,
                  child: _busy
                      ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
                      : Text(l10n.otpVerify),
                ),
                const SizedBox(height: AppSizes.gapS),
                OutlinedButton(
                  key: const Key('resendButton'),
                  onPressed: _secondsLeft > 0 || _busy ? null : _resend,
                  child: Text(_secondsLeft > 0 ? l10n.otpResendIn(_secondsLeft) : l10n.otpResend),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OtpBoxes extends StatelessWidget {
  const _OtpBoxes({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.hasError,
    required this.label,
    required this.digitLabel,
    required this.onCompleted,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final bool hasError;
  final String label;
  final String Function(int index) digitLabel;
  final VoidCallback onCompleted;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      children: [
        // The real input: invisible but focusable, so paste / SMS autofill / backspace all work.
        Opacity(
          opacity: 0,
          child: TextField(
            key: const Key('otpField'),
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            autofocus: true,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: _OtpScreenState._length,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: label, counterText: ''),
            onChanged: (value) {
              onChanged();
              if (value.length == _OtpScreenState._length) {
                onCompleted();
              }
            },
          ),
        ),
        GestureDetector(
          onTap: enabled ? focusNode.requestFocus : null,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final text = controller.text;
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < _OtpScreenState._length; i++)
                    _box(theme, i < text.length ? text[i] : '', active: i == text.length, index: i),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _box(ThemeData theme, String digit, {required bool active, required int index}) {
    final color = hasError
        ? theme.colorScheme.error
        : active
            ? theme.colorScheme.primary
            : theme.colorScheme.outline;
    return Semantics(
      container: true, // one node per box, so TalkBack reads "Digit 3 of 6, 7"
      label: digitLabel(index + 1),
      value: digit,
      child: Container(
        width: 48,
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color, width: active || hasError ? 2.5 : 1.5),
        ),
        child: Text(digit, style: theme.textTheme.headlineMedium),
      ),
    );
  }
}
