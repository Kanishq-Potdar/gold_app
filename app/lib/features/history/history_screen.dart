import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../app/suvarna_theme.dart';
import '../../core/format_inr.dart';
import '../../data/home_rates.dart';
import '../../data/price_history.dart';
import '../../domain/pricing.dart';
import 'history_plot.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.repository,
    required this.metal,
    required this.initialPurity,
    this.initialWeek,
  });

  final PriceHistoryRepository repository;
  final Metal metal;
  final GoldPurity initialPurity;
  final Future<PriceHistory>? initialWeek;

  static Future<void> open(
    BuildContext context, {
    required PriceHistoryRepository repository,
    required Metal metal,
    required GoldPurity purity,
    Future<PriceHistory>? initialWeek,
  }) =>
      Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (context) => Theme(
          data: SuvarnaTheme.forMetal(metal),
          child: HistoryScreen(
            repository: repository,
            metal: metal,
            initialPurity: purity,
            initialWeek: initialWeek,
          ),
        ),
      ));

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  HistoryRange _range = HistoryRange.week;
  late GoldPurity _purity = widget.initialPurity;
  late Future<PriceHistory> _history =
      widget.initialWeek ?? widget.repository.history(widget.metal, _range);

  void _select(HistoryRange range) {
    setState(() {
      _range = range;
      _history = widget.repository.history(widget.metal, range);
    });
  }

  @override
  Widget build(BuildContext context) {
    final metal = widget.metal;
    final type = Theme.of(context).textTheme;
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(title: Text('${metal.label.toUpperCase()} RATE HISTORY')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: SuvarnaTheme.maxWidth),
            child: ListView(
              padding: const EdgeInsets.all(SuvarnaTheme.margin),
              children: [
                if (metal == Metal.gold)
                  Wrap(spacing: 6, children: [
                    for (final purity in GoldPurity.values.reversed)
                      SuvarnaChoiceChip(
                        label: Text(purity.label),
                        selected: _purity == purity,
                        onSelected: (_) => setState(() => _purity = purity),
                      ),
                  ]),
                Wrap(spacing: 8, children: [
                  for (final range in HistoryRange.values)
                    SuvarnaChoiceChip(
                      label: Text(range.label),
                      selected: _range == range,
                      onSelected: (_) {
                        if (range != _range) _select(range);
                      },
                    ),
                ]),
                const SizedBox(height: 12),
                FutureBuilder<PriceHistory>(
                  future: _history,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const _Card(child: Text('Loading price history…'));
                    }
                    final history = snapshot.data;
                    if (history == null) {
                      return _Card(
                          child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(snapshot.error == RatesFailure.offline
                              ? 'Offline or network unavailable. History could not load.'
                              : 'Could not load price history.'),
                          TextButton(
                              onPressed: () => _select(_range),
                              child: const Text('Retry history')),
                        ],
                      ));
                    }
                    final points = history.points;
                    final values =
                        points.map((point) => point.amount(_purity)).toList();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Card(
                            child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${RateSource.forMetal(metal).label} · ₹/g',
                                style: type.labelLarge),
                            Text(history.coverage, style: type.bodySmall),
                            if (points.length < _range.days)
                              Text('Partial coverage', style: type.labelLarge),
                            const SizedBox(height: 12),
                            if (points.isEmpty)
                              const Text('No recorded prices in this range.')
                            else ...[
                              Text('₹${formatInr(values.last)}',
                                  style: type.displaySmall
                                      ?.copyWith(color: primary)),
                              Text(
                                  'Latest recorded day · ${historyDateLabel(points.last.day)}'),
                              const SizedBox(height: 12),
                              HistoryPlot(
                                  history: history,
                                  purity: _purity,
                                  accent: primary,
                                  height: 150),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                      child: Text(historyDateLabel(
                                          history.window.startDay))),
                                  const SizedBox(width: SuvarnaTheme.small),
                                  Expanded(
                                      child: Text(
                                    historyDateLabel(history.window.endDay),
                                    textAlign: TextAlign.end,
                                  )),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                  points.length == 1
                                      ? 'One recorded day. A trend needs at least two.'
                                      : 'Latest observation per recorded day. Gaps are left blank.',
                                  style: type.bodySmall),
                            ],
                          ],
                        )),
                        if (points.length > 1) ...[
                          const SizedBox(height: 12),
                          _Card(
                              child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('RECORDED DAYS', style: type.labelSmall),
                              Text(
                                  'High · ₹${formatInr(values.reduce(math.max))}/g'),
                              Text(
                                  'Low · ₹${formatInr(values.reduce(math.min))}/g'),
                              Text(
                                  'Change from first to last · ${_changeLabel(values.last - values.first)}'),
                            ],
                          )),
                        ],
                        const SizedBox(height: 12),
                        Text(rateExclusions, style: type.bodySmall),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _changeLabel(double amount) => roundInrToPaise(amount.abs()) == 0
    ? 'No change'
    : '${amount < 0 ? '−' : '+'}₹${formatInr(amount.abs())}/g';

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        decoration: SuvarnaTheme.panel(),
        padding: const EdgeInsets.all(20),
        child: child,
      );
}
