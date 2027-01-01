import 'package:flutter/material.dart';

import '../../app/suvarna_layout.dart';
import '../../app/suvarna_theme.dart';
import '../../domain/metal.dart';
import 'tool_grid.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({
    super.key,
    required this.onCalculator,
    required this.themeMode,
    required this.onThemeModeChanged,
    this.onHistory,
  });

  final VoidCallback onCalculator;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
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
          const SizedBox(height: SuvarnaTheme.section),
          Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: SuvarnaTheme.small),
          SuvarnaSlider<ThemeMode>(
            label: 'Appearance',
            value: themeMode,
            options: const {
              ThemeMode.system: 'System',
              ThemeMode.light: 'Light',
              ThemeMode.dark: 'Dark',
            },
            onChanged: onThemeModeChanged,
          ),
        ],
      );
}
