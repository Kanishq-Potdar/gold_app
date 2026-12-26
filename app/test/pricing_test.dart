import 'package:flutter_test/flutter_test.dart';
import 'package:suvarna/core/format_inr.dart';
import 'package:suvarna/domain/metal.dart';
import 'package:suvarna/domain/pricing.dart';

SpotQuote quote(
  double price, {
  Metal metal = Metal.gold,
  PriceUnit unit = PriceUnit.gram,
}) =>
    SpotQuote.fromInr(metal: metal, price: price, unit: unit);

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
      GoldPurity.k24: 12000.0,
      GoldPurity.k22: 11000.0,
      GoldPurity.k18: 9000.0,
      GoldPurity.k14: 7000.0,
    };

    for (final entry in rates.entries) {
      test('derives ${entry.key.label} from the pure gold rate', () {
        expect(
          quote(12000).estimate(purity: entry.key).spotInrPerGram,
          closeTo(entry.value, 1e-9),
        );
      });
    }

    test('defaults gold to 22K', () {
      expect(quote(12000).estimate().spotInrPerGram, closeTo(11000, 1e-9));
    });

    test('keeps silver and platinum at the quoted rate', () {
      for (final metal in [Metal.silver, Metal.platinum]) {
        final rate = quote(173.456, metal: metal).estimate();
        expect(rate.spotInrPerGram, 173.456);
        expect(rate.adjustedInrPerGram, 173.456);
      }
    });
  });

  group('Markup and totals', () {
    test('normalizes, adjusts purity, then adds the flat INR/g markup', () {
      final rate = quote(373242, unit: PriceUnit.troyOunce).estimate(
        purity: GoldPurity.k22,
        markup: JewellerMarkup.perGram(300),
      );
      expect(rate.spotInrPerGram, closeTo(11000, 1e-9));
      expect(rate.adjustedInrPerGram, closeTo(11300, 1e-9));
    });

    test('percentage markup uses the purity-adjusted rate', () {
      final rate = quote(12000).estimate(
        purity: GoldPurity.k18,
        markup: JewellerMarkup.percent(5),
      );
      expect(rate.spotInrPerGram, closeTo(9000, 1e-9));
      expect(rate.adjustedInrPerGram, closeTo(9450, 1e-9));
    });

    test('zero markup leaves the rate unchanged', () {
      for (final markup in [
        JewellerMarkup.perGram(0),
        JewellerMarkup.percent(0),
      ]) {
        final rate = quote(12000).estimate(markup: markup);
        expect(rate.adjustedInrPerGram, rate.spotInrPerGram);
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
    final invalid = [
      -1.0,
      double.nan,
      double.infinity,
      double.negativeInfinity
    ];

    test('rejects nonpositive or nonfinite quote prices and quantities', () {
      final rate = quote(12000).estimate();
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
