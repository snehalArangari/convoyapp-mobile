import 'package:convoyapp/features/auth/phone_number.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('builds E.164 from the picker and loose input', () {
    expect(PhoneNumber.toE164(CountryCode.india, '98765 43210'), '+919876543210');
    expect(PhoneNumber.toE164(CountryCode.india, '098765-43210'), '+919876543210');
  });

  test('India requires exactly 10 digits', () {
    expect(PhoneNumber.isValid(CountryCode.india, '98765 43210'), isTrue);
    expect(PhoneNumber.isValid(CountryCode.india, '98765 4321'), isFalse);
    expect(PhoneNumber.isValid(CountryCode.india, '98765 432100'), isFalse);
  });

  test('other countries use the backend E.164 rule', () {
    const uk = CountryCode('GB', '+44', 'United Kingdom');
    expect(PhoneNumber.isValid(uk, '7911 123456'), isTrue);
    expect(PhoneNumber.isValidE164('+0123456789'), isFalse);
    expect(PhoneNumber.isValidE164('+1234567'), isFalse); // too short
  });

  test('pretty print', () {
    expect(PhoneNumber.pretty('+919876543210'), '+91 98765 43210');
  });
}
