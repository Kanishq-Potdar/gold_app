import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../app/suvarna_theme.dart';
import '../../data/price_history.dart';
import 'history_plot.dart';
import 'history_screen.dart';

class HomeHistoryPreview extends StatefulWidget {
  const HomeHistoryPreview({
    super.key,
    required this.repository,
    required this.metal,
    required this.purity,
    required this.lastChecked,
  });

  final PriceHistoryRepository repository;
  final Metal metal;
  final GoldPurity purity;
  final DateTime lastChecked;

  @override
  State<HomeHistoryPreview> createState() => _HomeHistoryPreviewState();
}

class _HomeHistoryPreviewState extends State<HomeHistoryPreview> {
  late Future<PriceHistory> _week =
      widget.repository.history(widget.metal, HistoryRange.week);

  @override
  void didUpdateWidget(HomeHistoryPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.metal != widget.metal ||
        oldWidget.lastChecked != widget.lastChecked ||
        oldWidget.repository != widget.repository) {
      _week = widget.repository.history(widget.metal, HistoryRange.week);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PriceHistory>(
        future: _week,
        builder: (context, snapshot) {
          final done = snapshot.connectionState == ConnectionState.done;
          final history = done ? snapshot.data : null;
          final label = !done
              ? 'Loading 1-week trend…'
              : history == null
                  ? 'Trend unavailable'
                  : history.points.isEmpty
                      ? 'No recorded prices this week'
                      : history.coverage;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (history != null && history.points.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: SuvarnaTheme.panel(
                    color: SuvarnaTheme.ivory,
                    radius: SuvarnaTheme.tileRadius,
                    shadows: const [],
                  ),
                  child: HistoryPlot(
                    history: history,
                    purity: widget.purity,
                    accent: widget.metal.accent,
                    height: 48,
                  ),
                ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(label, style: Theme.of(context).textTheme.bodySmall),
                  TextButton.icon(
                    icon: const Icon(Icons.show_chart, size: 18),
                    label: const Text('Price history'),
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                          builder: (context) => HistoryScreen(
                                metal: widget.metal,
                                initialPurity: widget.purity,
                                repository: widget.repository,
                                initialWeek: snapshot.hasError ? null : _week,
                              )),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      );
}
