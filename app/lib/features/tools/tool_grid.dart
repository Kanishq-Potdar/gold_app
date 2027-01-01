import 'package:flutter/material.dart';

import '../../app/suvarna_theme.dart';
import 'tool_previews.dart';

class ToolAction {
  const ToolAction(this.label, this.icon, this.onTap, {this.preview = false});

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool preview;

  static List<ToolAction> quick(
          BuildContext context, VoidCallback onCalculator) =>
      [
        ToolAction('Price calculator', Icons.calculate_outlined, onCalculator),
        for (final tool in ToolPreview.values)
          ToolAction(tool.title, tool.icon, () => tool.open(context),
              preview: true),
      ];
}

class ToolGrid extends StatelessWidget {
  const ToolGrid({super.key, required this.actions});

  final List<ToolAction> actions;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          const gap = SuvarnaTheme.small;
          final scaled = MediaQuery.textScalerOf(context).scale(12);
          final columns = constraints.maxWidth >= 280 && scaled <= 16 ? 3 : 2;
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: SuvarnaTheme.gutter,
            children: [
              for (final action in actions)
                SizedBox(width: width, child: _ToolIcon(action)),
            ],
          );
        },
      );
}

class _ToolIcon extends StatelessWidget {
  const _ToolIcon(this.action);

  final ToolAction action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: theme.colorScheme.onSurface,
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: action.onTap,
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(15),
            ),
            child:
                Icon(action.icon, color: theme.colorScheme.primary, size: 25),
          ),
          const SizedBox(height: 6),
          Text(action.label,
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
          if (action.preview)
            Text('Preview',
                style: text.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
