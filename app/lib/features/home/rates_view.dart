import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../app/metal_purity_bar.dart';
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
    required this.purityFor,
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
  final MetalPurity Function(Metal) purityFor;
  final ValueChanged<Metal> onMetalChanged;
  final ValueChanged<MetalPurity> onPurityChanged;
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
    final theme = Theme.of(context);
    final type = theme.textTheme;
    final colors = theme.colorScheme;
    final primary = colors.primary;
    final palette = SuvarnaTheme.metalOf(context, metal);
    final status = SuvarnaTheme.statusOf(context);
    final selected = rates[metal];
    final purity = purityFor(metal);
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
              purity: purity,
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
                      color: status.noticeSurface,
                      outline: colors.outlineVariant,
                      shadows: const [],
                      radius: SuvarnaTheme.tileRadius,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(SuvarnaTheme.gutter),
                      child: Text(message!,
                          style: type.bodyMedium?.copyWith(
                            color: status.notice,
                          )),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Container(
          decoration: SuvarnaTheme.panel(
            color: palette.surface,
            outline: palette.outline,
            shadows: theme.brightness == Brightness.dark
                ? const []
                : SuvarnaTheme.cardShadow,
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
                final titleStyle = type.headlineSmall?.copyWith(color: primary);
                final title = Text(metal.label, style: titleStyle);
                final picker = MetalPurityBar(
                  value: purity,
                  onChanged: onPurityChanged,
                );
                final scaler = MediaQuery.textScalerOf(context);
                final titleWidth = constraints.maxWidth -
                    MetalPurityBar.singleRowWidth(metal, scaler) -
                    SuvarnaTheme.gutter;
                final stack = scaler.scale(12) > 15 ||
                    switch (metal) {
                      Metal.gold => constraints.maxWidth < 292,
                      Metal.silver => titleWidth < 68,
                      Metal.platinum => titleWidth < 92,
                    };
                if (stack) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [title, const SizedBox(height: 4), picker],
                  );
                }
                return Row(children: [
                  if (metal == Metal.gold)
                    title
                  else
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: titleWidth),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: title,
                      ),
                    ),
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
              if (metal == Metal.silver &&
                  purity.fineness != selected.quote.fineness)
                Text('${purity.description} estimate', style: type.bodySmall),
              if (selected.quote.fineness == null)
                Text(purityEstimateBasis(selected.quote.spotEstimateFineness),
                    style: type.bodySmall),
              const SizedBox(height: SuvarnaTheme.small),
              Row(
                children: [
                  Expanded(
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
                              style: type.bodySmall
                                  ?.copyWith(color: colors.onSurfaceVariant)),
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
                _Pill(
                  label: 'Stale rate. An expected check was missed.',
                  fill: status.noticeSurface,
                  color: status.notice,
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
                  onPurityChanged: onPurityChanged,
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
                        color: SuvarnaTheme.metalOf(context, other).tint,
                        outline: SuvarnaTheme.metalOf(context, other).outline,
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
                                        color:
                                            SuvarnaTheme.metalOf(context, other)
                                                .foreground)),
                                const SizedBox(height: 2),
                                Text(
                                    '${rates[other].quote.source.label} ${purityFor(other).label}'
                                    '${other == Metal.platinum || (other == Metal.silver && purityFor(other).fineness != rates[other].quote.fineness) ? ' estimate' : ''}',
                                    style: type.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant)),
                                const SizedBox(height: 5),
                                _PriceLine(
                                    metal: other,
                                    amount:
                                        rates[other].amount(purityFor(other))),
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
            color: colors.surfaceContainer,
            outline: colors.outlineVariant,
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
    final theme = Theme.of(context);
    final type = theme.textTheme;
    final String formatted;
    try {
      formatted = formatInr(amount);
    } on ArgumentError {
      return const Text('Quote total is outside the supported range.');
    }
    final price = (hero ? type.displaySmall : type.titleLarge)!
        .copyWith(color: SuvarnaTheme.metalOf(context, metal).foreground);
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
              style: type.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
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
    final colors = Theme.of(context).colorScheme;
    final primary = colors.primary;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        Text('for', style: type?.copyWith(color: colors.onSurfaceVariant)),
        Semantics(
          label: '${metal.label} quote quantity',
          child: DropdownButtonHideUnderline(
            child: DropdownButton<QuoteQuantity>(
              key: ValueKey('${metal.name}-quote-quantity'),
              value: value,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
              iconEnabledColor: primary,
              dropdownColor: colors.surface,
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
    final theme = Theme.of(context);
    if (roundInrToPaise(change.abs()) == 0) {
      return Text('No change',
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant));
    }
    final up = change > 0;
    final status = SuvarnaTheme.statusOf(context);
    final label =
        '${up ? '+' : '−'}₹${formatInr(change.abs())}/g since previous rate';
    final color = up ? status.gain : status.loss;
    if (theme.brightness == Brightness.dark) {
      return Text(label,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: color, fontWeight: FontWeight.w700));
    }
    return _Pill(
      label: label,
      fill: up ? status.gainSurface : status.lossSurface,
      color: color,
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
