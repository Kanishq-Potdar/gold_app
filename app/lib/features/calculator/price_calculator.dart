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
  bool _toRupees = true;
  bool _useMarkup = true;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rate = widget.rates?[widget.metal];
    final type = Theme.of(context).textTheme;
    final palette = SuvarnaTheme.colors(widget.metal);
    final input = parseDecimalInput(_input.text);
    String? error;
    String? result;
    String? basis;
    String? adjusted;
    if (_input.text.trim().isNotEmpty && (input == null || input <= 0)) {
      error = 'Enter a number greater than zero.';
    }
    if (rate != null) {
      try {
        final estimate = rate.quote.estimate(
          purity: widget.metal == Metal.gold ? widget.purity : null,
          markup: _useMarkup ? widget.markup : null,
        );
        basis = '₹${formatInr(estimate.referenceInrPerGram)}/g';
        adjusted = '₹${formatInr(estimate.adjustedInrPerGram)}/g';
        if (input != null && input > 0) {
          result = _toRupees
              ? '₹${formatInr(estimate.valueForGrams(input))}'
              : '${estimate.gramsForBudget(input).toStringAsFixed(4)} g';
        }
      } on ArgumentError {
        error = 'Amount or adjusted rate is outside the supported range.';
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
              if (adjusted != null && _useMarkup && widget.markup != null)
                Text('Rate with markup · $adjusted'),
              if (widget.schedule.missedCheck(rate.lastChecked, DateTime.now()))
                const Text('Stale · an expected check was missed'),
              const SizedBox(height: 12),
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
                      Text(_toRupees ? 'ESTIMATED PRICE' : 'ESTIMATED WEIGHT',
                          style: type.labelSmall),
                      Text(result ?? '—',
                          style: type.displaySmall
                              ?.copyWith(color: palette.foreground)),
                      const Text(rateExclusions),
                    ]),
              ),
            ],
          ]),
        ),
      ],
    );
  }
}
