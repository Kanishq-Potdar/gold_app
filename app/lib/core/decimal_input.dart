double? parseDecimalInput(String input) {
  final text = input.trim();
  if (!RegExp(r'^(?:\d+(?:\.\d*)?|\.\d+)$').hasMatch(text)) return null;
  final number = double.tryParse(text);
  return number != null && number.isFinite ? number : null;
}
