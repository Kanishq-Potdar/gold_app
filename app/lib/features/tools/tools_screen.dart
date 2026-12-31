import 'package:flutter/material.dart';

import '../../app/suvarna_layout.dart';
import '../../app/suvarna_theme.dart';
import '../../domain/metal.dart';
import 'tool_grid.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key, required this.onCalculator, this.onHistory});

  final VoidCallback onCalculator;
  final ValueChanged<Metal>? onHistory;

  @override
  Widget build(BuildContext context) => ListView(
        padding: SuvarnaTheme.pageInsets,
        children: [
          const SuvarnaHeading('Tools'),
          const SizedBox(height: SuvarnaTheme.section),
          ToolGrid(actions: [
            ...ToolAction.quick(context, onCalculator),
            if (onHistory case final openHistory?)
              for (final metal in Metal.values)
                ToolAction('${metal.label} rate history', Icons.show_chart,
                    () => openHistory(metal)),
          ]),
        ],
      );
}
