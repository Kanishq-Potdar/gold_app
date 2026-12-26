import 'package:flutter/material.dart';

enum Metal {
  gold('Gold', null, Color(0xFFB8892E), Color(0xFFFBF7EE)),
  silver('Silver', '999 fine', Color(0xFF53647B), Color(0xFFF4F5F7)),
  platinum('Platinum', 'Pt999 fine', Color(0xFF3D4D65), Color(0xFFF0F4F8));

  const Metal(this.label, this.standard, this.accent, this.tint);

  final String label;
  final String? standard;
  final Color accent;
  final Color tint;
}

enum GoldPurity { k24, k22, k18, k14 }

extension GoldPurityLabel on GoldPurity {
  String get label => '${name.substring(1)}K';
}
