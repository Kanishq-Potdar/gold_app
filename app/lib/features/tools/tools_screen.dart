import 'package:flutter/material.dart';

import '../../app/suvarna_theme.dart';
import '../../domain/metal.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key, required this.onCalculator, this.onHistory});

  final VoidCallback onCalculator;
  final ValueChanged<Metal>? onHistory;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(SuvarnaTheme.margin),
      children: [
        Text('TOOLS & UTILITIES', style: type.labelLarge),
        const SizedBox(height: SuvarnaTheme.gutter),
        _ToolLink(
          title: 'Price Calculator',
          subtitle: 'Estimate weight or cost with making charges and GST',
          icon: Icons.calculate_outlined,
          onTap: onCalculator,
        ),
        if (onHistory != null) ...[
          const SizedBox(height: SuvarnaTheme.section),
          Text('RATE HISTORY', style: type.labelLarge),
          const SizedBox(height: SuvarnaTheme.gutter),
          for (final metal in Metal.values)
            Padding(
              padding: const EdgeInsets.only(bottom: SuvarnaTheme.gutter),
              child: _ToolLink(
                title: '${metal.label} Rate History',
                subtitle: '1 Week and 1 Month',
                icon: Icons.show_chart,
                metal: metal,
                onTap: () => onHistory!(metal),
              ),
            ),
        ],
      ],
    );
  }
}

class _ToolLink extends StatelessWidget {
  const _ToolLink({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.metal,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final Metal? metal;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = metal == null ? null : SuvarnaTheme.colors(metal!);
    return DecoratedBox(
      decoration: SuvarnaTheme.panel(radius: SuvarnaTheme.tileRadius),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: SuvarnaTheme.tileRadius,
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          title: Text(title),
          subtitle: Text(subtitle),
          leading: DecoratedBox(
            decoration: SuvarnaTheme.panel(
              color: palette?.tint ?? scheme.secondaryContainer,
              radius: SuvarnaTheme.tileRadius,
              shadows: const [],
            ),
            child: Padding(
              padding: const EdgeInsets.all(SuvarnaTheme.gutter),
              child: Icon(icon, color: palette?.foreground ?? scheme.primary),
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
    );
  }
}
