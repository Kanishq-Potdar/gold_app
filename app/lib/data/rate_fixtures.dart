import '../domain/metal.dart';
import '../domain/pricing.dart';

// Sample INR per gram. IBJA gold and silver use a 999 fineness basis.
const _sampleInrPerGram = {
  Metal.gold: 12450.0,
  Metal.silver: 173.0,
  Metal.platinum: 4926.0,
};

const _previousSampleInrPerGram = {
  Metal.gold: 12375.0,
  Metal.silver: 172.5,
  Metal.platinum: 4910.0,
};

MarketQuote _sampleQuote(Metal metal, double price) => MarketQuote.fromInr(
      metal: metal,
      source: RateSource.forMetal(metal),
      fineness: switch (metal) {
        Metal.gold || Metal.silver => 999,
        Metal.platinum => null,
      },
      price: price,
      unit: PriceUnit.gram,
    );

double sampleRate(Metal metal, GoldPurity purity) =>
    _sampleQuote(metal, _sampleInrPerGram[metal]!)
        .estimate(purity: metal == Metal.gold ? purity : null)
        .referenceInrPerGram;

double sampleChange(Metal metal, GoldPurity purity) =>
    _sampleQuote(metal, _sampleInrPerGram[metal]!).changeSince(
      _sampleQuote(metal, _previousSampleInrPerGram[metal]!),
      purity: metal == Metal.gold ? purity : null,
    );
