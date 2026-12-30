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
  });

  final PriceHistory history;
  final GoldPurity purity;
  final Color accent;
  final double height;
  final bool showScale;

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
      child: showScale && values.isNotEmpty
          ? LayoutBuilder(builder: (context, constraints) {
              final high = formatInr(values.reduce(math.max));
              final low = formatInr(values.reduce(math.min));
              return Row(
                children: [
                  Expanded(child: plot),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints:
                        BoxConstraints(maxWidth: constraints.maxWidth * .44),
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
  });

  final List<int> days;
  final List<double> values;
  final int windowDays;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width < 12 || size.height < 12) return;
    const inset = 6.0;
    final width = size.width - 2 * inset;
    final height = size.height - 2 * inset;
    final guide = Paint()..color = accent.withAlpha(35);
    for (final fraction in [0.0, 0.5, 1.0]) {
      final y = inset + height * fraction;
      canvas.drawLine(Offset(inset, y), Offset(size.width - inset, y), guide);
    }
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final line = Paint()
      ..color = accent
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    Offset? previous;
    for (var i = 0; i < values.length; i++) {
      final relative = high == low ? 0.5 : (high - values[i]) / (high - low);
      final point = Offset(inset + width * days[i] / (windowDays - 1),
          inset + height * relative);
      if (previous != null && days[i] == days[i - 1] + 1) {
        canvas.drawLine(previous, point, line);
      }
      canvas.drawCircle(point, 3, line);
      previous = point;
    }
  }

  @override
  bool shouldRepaint(_HistoryPainter old) =>
      old.values != values ||
      old.days != days ||
      old.windowDays != windowDays ||
      old.accent != accent;
}
