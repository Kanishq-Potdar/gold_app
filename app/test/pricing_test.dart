import 'package:flutter_test/flutter_test.dart';
import 'package:suvarna/core/format_inr.dart';
import 'package:suvarna/domain/metal.dart';
import 'package:suvarna/domain/pricing.dart';

MarketQuote quote(
  double price, {
  Metal metal = Metal.gold,
  PriceUnit unit = PriceUnit.gram,
  int? fineness = 999,
}) =>
    MarketQuote.fromInr(
        metal: metal,
        source: RateSource.forMetal(metal),
        price: price,
        unit: unit,
        fineness: fineness);

void main() {
  group('Quote units', () {
    test('converts INR per troy ounce to INR per gram', () {
      final result = quote(311035, unit: PriceUnit.parse('toz'));
      expect(result.inrPerGram, closeTo(10000, 1e-9));
    });

    test('preserves gram quotes without a second conversion', () {
      expect(
          quote(173.123456, unit: PriceUnit.parse('g')).inrPerGram, 173.123456);
    });

    test('rejects unknown and missing unit codes', () {
      for (final unit in ['oz', 'kg', '']) {
        expect(() => PriceUnit.parse(unit), throwsFormatException);
      }
    });
  });

  group('Purity', () {
    const rates = {
      GoldPurity.k24: 9990.0,
      GoldPurity.k22: 9160.0,
      GoldPurity.k18: 7500.0,
      GoldPurity.k14: 5850.0,
    };

    for (final entry in rates.entries) {
      test('derives ${entry.key.label} from the IBJA 999 quote', () {
        expect(
          quote(9990).estimate(purity: entry.key).referenceInrPerGram,
          closeTo(entry.value, 1e-9),
        );
      });
    }

    test('defaults gold to 22K', () {
      expect(quote(9990).estimate().referenceInrPerGram, closeTo(9160, 1e-9));
    });

    test('keeps silver and platinum at the quoted rate', () {
      for (final metal in [Metal.silver, Metal.platinum]) {
        final rate = quote(173.456, metal: metal).estimate();
        expect(rate.referenceInrPerGram, 173.456);
        expect(rate.adjustedInrPerGram, 173.456);
      }
    });

    test('uses the published 999 basis for all silver grades', () {
      final silver = quote(150, metal: Metal.silver);
      const expected = [800, 835, 900, 925, 970, 999];
      for (final (index, grade) in SilverPurity.values.indexed) {
        expect(silver.estimate(purity: grade).referenceInrPerGram,
            closeTo(150 * expected[index] / 999, 1e-10));
      }
    });

    test('platinum uses a configurable estimate basis if fineness was absent',
        () {
      final platinum = quote(4000, metal: Metal.platinum, fineness: null);
      for (final (index, grade) in PlatinumPurity.values.indexed) {
        expect(platinum.estimate(purity: grade).referenceInrPerGram,
            closeTo([3400, 3600, 3800, 3996][index], 1e-9));
      }
      expect(platinum.fineness, isNull);
      final alternate = MarketQuote.fromInr(
        metal: Metal.platinum,
        source: RateSource.spot,
        price: 4000,
        unit: PriceUnit.gram,
        fineness: null,
        spotEstimateFineness: 950,
      );
      expect(
          alternate.estimate(purity: PlatinumPurity.pt950).referenceInrPerGram,
          4000);
      expect(() => platinum.estimate(purity: SilverPurity.sterling),
          throwsArgumentError);
    });
  });

  group('Markup and totals', () {
    test('scales all karats against an explicitly supplied 995 quote', () {
      final benchmark = quote(9950, fineness: 995);
      for (final entry in {
        GoldPurity.k24: 9990.0,
        GoldPurity.k22: 9160.0,
        GoldPurity.k18: 7500.0,
        GoldPurity.k14: 5850.0,
      }.entries) {
        expect(benchmark.estimate(purity: entry.key).referenceInrPerGram,
            closeTo(entry.value, 1e-9));
      }
      expect(
        benchmark
            .estimate(markup: JewellerMarkup.perGram(300))
            .adjustedInrPerGram,
        closeTo(9460, 1e-9),
      );
    });

    test('compares the previous rate at the same selected gold purity', () {
      final current = quote(9950, fineness: 995);
      final previous = quote(9490.5, fineness: 999);
      expect(current.changeSince(previous), closeTo(458, 1e-9));
      expect(previous.changeSince(current), closeTo(-458, 1e-9));
      expect(current.changeSince(current), 0);
    });

    test('rejects comparisons with a different metal or silver fineness', () {
      final previous = quote(150, metal: Metal.silver, fineness: 999);
      expect(() => quote(11940).changeSince(previous), throwsArgumentError);
      expect(
        () => quote(150, metal: Metal.silver, fineness: 995)
            .changeSince(previous),
        throwsArgumentError,
      );
    });

    test('normalizes, adjusts purity, then adds the flat INR/g markup', () {
      final rate = quote(310723.965, unit: PriceUnit.troyOunce).estimate(
        purity: GoldPurity.k22,
        markup: JewellerMarkup.perGram(300),
      );
      expect(rate.referenceInrPerGram, closeTo(9160, 1e-9));
      expect(rate.adjustedInrPerGram, closeTo(9460, 1e-9));
    });

    test('percentage markup uses the purity-adjusted rate', () {
      final rate = quote(9990).estimate(
        purity: GoldPurity.k18,
        markup: JewellerMarkup.percent(5),
      );
      expect(rate.referenceInrPerGram, closeTo(7500, 1e-9));
      expect(rate.adjustedInrPerGram, closeTo(7875, 1e-9));
    });

    test('zero markup leaves the rate unchanged', () {
      for (final markup in [
        JewellerMarkup.perGram(0),
        JewellerMarkup.percent(0),
      ]) {
        final rate = quote(9990).estimate(markup: markup);
        expect(rate.adjustedInrPerGram, rate.referenceInrPerGram);
      }
    });

    test('weight and budget calculations use the unrounded rate', () {
      final rate = quote(100.004, metal: Metal.silver).estimate();
      expect(rate.valueForGrams(10), closeTo(1000.04, 1e-9));
      expect(rate.gramsForBudget(1000.04), closeTo(10, 1e-9));
      expect(formatInr(rate.valueForGrams(10)), '1,000.04');
    });
  });

  group('Display rounding', () {
    test('rounds below half down and half-paise up', () {
      expect(roundInrToPaise(1.0049), 100);
      expect(roundInrToPaise(1.005), 101);
      expect(roundInrToPaise(2.675), 268);
      expect(roundInrToPaise(0.00000001), 0);
    });

    test('preserves two decimals and Indian digit grouping across a carry', () {
      expect(formatInr(0), '0.00');
      expect(formatInr(25), '25.00');
      expect(formatInr(1234567.5), '12,34,567.50');
      expect(formatInr(99999.999), '1,00,000.00');
    });
  });

  group('Invalid inputs', () {
    test('requires an explicit valid fineness for IBJA', () {
      for (final metal in [Metal.gold, Metal.silver]) {
        for (final fineness in [null, 0, -1, 1001]) {
          expect(() => quote(150, metal: metal, fineness: fineness),
              throwsArgumentError);
        }
      }
      expect(
          quote(4000, metal: Metal.platinum, fineness: null).fineness, isNull);
    });

    test('rejects spot as a substitute for IBJA', () {
      for (final metal in [Metal.gold, Metal.silver]) {
        expect(
          () => MarketQuote.fromInr(
              metal: metal,
              source: RateSource.spot,
              price: 150,
              unit: PriceUnit.gram,
              fineness: 999),
          throwsArgumentError,
        );
      }
    });

    final invalid = [
      -1.0,
      double.nan,
      double.infinity,
      double.negativeInfinity
    ];

    test('rejects nonpositive or nonfinite quote prices and quantities', () {
      final rate = quote(9990).estimate();
      for (final value in [0.0, ...invalid]) {
        expect(() => quote(value), throwsArgumentError);
        expect(() => rate.valueForGrams(value), throwsArgumentError);
        expect(() => rate.gramsForBudget(value), throwsArgumentError);
      }
    });

    test('rejects negative or nonfinite markups and display amounts', () {
      for (final value in invalid) {
        expect(() => JewellerMarkup.perGram(value), throwsArgumentError);
        expect(() => JewellerMarkup.percent(value), throwsArgumentError);
        expect(() => roundInrToPaise(value), throwsArgumentError);
      }
    });

    test('rejects gold karats on silver and platinum', () {
      for (final metal in [Metal.silver, Metal.platinum]) {
        expect(
          () => quote(173, metal: metal).estimate(purity: GoldPurity.k22),
          throwsArgumentError,
        );
      }
    });

    test('rejects calculation overflow and unsafe display integers', () {
      final largeQuote = quote(double.maxFinite);
      expect(
        () => largeQuote.estimate(markup: JewellerMarkup.percent(100)),
        throwsArgumentError,
      );
      expect(() => largeQuote.estimate().valueForGrams(2), throwsArgumentError);
      expect(() => roundInrToPaise(1e14), throwsArgumentError);
    });
  });
}
