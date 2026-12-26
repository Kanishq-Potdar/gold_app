import 'package:flutter/material.dart';

import '../../app/metal.dart';
import '../../data/rate_fixtures.dart';

class RatesPreview extends StatelessWidget {
  const RatesPreview({
    super.key,
    required this.metal,
    required this.purity,
    required this.onMetalChanged,
    required this.onPurityChanged,
  });

  final Metal metal;
  final GoldPurity purity;
  final ValueChanged<Metal> onMetalChanged;
  final ValueChanged<GoldPurity> onPurityChanged;

  @override
  Widget build(BuildContext context) {
    final typography = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 12),
          child: Text('Sample rates · Preview'),
        ),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: metal.tint),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                metal.label,
                style: typography.headlineSmall?.copyWith(color: metal.accent),
              ),
              const SizedBox(height: 8),
              if (metal == Metal.gold)
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final option in GoldPurity.values)
                      ChoiceChip(
                        label: Text(option.label),
                        selected: option == purity,
                        showCheckmark: false,
                        onSelected: (_) => onPurityChanged(option),
                      ),
                  ],
                )
              else
                Text(metal.standard!, style: typography.labelLarge),
              const SizedBox(height: 16),
              Text(
                '₹${sampleRate(metal, purity)}',
                style: typography.displaySmall?.copyWith(
                  color: metal.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Text('per gram'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final singleColumn =
                constraints.maxWidth < 280 ||
                MediaQuery.textScalerOf(context).scale(14) > 19;
            final width = singleColumn
                ? constraints.maxWidth
                : (constraints.maxWidth - 12) / 2;

            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final other in Metal.values.where((item) => item != metal))
                  SizedBox(
                    width: width,
                    child: Material(
                      color: other.tint,
                      borderRadius: BorderRadius.circular(20),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onMetalChanged(other),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                other.label,
                                style: typography.titleSmall?.copyWith(
                                  color: other.accent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(other.standard ?? purity.label),
                              const SizedBox(height: 8),
                              Text(
                                '₹${sampleRate(other, purity)} / g',
                                style: typography.titleMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
