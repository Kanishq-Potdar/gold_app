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

/// A quote normalized to INR/g. Fineness describes the original quote basis.
class MarketQuote {
  MarketQuote.fromInr({
    required this.metal,
    required this.source,
    required double price,
    required PriceUnit unit,
    required this.fineness,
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
  }

  final Metal metal;
  final RateSource source;
  final int? fineness;
  final double inrPerGram;

  PriceEstimate estimate({GoldPurity? purity, JewellerMarkup? markup}) {
    if (metal != Metal.gold && purity != null) {
      throw ArgumentError.value(
          purity, 'purity', 'Only gold has karat options');
    }
    final goldPurity = purity ?? GoldPurity.k22;
    final reference = _positive(
      metal == Metal.gold
          ? inrPerGram * (goldPurity.fineness / fineness!)
          : inrPerGram,
      'purity-adjusted rate',
    );
    final adjusted = switch (markup?.type) {
      null => reference,
      MarkupType.perGram => reference + markup!.value,
      MarkupType.percent => reference * (1 + markup!.value / 100),
    };
    return PriceEstimate._(reference, _positive(adjusted, 'rate with markup'));
  }

  double changeSince(MarketQuote previous, {GoldPurity? purity}) {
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
