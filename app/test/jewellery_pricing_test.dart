import 'package:flutter_test/flutter_test.dart';
import 'package:suvarna/domain/metal.dart';
import 'package:suvarna/domain/pricing.dart';

void main() {
  final gold = MarketQuote.fromInr(
    metal: Metal.gold,
    source: RateSource.ibja,
    price: 9990,
    unit: PriceUnit.gram,
    fineness: 999,
  );
  final rate = gold.estimate(
    purity: GoldPurity.k22,
    markup: JewellerMarkup.perGram(40),
  );

  test('making charges and GST default to zero', () {
    final estimate = JewelleryPricing(rate).forWeight(2);
    expect(estimate.metalValue, closeTo(18320, 1e-8));
    expect(estimate.markup, closeTo(80, 1e-8));
    expect(estimate.makingCharges, 0);
    expect(estimate.gst, 0);
    expect(estimate.total, closeTo(18400, 1e-8));
  });

  test('per-gram making charge and GST apply to fractional weight', () {
    final estimate = JewelleryPricing(
      rate,
      makingCharge: JewellerMarkup.perGram(125),
      includeGst: true,
    ).forWeight(2.5);
    expect(estimate.makingCharges, 312.50);
    expect(estimate.subtotal, closeTo(23312.50, 1e-8));
    expect(roundInrToPaise(estimate.gst), 69938);
    expect(roundInrToPaise(estimate.total), 2401188);
  });

  test('percentage making charge uses the purity-adjusted rate with markup',
      () {
    final pricing = JewelleryPricing(
      rate,
      makingCharge: JewellerMarkup.percent(10),
      includeGst: true,
    );
    final estimate = pricing.forWeight(2);
    expect(estimate.makingCharges, closeTo(1840, 1e-8));
    expect(estimate.gst, closeTo(607.20, 1e-8));
    expect(estimate.total, closeTo(20847.20, 1e-8));

    final reverse = pricing.forBudget(20847.20);
    expect(reverse.grams, closeTo(2, 1e-8));
    expect(reverse.total, closeTo(20847.20, 1e-8));
    expect(reverse.gst, closeTo(607.20, 1e-8));
  });

  test('rejects invalid inputs and overflowing totals', () {
    final pricing = JewelleryPricing(rate, includeGst: true);
    for (final value in [0.0, -1.0, double.infinity, double.nan]) {
      expect(() => pricing.forWeight(value), throwsArgumentError);
      expect(() => pricing.forBudget(value), throwsArgumentError);
    }
    expect(() => JewellerMarkup.perGram(-1), throwsArgumentError);
    expect(() => JewellerMarkup.percent(double.nan), throwsArgumentError);
    expect(() => pricing.forWeight(double.maxFinite), throwsArgumentError);
  });
}
