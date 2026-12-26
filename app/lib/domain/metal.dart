enum Metal {
  gold('Gold', null),
  silver('Silver', '999 fine'),
  platinum('Platinum', 'Pt999 fine');

  const Metal(this.label, this.standard);

  final String label;
  final String? standard;
}

enum GoldPurity {
  k24(24),
  k22(22),
  k18(18),
  k14(14);

  const GoldPurity(this.karats);

  final int karats;

  String get label => '${karats}K';
}
