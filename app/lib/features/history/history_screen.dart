import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../app/suvarna_layout.dart';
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
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: SuvarnaTheme.maxWidth),
            child: SingleChildScrollView(
              padding: SuvarnaTheme.pageInsets,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SuvarnaHeading('${metal.label} rate history'),
                  const SizedBox(height: SuvarnaTheme.gutter),
                  SuvarnaSlider<HistoryRange>(
                    label: 'History range',
                    value: _range,
                    options: {
                      for (final range in HistoryRange.values)
                        range: range.label.toLowerCase()
                    },
                    onChanged: _select,
                  ),
                  const SizedBox(height: SuvarnaTheme.gutter),
                  FutureBuilder<PriceHistory>(
                    future: _history,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Text('Loading price history…');
                      }
                      final history = snapshot.data;
                      if (history == null) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(snapshot.error == RatesFailure.offline
                                ? 'Offline or network unavailable. History could not load.'
                                : 'Could not load price history.'),
                            TextButton(
                                onPressed: () => _select(_range),
                                child: const Text('Retry history')),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            history.isSpotPreview
                                ? 'Spot history preview from Metals.dev in rupees per gram'
                                : '${RateSource.forMetal(metal).label} rates in rupees per gram',
                            style: const TextStyle(color: SuvarnaTheme.muted),
                          ),
                          const SizedBox(height: SuvarnaTheme.small),
                          if (metal == Metal.gold &&
                              !history.isSpotPreview) ...[
                            SuvarnaSlider<GoldPurity>(
                              label: 'Gold purity',
                              value: _purity,
                              options: {
                                for (final grade in GoldPurity.values.reversed)
                                  grade: grade.label
                              },
                              onChanged: (grade) =>
                                  setState(() => _purity = grade),
                            ),
                            const SizedBox(height: SuvarnaTheme.small),
                          ],
                          _HistoryContent(history: history, purity: _purity),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryContent extends StatelessWidget {
  const _HistoryContent({required this.history, required this.purity});

  final PriceHistory history;
  final GoldPurity purity;

  @override
  Widget build(BuildContext context) {
    final points = history.points;
    final primary = Theme.of(context).colorScheme.primary;
    final type = Theme.of(context).textTheme;
    final values = points.map((point) => point.amount(purity)).toList();
    final rows = <Widget>[];
    if (points.length > 1) {
      var lowIndex = 0;
      var highIndex = 0;
      for (var index = 1; index < values.length; index++) {
        if (values[index] < values[lowIndex]) lowIndex = index;
        if (values[index] > values[highIndex]) highIndex = index;
      }
      rows.addAll([
        _row('High on ${historyDateLabel(points[highIndex].day)}',
            _formatRate(values[highIndex])),
        _row('Low on ${historyDateLabel(points[lowIndex].day)}',
            _formatRate(values[lowIndex])),
        _row('Change from first to last',
            _changeLabel(values.last - values.first)),
      ]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(history.coverage,
            style: const TextStyle(color: SuvarnaTheme.muted)),
        const SizedBox(height: SuvarnaTheme.gutter),
        if (points.isEmpty)
          const Text('No recorded prices in this range.')
        else ...[
          Text(_formatRate(values.last),
              style: type.displaySmall?.copyWith(
                  color: primary, fontFeatures: SuvarnaTheme.figures)),
          Text('Latest recorded rate on ${historyDateLabel(points.last.day)}'),
          const SizedBox(height: SuvarnaTheme.gutter),
          HistoryPlot(
              history: history,
              purity: purity,
              accent: primary,
              height: 150,
              showScale: true),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(historyDateLabel(history.window.startDay)),
              Text(historyDateLabel(history.window.endDay)),
            ],
          ),
          const SizedBox(height: SuvarnaTheme.gutter),
          Text(points.length == 1
              ? 'One recorded day. A trend needs at least two.'
              : 'Latest observation per recorded day. Gaps are left blank.'),
          const SizedBox(height: SuvarnaTheme.section),
          ...rows,
          const SizedBox(height: SuvarnaTheme.gutter),
          Text('Recorded prices', style: type.titleMedium),
          const SizedBox(height: SuvarnaTheme.small),
          for (var index = points.length - 1; index >= 0; index--)
            _row(historyDateLabel(points[index].day),
                _formatRate(values[index])),
        ],
        const SizedBox(height: SuvarnaTheme.gutter),
        const Text('Excludes GST and making charges',
            style: TextStyle(color: SuvarnaTheme.muted)),
      ],
    );
  }

  Widget _row(String label, String value) => SuvarnaRuleRow(
        label: Text(label),
        value: Text(value,
            style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: SuvarnaTheme.figures)),
      );
}

String _formatRate(double amount) => '₹${formatInr(amount)}';

String _changeLabel(double amount) => roundInrToPaise(amount.abs()) == 0
    ? 'No change'
    : '${amount < 0 ? '−' : '+'}${_formatRate(amount)}';
