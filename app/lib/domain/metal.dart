enum Metal {
  gold('Gold', null),
  silver('Silver', '999 fine'),
  platinum('Platinum', null);

  const Metal(this.label, this.standard);

  final String label;
  final String? standard;

  MetalPurity get defaultPurity => switch (this) {
        gold => GoldPurity.k22,
        silver => SilverPurity.fine,
        platinum => PlatinumPurity.pt999,
      };
}

sealed class MetalPurity {
  Metal get metal;
  int get fineness;
  String get label;
  String get description;
}

enum GoldPurity implements MetalPurity {
  k24(24, 999),
  k22(22, 916),
  k18(18, 750),
  k14(14, 585);

  const GoldPurity(this.karats, this.fineness);

  final int karats;
  @override
  final int fineness;

  @override
  Metal get metal => Metal.gold;

  @override
  String get label => '${karats}K';

  @override
  String get description => '$label gold';
}

enum SilverPurity implements MetalPurity {
  s800(800, '800 silver'),
  s835(835, '835 silver'),
  s900(900, '900 silver'),
  sterling(925, '925 sterling silver'),
  s970(970, '970 silver'),
  fine(999, '999 fine silver');

  const SilverPurity(this.fineness, this.description);

  @override
  final int fineness;
  @override
  final String description;
  @override
  Metal get metal => Metal.silver;
  @override
  String get label => '$fineness';
}

enum PlatinumPurity implements MetalPurity {
  pt850(850),
  pt900(900),
  pt950(950),
  pt999(999);

  const PlatinumPurity(this.fineness);

  @override
  final int fineness;
  @override
  Metal get metal => Metal.platinum;
  @override
  String get label => 'Pt$fineness';
  @override
  String get description => label;
}
