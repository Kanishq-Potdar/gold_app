import '../domain/metal.dart';
import '../domain/pricing.dart';

// Sample INR per gram. Gold is stored once at its 24K basis.
const _sampleInrPerGram = {
  Metal.gold: 12450.0,
  Metal.silver: 173.0,
  Metal.platinum: 4926.0,
};

double sampleRate(Metal metal, GoldPurity purity) => SpotQuote.fromInr(
      metal: metal,
      price: _sampleInrPerGram[metal]!,
      unit: PriceUnit.gram,
    ).estimate(purity: metal == Metal.gold ? purity : null).spotInrPerGram;
