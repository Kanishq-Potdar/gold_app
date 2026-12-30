import 'package:flutter/material.dart';

import '../../app/suvarna_layout.dart';
import '../../app/suvarna_theme.dart';
import '../../domain/metal.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key, required this.onCalculator, this.onHistory});

  final VoidCallback onCalculator;
  final ValueChanged<Metal>? onHistory;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: SuvarnaTheme.pageInsets,
      children: [
        const SuvarnaHeading('Tools'),
        const SizedBox(height: SuvarnaTheme.section),
        _ToolLink(
          title: 'Price calculator',
          description: 'Estimate cost or weight with making charges and GST',
          onTap: onCalculator,
        ),
        if (onHistory != null)
          for (final metal in Metal.values)
            _ToolLink(
              title: '${metal.label} rate history',
              description: 'View 1 week or 1 month of recorded rates',
              onTap: () => onHistory!(metal),
            ),
        const Divider(height: 1),
      ],
    );
  }
}

class _ToolLink extends StatelessWidget {
  const _ToolLink({
    required this.title,
    required this.description,
    required this.onTap,
  });

  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(title, style: Theme.of(context).textTheme.titleMedium),
            subtitle: Text(description,
                style: const TextStyle(color: SuvarnaTheme.muted)),
            onTap: onTap,
          ),
        ],
      );
}
