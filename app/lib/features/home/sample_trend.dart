import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../app/suvarna_theme.dart';

class SampleTrend extends StatelessWidget {
  const SampleTrend({super.key, required this.metal});

  final Metal metal;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          runSpacing: 4,
          spacing: 8,
          children: [
            Text('Recent momentum',
                style: type.bodySmall?.copyWith(color: SuvarnaTheme.muted)),
            Text('7D SAMPLE TREND',
                style: type.labelSmall?.copyWith(color: SuvarnaTheme.muted)),
          ],
        ),
        const SizedBox(height: SuvarnaTheme.small),
        Container(
          height: 56,
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
          decoration: SuvarnaTheme.panel(
            color: SuvarnaTheme.ivory,
            radius: SuvarnaTheme.tileRadius,
            shadows: const [],
          ),
          child: Semantics(
            image: true,
            label: 'Illustrative seven-day trend for ${metal.label}',
            child: CustomPaint(painter: _TrendPainter(metal)),
          ),
        ),
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter(this.metal);

  final Metal metal;

  @override
  void paint(Canvas canvas, Size size) {
    final values = switch (metal) {
      Metal.gold => const [.11, .18, .22, .41, .49, .75, .91],
      Metal.silver => const [.12, .24, .31, .52, .59, .82, .88],
      Metal.platinum => const [.14, .20, .29, .48, .57, .80, .92],
    };
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(size.width * i / (values.length - 1),
            size.height * (1 - values[i])),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final next = points[i];
      final middleX = (previous.dx + next.dx) / 2;
      path.cubicTo(middleX, previous.dy, middleX, next.dy, next.dx, next.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(colors: [
            metal.accent.withAlpha(70),
            metal.accent,
          ]).createShader(Offset.zero & size)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.25);
    for (final index in [1, 3, 5, 6]) {
      canvas.drawCircle(points[index], 3.4, Paint()..color = metal.accent);
      canvas.drawCircle(
        points[index],
        index == 6 ? 1.1 : 2.1,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) => metal != oldDelegate.metal;
}
