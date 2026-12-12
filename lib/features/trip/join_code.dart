import 'package:flutter/services.dart';

/// Join codes: 6 characters from the backend alphabet (no O, 0, I or 1, which are easy to confuse).
abstract final class JoinCode {
  static const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const length = 6;
  static const confusable = 'O0I1';

  static bool isValid(String code) => code.length == length && code.split('').every(alphabet.contains);
}

/// Uppercases input and drops characters that can never be part of a code. Reports when a confusable character
/// (O, 0, I, 1) was typed so the screen can explain why it did not appear.
class JoinCodeFormatter extends TextInputFormatter {
  JoinCodeFormatter({this.onRejectedConfusable});

  final VoidCallback? onRejectedConfusable;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final upper = newValue.text.toUpperCase();
    final buffer = StringBuffer();
    var rejectedConfusable = false;
    for (final ch in upper.split('')) {
      if (JoinCode.alphabet.contains(ch)) {
        if (buffer.length < JoinCode.length) {
          buffer.write(ch);
        }
      } else if (JoinCode.confusable.contains(ch)) {
        rejectedConfusable = true;
      }
    }
    if (rejectedConfusable) {
      onRejectedConfusable?.call();
    }
    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
