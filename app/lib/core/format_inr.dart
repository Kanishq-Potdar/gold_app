import '../domain/pricing.dart';

/// Formats the amount without a currency symbol, for use alongside a unit.
String formatInr(double inr) {
  final paise = roundInrToPaise(inr);
  final fraction = (paise % 100).toString().padLeft(2, '0');
  var digits = (paise ~/ 100).toString();
  if (digits.length <= 3) return '$digits.$fraction';

  var grouped = digits.substring(digits.length - 3);
  digits = digits.substring(0, digits.length - 3);
  while (digits.length > 2) {
    grouped = '${digits.substring(digits.length - 2)},$grouped';
    digits = digits.substring(0, digits.length - 2);
  }
  return '$digits,$grouped.$fraction';
}
