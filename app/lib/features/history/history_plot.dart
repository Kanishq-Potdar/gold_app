import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format_inr.dart';
import '../../data/price_history.dart';
import '../../domain/metal.dart';

class HistoryPlot extends StatelessWidget {
  const HistoryPlot({
    super.key,
    required this.history,
    required this.purity,
    required this.accent,
    required this.height,
    this.showScale = false,
    this.showDays = false,
  });

  final PriceHistory history;
  final GoldPurity purity;
  final Color accent;
  final double height;
  final bool showScale;
  final bool showDays;

  @override
  Widget build(BuildContext context) {
    final values = history.points.map((point) => point.amount(purity)).toList();
    final plot = SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _HistoryPainter(
          days: history.points
              .map((point) =>
                  point.day.difference(history.window.startDay).inDays)
              .toList(),
          values: values,
          windowDays: history.window.range.days,
          accent: accent,
          showDays: showDays,
        ),
      ),
    );
    return Semantics(
      image: true,
      label: [
        'Price history plot. ${history.coverage}.',
        if (values.isNotEmpty)
          'Latest recorded rate ${formatInr(values.last)} rupees per gram on '
              '${historyDateLabel(history.points.last.day)}.',
      ].join(' '),
      child: showDays && values.isNotEmpty
          ? _DatedPlot(
              window: history.window,
              plot: plot,
              height: height,
              high: formatInr(values.reduce(math.max)),
              low: formatInr(values.reduce(math.min)),
            )
          : showScale && values.isNotEmpty
              ? LayoutBuilder(builder: (context, constraints) {
                  final high = formatInr(values.reduce(math.max));
                  final low = formatInr(values.reduce(math.min));
                  return Row(
                    children: [
                      Expanded(child: plot),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * .44),
                        child: SizedBox(
                          height: height,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: high == low
                                ? MainAxisAlignment.center
                                : MainAxisAlignment.spaceBetween,
                            children: [
                              _ScaleLabel(high),
                              if (high != low) _ScaleLabel(low),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                })
              : plot,
    );
  }
}

class _DatedPlot extends StatelessWidget {
  const _DatedPlot({
    required this.window,
    required this.plot,
    required this.height,
    required this.high,
    required this.low,
  });

  final HistoryWindow window;
  final Widget plot;
  final double height;
  final String high;
  final String low;

  @override
  Widget build(BuildContext context) {
    final labels =
        Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11);
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < 218 ||
          MediaQuery.textScalerOf(context).scale(11) > 16 ||
          high.length > 12;
      final days = List.generate(window.range.days,
          (index) => window.startDay.add(Duration(days: index)));
      final chart = Column(
        children: [
          plot,
          const SizedBox(height: 3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final day in days)
                Expanded(
                  child: Tooltip(
                    message: historyDateLabel(day),
                    child: Text(
                      '${day.day}',
                      textAlign: TextAlign.center,
                      style: labels,
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
      if (compact) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              children: [
                Text('₹$high/g', style: labels),
                if (high != low) Text('₹$low/g', style: labels),
              ],
            ),
            chart,
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: chart),
          const SizedBox(width: 6),
          SizedBox(
            height: height,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: high == low
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.spaceBetween,
              children: [
                Text('₹$high/g', style: labels),
                if (high != low) Text('₹$low/g', style: labels),
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _ScaleLabel extends StatelessWidget {
  const _ScaleLabel(this.value);

  final String value;

  @override
  Widget build(BuildContext context) =>
      Text(value, style: Theme.of(context).textTheme.bodySmall);
}

class _HistoryPainter extends CustomPainter {
  const _HistoryPainter({
    required this.days,
    required this.values,
    required this.windowDays,
    required this.accent,
    required this.showDays,
  });

  final List<int> days;
  final List<double> values;
  final int windowDays;
  final Color accent;
  final bool showDays;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width < 12 || size.height < 12) return;
    const inset = 6.0;
    final width = size.width - 2 * inset;
    final height = size.height - 2 * inset;
    final guide = Paint()..color = accent.withAlpha(35);
    double positionFor(int day) => showDays
        ? size.width * (day + .5) / windowDays
        : inset + width * day / (windowDays - 1);
    if (showDays) {
      final dayGuide = Paint()..color = accent.withAlpha(20);
      for (var day = 0; day < windowDays; day++) {
        final x = positionFor(day);
        canvas.drawLine(Offset(x, inset), Offset(x, inset + height), dayGuide);
      }
    }
    for (final fraction in [0.0, 0.5, 1.0]) {
      final y = inset + height * fraction;
      canvas.drawLine(Offset(inset, y), Offset(size.width - inset, y), guide);
    }
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final line = Paint()
      ..color = accent
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path();
    Offset? previous;
    for (var i = 0; i < values.length; i++) {
      final relative = high == low ? 0.5 : (high - values[i]) / (high - low);
      final point = Offset(positionFor(days[i]), inset + height * relative);
      if (previous != null && days[i] == days[i - 1] + 1) {
        final midpoint = (previous.dx + point.dx) / 2;
        path.cubicTo(
            midpoint, previous.dy, midpoint, point.dy, point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
        // Mark a single recorded observation without joining missing days.
        if (i + 1 == days.length || days[i + 1] != days[i] + 1) {
          canvas.drawLine(point.translate(0, -4), point.translate(0, 4), line);
        }
      }
      previous = point;
    }
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(_HistoryPainter old) =>
      old.values != values ||
      old.days != days ||
      old.windowDays != windowDays ||
      old.showDays != showDays ||
      old.accent != accent;
}
