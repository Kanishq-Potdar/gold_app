import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../app/suvarna_layout.dart';
import '../../app/suvarna_theme.dart';
import '../../core/format_inr.dart';
import '../../data/home_rates.dart';
import '../../data/price_history.dart';
import '../../domain/check_schedule.dart';
import '../../domain/pricing.dart';
import '../history/home_history_preview.dart';
import '../tools/tool_grid.dart';

enum QuoteQuantity {
  gram('1 g', 1),
  tenGrams('10 g', 10),
  tola('1 tola', 11.6638),
  hundredGrams('100 g', 100),
  kilogram('1 kg', 1000);

  const QuoteQuantity(this.label, this.grams);

  final String label;
  final double grams;

  static List<QuoteQuantity> optionsFor(Metal metal) => switch (metal) {
        Metal.gold => const [gram, tenGrams, tola],
        Metal.silver => const [gram, tenGrams, hundredGrams, kilogram],
        Metal.platinum => const [gram, tenGrams, hundredGrams],
      };
}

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
    this.historyRefresh = 0,
    this.onCalculator,
    required this.quantity,
    required this.onQuantityChanged,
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
  final int historyRefresh;
  final VoidCallback? onCalculator;
  final QuoteQuantity quantity;
  final ValueChanged<QuoteQuantity> onQuantityChanged;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final primary = Theme.of(context).colorScheme.primary;
    final palette = SuvarnaTheme.colors(metal);
    final selected = rates[metal];
    final change = selected.change(purity);
    final now = DateTime.now();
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
              LayoutBuilder(builder: (context, constraints) {
                final title = Text(metal.label,
                    style: type.headlineSmall?.copyWith(color: primary));
                if (metal != Metal.gold) {
                  return Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      title,
                      _Pill(
                        label: switch (selected.quote.fineness) {
                          final fineness? => '$fineness fine',
                          null => 'Purity unspecified',
                        },
                        fill: palette.tint,
                        color: primary,
                      ),
                    ],
                  );
                }
                final picker = SuvarnaSlider<GoldPurity>(
                  label: 'Gold purity',
                  value: purity,
                  options: {
                    for (final grade in GoldPurity.values.reversed)
                      grade: grade.label
                  },
                  onChanged: onPurityChanged,
                );
                final largeText =
                    MediaQuery.textScalerOf(context).scale(12) > 15;
                if (constraints.maxWidth < 292 || largeText) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [title, const SizedBox(height: 4), picker],
                  );
                }
                return Row(children: [
                  title,
                  const SizedBox(width: SuvarnaTheme.gutter),
                  Expanded(child: picker),
                ]);
              }),
              const SizedBox(height: SuvarnaTheme.gutter),
              _PriceLine(
                metal: metal,
                amount: selected.amount(purity) * quantity.grams,
                hero: true,
                quantityControl: _QuantityControl(
                  metal: metal,
                  value: quantity,
                  onChanged: onQuantityChanged,
                ),
              ),
              if (quantity == QuoteQuantity.tola)
                Text('1 tola = 11.6638 g', style: type.bodySmall),
              const SizedBox(height: SuvarnaTheme.small),
              Row(
                children: [
                  Flexible(
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(selected.quote.source.label,
                            style: type.labelLarge),
                        Tooltip(
                          message: _formatIst(selected.lastChecked),
                          child: Text(_checkAge(selected.lastChecked, now),
                              style: type.bodySmall),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: refreshing ? null : onRefresh,
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    color: primary,
                  ),
                ],
              ),
              Text(rateExclusions, style: type.bodySmall),
              if (schedule.missedCheck(selected.lastChecked, now)) ...[
                const SizedBox(height: SuvarnaTheme.small),
                const _Pill(
                  label: 'Stale rate. An expected check was missed.',
                  fill: SuvarnaTheme.noticeTint,
                  color: SuvarnaTheme.noticeInk,
                ),
              ],
              const SizedBox(height: SuvarnaTheme.gutter),
              if (change != null) ...[
                _RateMovement(change: change),
                const SizedBox(height: SuvarnaTheme.small),
              ],
              if (historyRepository case final repository?)
                HomeHistoryPreview(
                  repository: repository,
                  metal: metal,
                  purity: purity,
                  lastChecked: selected.lastChecked,
                  refresh: historyRefresh,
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
                        outline: SuvarnaTheme.colors(other).outline,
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
        if (onCalculator case final openCalculator?) ...[
          const SizedBox(height: SuvarnaTheme.section),
          Text('Quick tools', style: type.titleMedium),
          const SizedBox(height: SuvarnaTheme.small),
          ToolGrid(actions: ToolAction.quick(context, openCalculator)),
        ],
        const SizedBox(height: SuvarnaTheme.margin),
        Container(
          decoration: SuvarnaTheme.panel(
            color: Theme.of(context).colorScheme.surfaceContainer,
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
      {required this.metal,
      required this.amount,
      this.hero = false,
      this.quantityControl});

  final Metal metal;
  final double amount;
  final bool hero;
  final Widget? quantityControl;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final String formatted;
    try {
      formatted = formatInr(amount);
    } on ArgumentError {
      return const Text('Quote total is outside the supported range.');
    }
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
            TextSpan(text: formatted),
          ],
        )),
        if (quantityControl case final control?)
          control
        else
          Text(hero ? '/ gram' : '/ g',
              style: type.bodySmall?.copyWith(color: SuvarnaTheme.muted)),
      ],
    );
  }
}

class _QuantityControl extends StatelessWidget {
  const _QuantityControl({
    required this.metal,
    required this.value,
    required this.onChanged,
  });

  final Metal metal;
  final QuoteQuantity value;
  final ValueChanged<QuoteQuantity> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme.bodyMedium;
    final primary = Theme.of(context).colorScheme.primary;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        Text('for', style: type?.copyWith(color: SuvarnaTheme.muted)),
        Semantics(
          label: '${metal.label} quote quantity',
          child: DropdownButtonHideUnderline(
            child: DropdownButton<QuoteQuantity>(
              key: ValueKey('${metal.name}-quote-quantity'),
              value: value,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
              iconEnabledColor: primary,
              dropdownColor: SuvarnaTheme.paper,
              style:
                  type?.copyWith(color: primary, fontWeight: FontWeight.w800),
              items: [
                for (final option in QuoteQuantity.optionsFor(metal))
                  DropdownMenuItem(value: option, child: Text(option.label)),
              ],
              onChanged: (option) {
                if (option != null) onChanged(option);
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _RateMovement extends StatelessWidget {
  const _RateMovement({required this.change});

  final double change;

  @override
  Widget build(BuildContext context) {
    if (roundInrToPaise(change.abs()) == 0) {
      return const Text('No change',
          style: TextStyle(color: SuvarnaTheme.muted));
    }
    final up = change > 0;
    return _Pill(
      label:
          '${up ? '+' : '−'}₹${formatInr(change.abs())}/g since previous rate',
      fill: up ? SuvarnaTheme.rateUpSurface : SuvarnaTheme.rateDownSurface,
      color: up ? SuvarnaTheme.rateUp : SuvarnaTheme.rateDown,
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

String _checkAge(DateTime checked, DateTime now) {
  final age = now.difference(checked);
  if (age.inMinutes < 1) return 'Checked just now';
  if (age.inMinutes < 60) {
    final minutes = age.inMinutes;
    return 'Checked $minutes ${minutes == 1 ? 'min' : 'mins'} ago';
  }
  if (age.inHours < 24) {
    final hours = age.inHours;
    return 'Checked ${hours == 1 ? 'an hour' : '$hours hours'} ago';
  }
  return 'Checked ${age.inDays == 1 ? 'yesterday' : '${age.inDays} days ago'}';
}

String _formatIst(DateTime date) {
  final ist = date.toUtc().add(const Duration(hours: 5, minutes: 30));
  final day = ist.toIso8601String().substring(0, 10);
  final time = ist.toIso8601String().substring(11, 16);
  return '$day · $time IST';
}
