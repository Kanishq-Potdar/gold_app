import 'package:flutter/material.dart';

import 'metal.dart';
import 'suvarna_layout.dart';
import 'suvarna_theme.dart';

class MetalPurityBar extends StatelessWidget {
  const MetalPurityBar(
      {super.key, required this.value, required this.onChanged});

  final MetalPurity value;
  final ValueChanged<MetalPurity> onChanged;

  static const _compactLabelSize = 10.5;

  static double singleRowWidth(Metal metal, TextScaler scaler) {
    final (count, longestLabel) = switch (metal) {
      Metal.gold => (4, 3),
      Metal.silver => (SilverPurity.values.length, 3),
      Metal.platinum => (PlatinumPurity.values.length, 5),
    };
    final textSize = scaler.scale(metal == Metal.gold ? 12 : _compactLabelSize);
    return count * (longestLabel * textSize * .57 + 8);
  }

  Widget _slider<T extends MetalPurity>(
    T selected,
    Iterable<T> grades, {
    String? group,
  }) =>
      SuvarnaSlider<T>(
        label:
            '${selected.metal.label} purity${group == null ? '' : ', $group'}',
        value: grades.contains(selected) ? selected : null,
        options: {for (final grade in grades) grade: grade.label},
        onChanged: onChanged,
        labelSize: selected.metal == Metal.gold ? null : _compactLabelSize,
      );

  Widget _adaptiveBar<T extends MetalPurity>(
    T selected,
    List<T> grades,
  ) =>
      LayoutBuilder(builder: (context, constraints) {
        final minWidth =
            singleRowWidth(selected.metal, MediaQuery.textScalerOf(context));
        if (constraints.maxWidth >= minWidth) return _slider(selected, grades);
        final first = grades.take(grades.length ~/ 2);
        final last = grades.skip(grades.length ~/ 2);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _slider(selected, first,
                group: '${first.first.label} to ${first.last.label}'),
            const SizedBox(height: SuvarnaTheme.small),
            _slider(selected, last,
                group: '${last.first.label} to ${last.last.label}'),
          ],
        );
      });

  @override
  Widget build(BuildContext context) => switch (value) {
        final GoldPurity grade => _slider(grade, GoldPurity.values.reversed),
        final PlatinumPurity grade =>
          _adaptiveBar(grade, PlatinumPurity.values),
        final SilverPurity grade => _adaptiveBar(grade, SilverPurity.values),
      };
}
