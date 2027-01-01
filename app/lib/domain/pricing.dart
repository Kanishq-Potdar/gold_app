import 'metal.dart';

const gramsPerTroyOunce = 31.1035;

enum PriceUnit {
  gram,
  troyOunce;

  static PriceUnit parse(String code) => switch (code) {
        'g' => gram,
        'toz' => troyOunce,
        _ => throw FormatException('Unsupported price unit', code),
      };
}

enum MarkupType { perGram, percent }

class JewellerMarkup {
  JewellerMarkup.perGram(double value) : this._(MarkupType.perGram, value);
  JewellerMarkup.percent(double value) : this._(MarkupType.percent, value);

  JewellerMarkup._(this.type, double value)
      : value = _nonNegative(value, 'markup');

  final MarkupType type;
  final double value;
}

enum RateSource {
  ibja('IBJA'),
  spot('Spot');

  const RateSource(this.label);
  final String label;

  static RateSource forMetal(Metal metal) =>
      metal == Metal.platinum ? spot : ibja;
}

const rateExclusions = 'excl. GST and making charges';

// Pure-metal-equivalent estimate basis when spot has no published fineness.
const defaultSpotEstimateFineness = 1000;

String purityEstimateBasis(int fineness) =>
    'Spot purity unspecified. Grade estimates use a $fineness/1000 basis.';

double purityAdjustedAmount(
        double rate, MetalPurity grade, int referenceFineness) =>
    _positive(
        rate * (grade.fineness / referenceFineness), 'purity-adjusted rate');

/// A quote normalized to INR/g. Fineness describes the original quote basis.
class MarketQuote {
  MarketQuote.fromInr({
    required this.metal,
    required this.source,
    required double price,
    required PriceUnit unit,
    required this.fineness,
    this.spotEstimateFineness = defaultSpotEstimateFineness,
  }) : inrPerGram = _positive(
          _positive(price, 'price') /
              (unit == PriceUnit.troyOunce ? gramsPerTroyOunce : 1.0),
          'price per gram',
        ) {
    if (source != RateSource.forMetal(metal)) {
      throw ArgumentError.value(
          source, 'source', 'Unexpected source for metal');
    }
    if ((fineness != null && (fineness! <= 0 || fineness! > 1000)) ||
        (source == RateSource.ibja && fineness == null)) {
      throw ArgumentError.value(fineness, 'fineness',
          'Expected quote fineness in parts per thousand');
    }
    if (spotEstimateFineness <= 0 || spotEstimateFineness > 1000) {
      throw ArgumentError.value(spotEstimateFineness, 'spotEstimateFineness');
    }
  }

  final Metal metal;
  final RateSource source;
  final int? fineness;
  final int spotEstimateFineness;
  final double inrPerGram;

  PriceEstimate estimate({MetalPurity? purity, JewellerMarkup? markup}) {
    final grade = purity ?? (metal == Metal.gold ? metal.defaultPurity : null);
    if (grade != null && grade.metal != metal) {
      throw ArgumentError.value(
          grade, 'purity', 'Grade must match the quote metal');
    }
    final reference = grade == null
        ? inrPerGram
        : purityAdjustedAmount(
            inrPerGram, grade, fineness ?? spotEstimateFineness);
    final adjusted = switch (markup?.type) {
      null => reference,
      MarkupType.perGram => reference + markup!.value,
      MarkupType.percent => reference * (1 + markup!.value / 100),
    };
    return PriceEstimate._(reference, _positive(adjusted, 'rate with markup'));
  }

  double changeSince(MarketQuote previous, {MetalPurity? purity}) {
    if (previous.metal != metal ||
        previous.source != source ||
        (metal != Metal.gold && previous.fineness != fineness)) {
      throw ArgumentError('Previous quote is not comparable');
    }
    return estimate(purity: purity).referenceInrPerGram -
        previous.estimate(purity: purity).referenceInrPerGram;
  }
}

class PriceEstimate {
  const PriceEstimate._(this.referenceInrPerGram, this.adjustedInrPerGram);

  final double referenceInrPerGram;
  final double adjustedInrPerGram;

  double valueForGrams(double grams) => _positive(
        _positive(grams, 'grams') * adjustedInrPerGram,
        'estimated value',
      );

  double gramsForBudget(double inr) => _positive(
        _positive(inr, 'budget') / adjustedInrPerGram,
        'estimated weight',
      );
}

class JewelleryPricing {
  JewelleryPricing(
    this.metalRate, {
    JewellerMarkup? makingCharge,
    this.includeGst = false,
  }) : _makingPerGram = _nonNegative(
          switch (makingCharge?.type) {
            null => 0,
            MarkupType.perGram => makingCharge!.value,
            MarkupType.percent =>
              metalRate.adjustedInrPerGram * (makingCharge!.value / 100),
          },
          'making charge per gram',
        );

  // GST Council Gems & Jewellery FAQ, Q7, for a retail jewellery purchase.
  static const retailGstPercent = 3;

  final PriceEstimate metalRate;
  final bool includeGst;
  final double _makingPerGram;

  double get _gstRate => includeGst ? retailGstPercent / 100 : 0;

  JewelleryBreakdown forWeight(double grams) {
    final metalWithMarkup = metalRate.valueForGrams(grams);
    final subtotal = _positive(
      metalWithMarkup + _makingPerGram * grams,
      'subtotal',
    );
    final gst = subtotal * _gstRate;
    _positive(subtotal + gst, 'total');
    return JewelleryBreakdown._(
      grams: grams,
      metalValue: metalRate.referenceInrPerGram * grams,
      markup: (metalRate.adjustedInrPerGram - metalRate.referenceInrPerGram) *
          grams,
      makingCharges: _makingPerGram * grams,
      subtotal: subtotal,
      gst: gst,
    );
  }

  JewelleryBreakdown forBudget(double inr) {
    final totalPerGram = _positive(
      (metalRate.adjustedInrPerGram + _makingPerGram) * (1 + _gstRate),
      'total per gram',
    );
    return forWeight(_positive(inr, 'budget') / totalPerGram);
  }
}

class JewelleryBreakdown {
  const JewelleryBreakdown._({
    required this.grams,
    required this.metalValue,
    required this.markup,
    required this.makingCharges,
    required this.subtotal,
    required this.gst,
  });

  final double grams;
  final double metalValue;
  final double markup;
  final double makingCharges;
  final double subtotal;
  final double gst;

  double get total => subtotal + gst;
}

/// Display rounding only. Decimal half-paise values round up.
int roundInrToPaise(double inr) {
  _nonNegative(inr, 'INR amount');
  final parts = inr.toStringAsExponential().split('e');
  final coefficient = parts.first.replaceFirst('.', '');
  final shift = int.parse(parts.last) + 3 - coefficient.length;
  final digits = BigInt.parse(coefficient);
  final ten = BigInt.from(10);
  final BigInt paise;
  if (shift >= 0) {
    paise = digits * ten.pow(shift);
  } else {
    final divisor = ten.pow(-shift);
    paise = (digits + divisor ~/ BigInt.two) ~/ divisor;
  }
  // Integers within this limit are exact on both native and Flutter web.
  if (paise > BigInt.from(9007199254740991)) {
    throw ArgumentError.value(inr, 'INR amount', 'Out of range for display');
  }
  return paise.toInt();
}

double _positive(double value, String name) {
  if (!value.isFinite || value <= 0) {
    throw ArgumentError.value(value, name, 'Expected a finite positive value');
  }
  return value;
}

double _nonNegative(double value, String name) {
  if (!value.isFinite || value < 0) {
    throw ArgumentError.value(
        value, name, 'Expected a finite non-negative value');
  }
  return value == 0 ? 0 : value;
}
