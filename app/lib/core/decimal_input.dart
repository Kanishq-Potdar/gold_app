double? parseDecimalInput(String input, {bool money = false}) {
  var text = input.trim();
  if (money && text.startsWith('₹')) text = text.substring(1).trimLeft();
  final plain = RegExp(r'^(?:\d+(?:\.\d*)?|\.\d+)$');
  final grouped = RegExp(
    r'^(?:[1-9]\d{0,2}(?:,\d{3})+|[1-9]\d?(?:,\d{2})+,\d{3})(?:\.\d*)?$',
  );
  if (!plain.hasMatch(text) && !(money && grouped.hasMatch(text))) return null;
  final number = double.tryParse(text.replaceAll(',', ''));
  return number != null && number.isFinite ? number : null;
}
