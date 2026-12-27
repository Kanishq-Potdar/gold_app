import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/metal.dart';
import '../domain/pricing.dart';

class MarkupStore {
  const MarkupStore(this.read, this.write, this.remove);

  factory MarkupStore.device() {
    final prefs = SharedPreferencesAsync();
    return MarkupStore(prefs.getString, prefs.setString, prefs.remove);
  }

  final Future<String?> Function(String) read;
  final Future<void> Function(String, String) write;
  final Future<void> Function(String) remove;

  String _key(Metal metal) => 'jeweller-markup-v1:${metal.name}';

  Future<JewellerMarkup?> load(Metal metal) async {
    try {
      final raw = await read(_key(metal));
      if (raw == null) return null;
      final value = jsonDecode(raw) as Map<String, dynamic>;
      final amount = (value['amount'] as num).toDouble();
      roundInrToPaise(amount);
      return switch (MarkupType.values.byName(value['type'] as String)) {
        MarkupType.perGram => JewellerMarkup.perGram(amount),
        MarkupType.percent => JewellerMarkup.percent(amount),
      };
    } on Object {
      return null;
    }
  }

  Future<void> save(Metal metal, JewellerMarkup? markup) => markup == null
      ? remove(_key(metal))
      : write(_key(metal),
          jsonEncode({'type': markup.type.name, 'amount': markup.value}));
}
