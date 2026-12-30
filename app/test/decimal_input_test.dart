import 'package:flutter_test/flutter_test.dart';
import 'package:suvarna/core/decimal_input.dart';

void main() {
  test('money accepts Indian and Western grouping and an optional rupee sign',
      () {
    for (final input in ['1,00,000', '100,000', '₹ 1,00,000', '100000']) {
      expect(parseDecimalInput(input, money: true), 100000);
    }
    expect(parseDecimalInput('₹12,34,567.25', money: true), 1234567.25);
    expect(parseDecimalInput('0', money: true), 0);
  });

  test('rejects malformed numbers and currency in weight or percent fields',
      () {
    for (final input in [
      '1,0,000',
      '1,00,',
      '1,,000',
      '12 000',
      '1,000.2,3',
      '-100',
      '1e12',
      '000,100',
      '9' * 400
    ]) {
      expect(parseDecimalInput(input, money: true), isNull);
    }
    expect(parseDecimalInput('1,00,000'), isNull);
    expect(parseDecimalInput('₹10'), isNull);
    expect(parseDecimalInput('.5'), .5);
    expect(parseDecimalInput('10.'), 10);
  });
}
