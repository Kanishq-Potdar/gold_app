import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../app/suvarna_theme.dart';
import '../../core/format_inr.dart';
import '../../data/home_rates.dart';
import '../../data/price_history.dart';
import '../../domain/check_schedule.dart';
import '../../domain/pricing.dart';
import '../history/home_history_preview.dart';

class RatesView extends StatelessWidget {
  const RatesView({
    super.key,
    required this.rates,
    required this.onRefresh,
    required this.refreshing,
    required this.message,
    required this.metal,
    required this.purity,
    required this.onMetalChanged,
    required this.onPurityChanged,
    required this.schedule,
    required this.markup,
    required this.onEditMarkup,
    this.historyRepository,
  });

  final HomeRates rates;
  final VoidCallback onRefresh;
  final bool refreshing;
  final String? message;
  final Metal metal;
  final GoldPurity purity;
  final ValueChanged<Metal> onMetalChanged;
  final ValueChanged<GoldPurity> onPurityChanged;
  final CheckSchedule schedule;
  final JewellerMarkup? markup;
  final VoidCallback? onEditMarkup;
  final PriceHistoryRepository? historyRepository;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final primary = Theme.of(context).colorScheme.primary;
    final palette = SuvarnaTheme.colors(metal);
    final selected = rates[metal];
    final change = selected.change(purity);
    final markupLabel = switch (markup?.type) {
      MarkupType.perGram => '+₹${formatInr(markup!.value)}/g',
      MarkupType.percent => '+${markup!.value}%',
      null => 'Not set',
    };
    String? localEstimate;
    if (markup != null) {
      try {
        final rate = selected.quote
            .estimate(
              purity: metal == Metal.gold ? purity : null,
              markup: markup,
            )
            .adjustedInrPerGram;
        localEstimate = 'Local estimate · ₹${formatInr(rate)}/g';
      } on ArgumentError {
        localEstimate = 'Markup is too large for this rate';
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (refreshing) const LinearProgressIndicator(),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Semantics(
                  liveRegion: true,
                  child: DecoratedBox(
                    decoration: SuvarnaTheme.panel(
                      color: SuvarnaTheme.noticeTint,
                      shadows: const [],
                      radius: SuvarnaTheme.tileRadius,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(SuvarnaTheme.gutter),
                      child: Text(message!,
                          style: type.bodyMedium?.copyWith(
                            color: SuvarnaTheme.noticeInk,
                          )),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Container(
          decoration: SuvarnaTheme.panel(
            outline: palette.outline,
          ),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    palette.decoration.withAlpha(0),
                    palette.decoration,
                    palette.decoration.withAlpha(0),
                  ]),
                ),
              ),
              const SizedBox(height: SuvarnaTheme.gutter),
              SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(metal.label,
                          style: type.headlineSmall?.copyWith(color: primary)),
                      if (metal == Metal.gold)
                        _PurityPicker(
                            purity: purity, onChanged: onPurityChanged)
                      else if (selected.quote.fineness != null)
                        _Pill(
                          label: '${selected.quote.fineness} fine',
                          fill: palette.tint,
                          color: primary,
                        ),
                    ],
                  )),
              const SizedBox(height: SuvarnaTheme.small),
              _PriceLine(
                  metal: metal, amount: selected.amount(purity), hero: true),
              const SizedBox(height: SuvarnaTheme.small),
              Text(selected.quote.source.label, style: type.labelLarge),
              Text('Last checked ${_formatIst(selected.lastChecked)}',
                  style: type.bodySmall),
              Text(rateExclusions, style: type.bodySmall),
              const SizedBox(height: SuvarnaTheme.small),
              if (change != null)
                Text(
                  roundInrToPaise(change.abs()) == 0
                      ? 'No change'
                      : '${change < 0 ? '−' : '+'}₹${formatInr(change.abs())}/g since previous rate',
                  style: type.labelLarge?.copyWith(color: primary),
                ),
              if (schedule.missedCheck(selected.lastChecked, DateTime.now()))
                const _Pill(
                  label: 'Stale · an expected check was missed',
                  fill: SuvarnaTheme.noticeTint,
                  color: SuvarnaTheme.noticeInk,
                ),
              if (historyRepository case final repository?)
                HomeHistoryPreview(
                  repository: repository,
                  metal: metal,
                  purity: purity,
                  lastChecked: selected.lastChecked,
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: refreshing ? null : onRefresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: SuvarnaTheme.margin),
        LayoutBuilder(
          builder: (context, constraints) {
            final stack = constraints.maxWidth < 280 ||
                MediaQuery.textScalerOf(context).scale(14) > 19;
            final width = stack
                ? constraints.maxWidth
                : (constraints.maxWidth - SuvarnaTheme.gutter) / 2;
            return Wrap(
              spacing: SuvarnaTheme.gutter,
              runSpacing: SuvarnaTheme.gutter,
              children: [
                for (final other in Metal.values.where((item) => item != metal))
                  SizedBox(
                    width: width,
                    child: DecoratedBox(
                      decoration: SuvarnaTheme.panel(
                        color: SuvarnaTheme.colors(other).tint,
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        borderRadius: SuvarnaTheme.cardRadius,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => onMetalChanged(other),
                          child: Padding(
                            padding: const EdgeInsets.all(SuvarnaTheme.margin),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(other.label.toUpperCase(),
                                    style: type.labelSmall?.copyWith(
                                        color: SuvarnaTheme.colors(other)
                                            .foreground)),
                                const SizedBox(height: 2),
                                Text(
                                    switch (other) {
                                      Metal.gold =>
                                        '${rates[other].quote.source.label} · ${purity.label}',
                                      Metal.silver =>
                                        '${rates[other].quote.source.label} · ${rates[other].quote.fineness} fine',
                                      Metal.platinum =>
                                        rates[other].quote.source.label,
                                    },
                                    style: type.bodySmall
                                        ?.copyWith(color: SuvarnaTheme.muted)),
                                const SizedBox(height: 5),
                                _PriceLine(
                                    metal: other,
                                    amount: rates[other].amount(purity)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: SuvarnaTheme.margin),
        Container(
          decoration: SuvarnaTheme.panel(
            color: SuvarnaTheme.inset,
            radius: SuvarnaTheme.tileRadius,
            shadows: const [],
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: SuvarnaTheme.tileRadius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onEditMarkup,
              child: Padding(
                padding: const EdgeInsets.all(SuvarnaTheme.margin),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.storefront_outlined, color: primary, size: 20),
                    const SizedBox(width: SuvarnaTheme.gutter),
                    Expanded(
                        child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        const Text('Local jeweller markup'),
                        Text(markupLabel,
                            style: type.labelLarge?.copyWith(color: primary)),
                        if (localEstimate != null)
                          SizedBox(
                              width: double.infinity,
                              child: Text(localEstimate)),
                      ],
                    )),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine(
      {required this.metal, required this.amount, this.hero = false});

  final Metal metal;
  final double amount;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final price = (hero ? type.displaySmall : type.titleLarge)!
        .copyWith(color: SuvarnaTheme.colors(metal).foreground);
    return Wrap(
      spacing: hero ? 7 : 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text.rich(TextSpan(
          style: price,
          children: [
            TextSpan(
                text: '₹',
                style: TextStyle(
                    fontFamily: SuvarnaTheme.sans,
                    fontSize: price.fontSize! * .8)),
            TextSpan(text: formatInr(amount)),
          ],
        )),
        Text(hero ? '/ gram' : '/ g',
            style: type.bodySmall?.copyWith(color: SuvarnaTheme.muted)),
      ],
    );
  }
}

class _PurityPicker extends StatelessWidget {
  const _PurityPicker({required this.purity, required this.onChanged});

  final GoldPurity purity;
  final ValueChanged<GoldPurity> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 2,
      children: [
        for (final option in GoldPurity.values.reversed)
          SuvarnaChoiceChip(
            label: Text(option.label),
            selected: purity == option,
            onSelected: (_) => onChanged(option),
            padding: EdgeInsets.zero,
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
          ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.fill, required this.color});

  final String label;
  final Color fill;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration:
            BoxDecoration(color: fill, borderRadius: SuvarnaTheme.pillRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Text(label,
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: color)),
        ),
      );
}

String _formatIst(DateTime date) {
  final ist = date.toUtc().add(const Duration(hours: 5, minutes: 30));
  final day = ist.toIso8601String().substring(0, 10);
  final time = ist.toIso8601String().substring(11, 16);
  return '$day · $time IST';
}
