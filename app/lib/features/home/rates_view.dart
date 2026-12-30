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
    final selected = rates[metal];
    final gold = rates[Metal.gold];
    final change = selected.change(purity);
    final now = DateTime.now();
    final lastChecked = Metal.values
        .map((item) => rates[item].lastChecked)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final differentChecks =
        Metal.values.any((item) => rates[item].lastChecked != lastChecked);
    final selection =
        metal == Metal.gold ? '${purity.label} gold' : metal.label;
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
                purity: metal == Metal.gold ? purity : null, markup: markup)
            .adjustedInrPerGram;
        localEstimate = 'Local estimate ₹${formatInr(rate)}/g';
      } on ArgumentError {
        localEstimate = 'Markup is too large for this rate';
      }
    }

    return SingleChildScrollView(
      padding: SuvarnaTheme.pageInsets,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SuvarnaHeading('Rate board'),
          const Text('Reference rates in rupees per gram',
              style: TextStyle(color: SuvarnaTheme.muted)),
          if (refreshing) const LinearProgressIndicator(),
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(message!,
                    style: const TextStyle(color: SuvarnaTheme.noticeInk)),
              ),
            ),
          const SizedBox(height: SuvarnaTheme.section),
          Text('Gold',
              style:
                  type.headlineSmall?.copyWith(color: SuvarnaTheme.deepGold)),
          const SizedBox(height: SuvarnaTheme.small),
          for (final grade in GoldPurity.values)
            _RateRow(
              label: grade.label,
              amount: gold.amount(grade),
              metal: Metal.gold,
              selected: metal == Metal.gold && purity == grade,
              featured: grade == GoldPurity.k22,
              onTap: () {
                onMetalChanged(Metal.gold);
                onPurityChanged(grade);
              },
            ),
          const SizedBox(height: SuvarnaTheme.gutter),
          for (final other in [Metal.silver, Metal.platinum])
            _RateRow(
              label: other.label,
              qualification: rates[other].quote.fineness == null
                  ? null
                  : '${rates[other].quote.fineness} fine',
              amount: rates[other].amount(purity),
              metal: other,
              selected: metal == other,
              onTap: () => onMetalChanged(other),
            ),
          const Divider(height: 1),
          const SizedBox(height: SuvarnaTheme.gutter),
          Text(
            'Gold and silver use ${gold.quote.source.label} ${gold.quote.fineness} rates. '
            'Platinum uses ${rates[Metal.platinum].quote.source.label.toLowerCase()}.',
            style: const TextStyle(color: SuvarnaTheme.muted),
          ),
          Text(
            'Last checked ${_formatIst(lastChecked)}'
            '${differentChecks ? ' (oldest check on this board)' : ''}',
            style: const TextStyle(color: SuvarnaTheme.muted),
          ),
          const Text('Excludes GST and making charges',
              style: TextStyle(color: SuvarnaTheme.muted)),
          if (Metal.values.any(
              (item) => schedule.missedCheck(rates[item].lastChecked, now)))
            const Text('Stale rates. An expected check was missed.',
                style: TextStyle(color: SuvarnaTheme.noticeInk)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
                onPressed: refreshing ? null : onRefresh,
                child: const Text('Refresh')),
          ),
          const Divider(height: 1),
          const SizedBox(height: SuvarnaTheme.gutter),
          Text('$selection rate details', style: type.titleMedium),
          if (change != null)
            Text(roundInrToPaise(change.abs()) == 0
                ? 'No change'
                : '${change < 0 ? '−' : '+'}₹${formatInr(change.abs())}/g since previous rate'),
          if (historyRepository case final repository?)
            HomeHistoryPreview(
              repository: repository,
              metal: metal,
              purity: purity,
              lastChecked: selected.lastChecked,
            ),
          SuvarnaRuleRow(
            onTap: onEditMarkup,
            label: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Local jeweller markup'),
                if (localEstimate != null) Text(localEstimate),
              ],
            ),
            value: Text(markupLabel,
                style: const TextStyle(color: SuvarnaTheme.deepGold)),
          ),
        ],
      ),
    );
  }
}

class _RateRow extends StatelessWidget {
  const _RateRow({
    required this.label,
    required this.amount,
    required this.metal,
    required this.selected,
    required this.onTap,
    this.qualification,
    this.featured = false,
  });

  final String label;
  final String? qualification;
  final double amount;
  final Metal metal;
  final bool selected;
  final bool featured;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final color = metal == Metal.gold && !featured
        ? SuvarnaTheme.ink
        : SuvarnaTheme.colors(metal).foreground;
    return SuvarnaRuleRow(
      onTap: onTap,
      selected: selected,
      fill: featured ? SuvarnaTheme.featuredGold : null,
      label: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: theme.titleMedium?.copyWith(
                color: color,
                fontFamily: metal == Metal.gold ? null : SuvarnaTheme.serif,
                fontWeight: FontWeight.w800,
                decoration: selected ? TextDecoration.underline : null,
              )),
          if (qualification != null)
            Text(qualification!, style: theme.bodySmall),
        ],
      ),
      value: Text('₹${formatInr(amount)}',
          style: (featured ? theme.headlineSmall : theme.titleMedium)?.copyWith(
            color: color,
            fontFamily: SuvarnaTheme.sans,
            fontFeatures: SuvarnaTheme.figures,
            fontWeight: FontWeight.w800,
          )),
    );
  }
}

String _formatIst(DateTime date) {
  final ist = date.toUtc().add(const Duration(hours: 5, minutes: 30));
  final day = historyDateLabel(ist);
  final hour = ist.hour % 12 == 0 ? 12 : ist.hour % 12;
  final minute = ist.minute.toString().padLeft(2, '0');
  return '$day at $hour:$minute ${ist.hour < 12 ? 'am' : 'pm'} IST';
}
