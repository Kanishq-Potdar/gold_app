import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../app/suvarna_theme.dart';
import '../../core/decimal_input.dart';
import '../../core/format_inr.dart';
import '../../data/home_rates.dart';
import '../../domain/check_schedule.dart';
import '../../domain/pricing.dart';

class PriceCalculator extends StatefulWidget {
  const PriceCalculator({
    super.key,
    required this.rates,
    required this.metal,
    required this.purity,
    required this.markup,
    required this.schedule,
    required this.onMetalChanged,
    required this.onPurityChanged,
  });

  final HomeRates? rates;
  final Metal metal;
  final GoldPurity purity;
  final JewellerMarkup? markup;
  final CheckSchedule schedule;
  final ValueChanged<Metal> onMetalChanged;
  final ValueChanged<GoldPurity> onPurityChanged;

  @override
  State<PriceCalculator> createState() => _PriceCalculatorState();
}

class _PriceCalculatorState extends State<PriceCalculator> {
  final _input = TextEditingController();
  final _makingInput = TextEditingController();
  bool _toRupees = true;
  bool _useMarkup = true;
  MarkupType _makingType = MarkupType.perGram;
  bool _includeGst = false;

  @override
  void dispose() {
    _input.dispose();
    _makingInput.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rate = widget.rates?[widget.metal];
    final type = Theme.of(context).textTheme;
    final palette = SuvarnaTheme.colors(widget.metal);
    final input = parseDecimalInput(_input.text, money: !_toRupees);
    final making = parseDecimalInput(_makingInput.text,
        money: _makingType == MarkupType.perGram);
    final makingError = _makingInput.text.trim().isNotEmpty && making == null
        ? 'Enter a non-negative amount.'
        : null;
    final appliesMarkup = _useMarkup && widget.markup != null;
    final gstPercent = JewelleryPricing.retailGstPercent;
    String? error;
    String? calculationError;
    JewelleryBreakdown? breakdown;
    String? total;
    String? result;
    String? basis;
    String? adjusted;
    if (_input.text.trim().isNotEmpty && (input == null || input <= 0)) {
      error = input == null
          ? (_toRupees
              ? 'Use a number such as 10.5.'
              : 'Use an amount such as ₹1,00,000.')
          : 'Enter a number greater than zero.';
    }
    if (rate != null) {
      try {
        final estimate = rate.quote.estimate(
          purity: widget.metal == Metal.gold ? widget.purity : null,
          markup: _useMarkup ? widget.markup : null,
        );
        basis = '₹${formatInr(estimate.referenceInrPerGram)}/g';
        adjusted = '₹${formatInr(estimate.adjustedInrPerGram)}/g';
        if (input != null && input > 0 && makingError == null) {
          final price = JewelleryPricing(
            estimate,
            makingCharge: making == null
                ? null
                : switch (_makingType) {
                    MarkupType.perGram => JewellerMarkup.perGram(making),
                    MarkupType.percent => JewellerMarkup.percent(making),
                  },
            includeGst: _includeGst,
          );
          final calculated =
              _toRupees ? price.forWeight(input) : price.forBudget(input);
          total = _rupees(calculated.total);
          result =
              _toRupees ? total : '${calculated.grams.toStringAsFixed(4)} g';
          breakdown = calculated;
        }
      } on ArgumentError {
        calculationError = 'Estimate is outside the supported range.';
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        Container(
          decoration: SuvarnaTheme.panel(),
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Jewellery valuation', style: type.titleLarge),
            const SizedBox(height: 16),
            Text('METAL', style: type.labelSmall),
            Wrap(spacing: 6, children: [
              for (final metal in Metal.values)
                SuvarnaChoiceChip(
                    label: Text(metal.label),
                    selected: widget.metal == metal,
                    onSelected: (_) => widget.onMetalChanged(metal)),
            ]),
            const SizedBox(height: 8),
            if (widget.metal == Metal.gold) ...[
              Text('PURITY', style: type.labelSmall),
              Wrap(spacing: 5, children: [
                for (final purity in GoldPurity.values.reversed)
                  SuvarnaChoiceChip(
                      label: Text(purity.label),
                      selected: widget.purity == purity,
                      onSelected: (_) => widget.onPurityChanged(purity)),
              ]),
            ] else if (rate?.quote.fineness case final fineness?) ...[
              Text('$fineness fine', style: type.labelLarge),
            ],
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final toRupees in [true, false])
                SuvarnaChoiceChip(
                  label: Text(toRupees ? 'Grams → Rupees' : 'Rupees → Grams'),
                  selected: _toRupees == toRupees,
                  onSelected: (_) {
                    if (_toRupees == toRupees) return;
                    setState(() {
                      _toRupees = toRupees;
                      _input.clear();
                    });
                  },
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: _input,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: _toRupees ? 'Weight' : 'Budget',
                suffixText: _toRupees ? 'grams' : '₹',
                errorText: error,
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (widget.markup != null)
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Apply saved markup'),
                  value: _useMarkup,
                  onChanged: (value) => setState(() => _useMarkup = value),
                ),
              ),
            const SizedBox(height: 16),
            Text('MAKING CHARGES (OPTIONAL)', style: type.labelSmall),
            Wrap(spacing: 8, children: [
              for (final unit in MarkupType.values)
                SuvarnaChoiceChip(
                  label: Text(unit == MarkupType.perGram ? '₹/g' : '%'),
                  selected: _makingType == unit,
                  onSelected: (_) {
                    if (_makingType == unit) return;
                    setState(() {
                      _makingType = unit;
                      _makingInput.clear();
                    });
                  },
                ),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _makingInput,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Making charge',
                suffixText: _makingType == MarkupType.perGram ? '₹/g' : '%',
                errorText: makingError,
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (_makingType == MarkupType.percent) ...[
              const SizedBox(height: 8),
              Text('Percentage of metal value after any applied markup.',
                  style: type.bodySmall),
            ],
            const SizedBox(height: 8),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Include GST ($gstPercent%)'),
                value: _includeGst,
                onChanged: (value) => setState(() => _includeGst = value),
              ),
            ),
          ]),
        ),
        const SizedBox(height: SuvarnaTheme.margin),
        Container(
          decoration: SuvarnaTheme.panel(),
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ESTIMATE BREAKDOWN', style: type.labelSmall),
            const SizedBox(height: 8),
            if (rate == null)
              const Text('No rates available yet. Check Home to load prices.')
            else ...[
              if (basis != null)
                Text('${rate.quote.source.label} reference rate · $basis'),
              if (adjusted != null && appliesMarkup)
                Text('Rate with markup · $adjusted'),
              if (widget.schedule.missedCheck(rate.lastChecked, DateTime.now()))
                const Text('Stale · an expected check was missed'),
              if (calculationError != null)
                Text(calculationError,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 12),
              if (breakdown != null) ...[
                _BreakdownLine('Metal value', _rupees(breakdown.metalValue)),
                if (appliesMarkup)
                  _BreakdownLine('Saved markup', _rupees(breakdown.markup)),
                _BreakdownLine(
                    'Making charges', _rupees(breakdown.makingCharges)),
                _BreakdownLine(
                    'Subtotal before GST', _rupees(breakdown.subtotal)),
                _BreakdownLine(
                  _includeGst ? 'GST ($gstPercent%)' : 'GST',
                  _includeGst ? _rupees(breakdown.gst) : 'Not included',
                ),
                const SizedBox(height: 12),
              ],
              Container(
                width: double.infinity,
                decoration: SuvarnaTheme.panel(
                    color: palette.tint,
                    outline: palette.outline,
                    shadows: const []),
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_toRupees ? 'ESTIMATED TOTAL' : 'ESTIMATED WEIGHT',
                          style: type.labelSmall),
                      Text(result ?? '—',
                          style: type.displaySmall
                              ?.copyWith(color: palette.foreground)),
                      if (!_toRupees && total != null)
                        _BreakdownLine('Estimated cost', total),
                    ]),
              ),
            ],
          ]),
        ),
      ],
    );
  }
}

String _rupees(double amount) => '₹${formatInr(amount)}';

class _BreakdownLine extends StatelessWidget {
  const _BreakdownLine(this.label, this.amount);

  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          Expanded(child: Text(amount, textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
