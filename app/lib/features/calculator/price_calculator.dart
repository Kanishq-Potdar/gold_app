import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../app/suvarna_layout.dart';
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
    this.keyboardVisible = false,
  });

  final HomeRates? rates;
  final Metal metal;
  final GoldPurity purity;
  final JewellerMarkup? markup;
  final CheckSchedule schedule;
  final ValueChanged<Metal> onMetalChanged;
  final ValueChanged<GoldPurity> onPurityChanged;
  final bool keyboardVisible;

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
    const gstPercent = JewelleryPricing.retailGstPercent;
    final error = _input.text.trim().isEmpty
        ? null
        : input == null
            ? (_toRupees
                ? 'Use a number such as 10.5.'
                : 'Use an amount such as ₹1,00,000.')
            : input <= 0
                ? 'Enter a number greater than zero.'
                : null;
    String? calculationError;
    JewelleryBreakdown? breakdown;
    String? total;
    String? basis;
    String? adjusted;
    if (rate != null) {
      try {
        final estimate = rate.quote.estimate(
          purity: widget.metal == Metal.gold ? widget.purity : null,
          markup: _useMarkup ? widget.markup : null,
        );
        basis = '${_rupees(estimate.referenceInrPerGram)}/g';
        adjusted = '${_rupees(estimate.adjustedInrPerGram)}/g';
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
          breakdown = calculated;
        }
      } on ArgumentError {
        calculationError = 'Estimate is outside the supported range.';
      }
    }

    final result = _toRupees || breakdown == null
        ? total
        : '${breakdown.grams.toStringAsFixed(4)} g';
    final status = [
      if (appliesMarkup) 'Uses saved markup',
      if (making != null && making > 0) 'Includes making charges',
      _includeGst ? 'Includes GST' : 'Excludes GST',
      if (making == null || making == 0) 'Excludes making charges',
    ].join('. ');
    final selection = widget.metal == Metal.gold
        ? '${widget.purity.label} gold'
        : widget.metal.label;

    Widget summary({required bool compact}) => Semantics(
          container: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_toRupees ? 'Estimated cost' : 'Estimated weight',
                    style: const TextStyle(color: SuvarnaTheme.muted)),
                Text(result ?? '—',
                    key: const ValueKey('calculator-result'),
                    style: (compact ? type.titleLarge : type.displaySmall)
                        ?.copyWith(
                            color: palette.foreground,
                            fontFeatures: SuvarnaTheme.figures)),
                if (!compact)
                  Text(calculationError ??
                      (rate == null ? 'Check Home to load prices.' : status)),
              ],
            ),
          ),
        );

    return LayoutBuilder(builder: (context, constraints) {
      // Keep the result above the system keyboard while the form scrolls.
      final pinResult = widget.keyboardVisible && constraints.maxHeight >= 140;
      return Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
              padding: SuvarnaTheme.pageInsets,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SuvarnaHeading('Calculator'),
                  const SizedBox(height: SuvarnaTheme.gutter),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: SuvarnaTheme.inset,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Wrap(
                        alignment: WrapAlignment.spaceEvenly,
                        children: [
                          for (final toRupees in [true, false])
                            SuvarnaChoiceChip(
                              label:
                                  Text(toRupees ? 'Find cost' : 'Find weight'),
                              selected: _toRupees == toRupees,
                              onSelected: (_) {
                                if (_toRupees == toRupees) return;
                                setState(() {
                                  _toRupees = toRupees;
                                  _input.clear();
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: SuvarnaTheme.small),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final metal in Metal.values)
                        SuvarnaChoiceChip(
                          label: Text(metal.label),
                          selected: widget.metal == metal,
                          onSelected: (_) => widget.onMetalChanged(metal),
                        ),
                    ],
                  ),
                  if (widget.metal == Metal.gold)
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final purity in GoldPurity.values)
                          SuvarnaChoiceChip(
                            label: Text(purity.label),
                            selected: widget.purity == purity,
                            onSelected: (_) => widget.onPurityChanged(purity),
                          ),
                      ],
                    ),
                  const SizedBox(height: SuvarnaTheme.small),
                  if (rate != null && basis != null)
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                            appliesMarkup && adjusted != null
                                ? adjusted
                                : basis,
                            style: type.titleSmall
                                ?.copyWith(fontFeatures: SuvarnaTheme.figures)),
                        Text(
                          switch (widget.metal) {
                            Metal.gold when widget.purity != GoldPurity.k24 =>
                              'Based on IBJA ${rate.quote.fineness}',
                            Metal.gold ||
                            Metal.silver =>
                              'IBJA ${rate.quote.fineness} fine',
                            Metal.platinum => 'Spot rate',
                          },
                          style: const TextStyle(color: SuvarnaTheme.muted),
                        ),
                      ],
                    ),
                  if (rate != null &&
                      widget.schedule
                          .missedCheck(rate.lastChecked, DateTime.now()))
                    const Text('Stale rate. An expected check was missed.',
                        style: TextStyle(color: SuvarnaTheme.noticeInk)),
                  const Divider(height: 24),
                  TextField(
                    controller: _input,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: _toRupees ? 'Net metal weight' : 'Budget',
                      suffixText: _toRupees ? 'grams' : '₹',
                      errorText: error,
                    ),
                    style: type.titleLarge
                        ?.copyWith(fontFeatures: SuvarnaTheme.figures),
                    onChanged: (_) => setState(() {}),
                  ),
                  if (!pinResult) ...[
                    const SizedBox(height: SuvarnaTheme.small),
                    summary(compact: false),
                  ],
                  const SizedBox(height: SuvarnaTheme.gutter),
                  _Disclosure(
                    title: 'Making charges',
                    status: making == null || making == 0
                        ? 'Add'
                        : _makingType == MarkupType.perGram
                            ? '${_rupees(making)}/g'
                            : '$making%',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(spacing: 8, children: [
                          for (final unit in MarkupType.values)
                            SuvarnaChoiceChip(
                              label: Text(
                                  unit == MarkupType.perGram ? '₹/g' : '%'),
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
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: 'Making charge',
                            suffixText:
                                _makingType == MarkupType.perGram ? '₹/g' : '%',
                            errorText: makingError,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        if (_makingType == MarkupType.percent)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                                'Percentage of metal value after any applied markup.'),
                          ),
                      ],
                    ),
                  ),
                  _Disclosure(
                    title: 'Markup and tax',
                    status: [
                      if (appliesMarkup) 'Saved markup',
                      if (_includeGst) 'GST on',
                    ].join(', '),
                    child: Column(
                      children: [
                        if (widget.markup != null)
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Apply saved markup'),
                            value: _useMarkup,
                            onChanged: (value) =>
                                setState(() => _useMarkup = value),
                          ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Include GST ($gstPercent%)'),
                          value: _includeGst,
                          onChanged: (value) =>
                              setState(() => _includeGst = value),
                        ),
                      ],
                    ),
                  ),
                  if (breakdown != null && total != null)
                    _Disclosure(
                      title: 'View itemized bill',
                      child: Column(
                        children: [
                          _billLine(selection,
                              '${breakdown.grams.toStringAsFixed(4)} g'),
                          _billLine(
                              'Metal value', _rupees(breakdown.metalValue)),
                          if (appliesMarkup)
                            _billLine(
                                'Saved markup', _rupees(breakdown.markup)),
                          _billLine('Making charges',
                              _rupees(breakdown.makingCharges)),
                          _billLine('Subtotal before GST',
                              _rupees(breakdown.subtotal)),
                          _billLine(
                            _includeGst ? 'GST ($gstPercent%)' : 'GST',
                            _includeGst
                                ? _rupees(breakdown.gst)
                                : 'Not included',
                          ),
                          _billLine('Estimated total', total),
                          const Text(
                              'Amounts are calculated before display rounding.'),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (pinResult)
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: SuvarnaTheme.section),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [const Divider(height: 1), summary(compact: true)],
              ),
            ),
        ],
      );
    });
  }
}

String _rupees(double amount) => '₹${formatInr(amount)}';

Widget _billLine(String label, String value) =>
    SuvarnaRuleRow(label: Text(label), value: Text(value));

class _Disclosure extends StatelessWidget {
  const _Disclosure({required this.title, required this.child, this.status});

  final String title;
  final String? status;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const Divider(height: 1),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 12),
            title: Text(title),
            subtitle: status == null
                ? null
                : Text(status!.isEmpty ? 'Edit' : status!),
            shape: const Border(),
            collapsedShape: const Border(),
            maintainState: true,
            children: [child],
          ),
        ],
      );
}
