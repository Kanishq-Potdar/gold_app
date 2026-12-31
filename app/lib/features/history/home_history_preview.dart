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
          final hasPoints = history != null && history.points.isNotEmpty;
          return Semantics(
            button: true,
            label: 'Open price history',
            child: Material(
              color: SuvarnaTheme.ivory,
              borderRadius: SuvarnaTheme.tileRadius,
              child: InkWell(
                key: const ValueKey('home-history-graph'),
                borderRadius: SuvarnaTheme.tileRadius,
                onTap: () => HistoryScreen.open(
                  context,
                  metal: widget.metal,
                  purity: widget.purity,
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
                                child: Text('Spot history preview',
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
