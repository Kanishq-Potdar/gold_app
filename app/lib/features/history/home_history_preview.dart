import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../app/suvarna_theme.dart';
import '../../data/price_history.dart';
import '../../domain/pricing.dart';
import 'history_plot.dart';
import 'history_screen.dart';

class HomeHistoryPreview extends StatefulWidget {
  const HomeHistoryPreview({
    super.key,
    required this.repository,
    required this.metal,
    required this.purity,
    required this.onPurityChanged,
    required this.lastChecked,
    this.refresh = 0,
  });

  final PriceHistoryRepository repository;
  final Metal metal;
  final MetalPurity purity;
  final ValueChanged<MetalPurity> onPurityChanged;
  final DateTime lastChecked;
  final int refresh;

  @override
  State<HomeHistoryPreview> createState() => _HomeHistoryPreviewState();
}

class _HomeHistoryPreviewState extends State<HomeHistoryPreview> {
  late Future<PriceHistory> _week =
      widget.repository.history(widget.metal, HistoryRange.week);
  DateTime _requestedDay = historyIstDay(DateTime.now());

  @override
  void didUpdateWidget(HomeHistoryPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    final today = historyIstDay(DateTime.now());
    if (_requestedDay != today ||
        oldWidget.refresh != widget.refresh ||
        oldWidget.metal != widget.metal ||
        oldWidget.lastChecked != widget.lastChecked ||
        oldWidget.repository != widget.repository) {
      _week = widget.repository.history(widget.metal, HistoryRange.week);
      _requestedDay = today;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PriceHistory>(
        future: _week,
        builder: (context, snapshot) {
          final done = snapshot.connectionState == ConnectionState.done;
          final history = done ? snapshot.data : null;
          final hasPoints = history != null && history.points.isNotEmpty;
          return Semantics(
            button: true,
            label: 'Open price history',
            child: Material(
              color: SuvarnaTheme.metalOf(context, widget.metal).tint,
              borderRadius: SuvarnaTheme.tileRadius,
              child: InkWell(
                key: const ValueKey('home-history-graph'),
                borderRadius: SuvarnaTheme.tileRadius,
                onTap: () => HistoryScreen.open(
                  context,
                  metal: widget.metal,
                  purity: widget.purity,
                  onPurityChanged: widget.onPurityChanged,
                  repository: widget.repository,
                  initialWeek: snapshot.hasError ? null : _week,
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: hasPoints
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (history.isSpotPreview)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                    widget.metal == Metal.gold
                                        ? 'Spot history preview'
                                        : 'Spot history preview. ${purityEstimateBasis(defaultSpotEstimateFineness)}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                              ),
                            HistoryPlot(
                              history: history,
                              purity: widget.purity,
                              accent: Theme.of(context).colorScheme.primary,
                              height: 92,
                              showDays: true,
                            ),
                          ],
                        )
                      : ConstrainedBox(
                          constraints: const BoxConstraints(
                              minHeight: 92, minWidth: double.infinity),
                          child: Center(
                              child: Text(
                            !done
                                ? 'Loading 1-week trend…'
                                : history == null
                                    ? 'Trend unavailable'
                                    : 'No recorded prices this week',
                            textAlign: TextAlign.center,
                          )),
                        ),
                ),
              ),
            ),
          );
        },
      );
}
