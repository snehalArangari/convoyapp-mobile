import 'package:convoyapp/features/trip/join_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TextEditingValue type(JoinCodeFormatter f, String text) =>
      f.formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text));

  test('uppercases and keeps only the code alphabet, max 6', () {
    final f = JoinCodeFormatter();
    expect(type(f, 'k7mx2q').text, 'K7MX2Q');
    expect(type(f, 'k7 mx-2q').text, 'K7MX2Q');
    expect(type(f, 'ABCDEFGH').text, 'ABCDEF');
  });

  test('confusable characters are dropped and reported', () {
    var reported = 0;
    final f = JoinCodeFormatter(onRejectedConfusable: () => reported++);
    expect(type(f, 'O0I1AB').text, 'AB');
    expect(reported, 1);
    expect(type(f, 'abc').text, 'ABC');
    expect(reported, 1);
  });

  test('validity', () {
    expect(JoinCode.isValid('K7MX2Q'), isTrue);
    expect(JoinCode.isValid('K7MX2'), isFalse);
    expect(JoinCode.isValid('K7MX2O'), isFalse);
    expect(JoinCode.alphabet.length, 32);
  });
}
