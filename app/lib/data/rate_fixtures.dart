import '../app/metal.dart';

// Preformatted display fixtures. The pricing rules are implemented in Step 2.
String sampleRate(Metal metal, GoldPurity purity) => switch (metal) {
  Metal.gold => switch (purity) {
    GoldPurity.k24 => '12,450.00',
    GoldPurity.k22 => '11,412.50',
    GoldPurity.k18 => '9,337.50',
    GoldPurity.k14 => '7,262.50',
  },
  Metal.silver => '173.00',
  Metal.platinum => '4,926.00',
};
