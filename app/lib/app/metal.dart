import 'package:flutter/material.dart';

enum Metal {
  gold('Gold', null, Color(0xFF8C6017), Color(0xFFF5E8CC)),
  silver('Silver', '999 fine', Color(0xFF4F617A), Color(0xFFE8EDF4)),
  platinum('Platinum', 'Pt999 fine', Color(0xFF385A70), Color(0xFFE4EEF4));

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
