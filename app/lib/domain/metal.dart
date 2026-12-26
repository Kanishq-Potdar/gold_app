enum Metal {
  gold('Gold', null),
  silver('Silver', '999 fine'),
  platinum('Platinum', null);

  const Metal(this.label, this.standard);

  final String label;
  final String? standard;
}

enum GoldPurity {
  k24(24, 999),
  k22(22, 916),
  k18(18, 750),
  k14(14, 585);

  const GoldPurity(this.karats, this.fineness);

  final int karats;
  final int fineness;

  String get label => '${karats}K';
}
