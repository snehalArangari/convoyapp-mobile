/// Country calling codes offered in the picker (+91 first, the default).
class CountryCode {
  const CountryCode(this.iso, this.dialCode, this.name);

  final String iso;
  final String dialCode;
  final String name;

  static const all = <CountryCode>[
    CountryCode('IN', '+91', 'India'),
    CountryCode('NP', '+977', 'Nepal'),
    CountryCode('BD', '+880', 'Bangladesh'),
    CountryCode('LK', '+94', 'Sri Lanka'),
    CountryCode('AE', '+971', 'United Arab Emirates'),
    CountryCode('SG', '+65', 'Singapore'),
    CountryCode('GB', '+44', 'United Kingdom'),
    CountryCode('US', '+1', 'United States / Canada'),
    CountryCode('AU', '+61', 'Australia'),
    CountryCode('DE', '+49', 'Germany'),
  ];

  static const india = CountryCode('IN', '+91', 'India');
}

/// E.164 helpers. Must match the backend rule `^\+[1-9]\d{7,14}$`.
abstract final class PhoneNumber {
  static final _e164 = RegExp(r'^\+[1-9]\d{7,14}$');

  /// Builds `+<code><digits>` from the picker and the typed number (spaces, dashes and a leading 0 are dropped).
  static String toE164(CountryCode country, String input) {
    var digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return '${country.dialCode}$digits';
  }

  static bool isValidE164(String phone) => _e164.hasMatch(phone);

  /// Indian mobile numbers have exactly 10 digits; other countries are checked by the E.164 length rule only.
  static bool isValid(CountryCode country, String input) {
    final e164 = toE164(country, input);
    if (!isValidE164(e164)) {
      return false;
    }
    return country.iso != 'IN' || e164.length == 13;
  }

  /// `+919876543210` -> `+91 98765 43210` for display.
  static String pretty(String e164) {
    if (e164.startsWith('+91') && e164.length == 13) {
      return '+91 ${e164.substring(3, 8)} ${e164.substring(8)}';
    }
    return e164;
  }
}
