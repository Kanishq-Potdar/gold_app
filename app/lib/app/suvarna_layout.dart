import 'package:flutter/cupertino.dart' show CupertinoSlidingSegmentedControl;
import 'package:flutter/material.dart';

import 'suvarna_theme.dart';

/// An equal-width selector with a sliding thumb, supporting taps and drags.
class SuvarnaSlider<T extends Object> extends StatelessWidget {
  const SuvarnaSlider({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.labelSize,
  });

  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T>? onChanged;
  final double? labelSize;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme.bodySmall;
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: label,
      child: CupertinoSlidingSegmentedControl<T>(
        groupValue: value,
        backgroundColor: colors.surfaceContainer,
        thumbColor: colors.secondaryContainer,
        disabledChildren: onChanged == null ? options.keys.toSet() : <T>{},
        onValueChanged: (choice) {
          if (choice != null && choice != value) onChanged?.call(choice);
        },
        children: {
          for (final entry in options.entries)
            entry.key: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
                child: Center(
                  child: Text(
                    entry.value,
                    textAlign: TextAlign.center,
                    style: text?.copyWith(
                      fontSize: labelSize,
                      color: entry.key == value
                          ? colors.onSecondaryContainer
                          : colors.onSurfaceVariant,
                      fontWeight: entry.key == value
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        },
      ),
    );
  }
}

class SuvarnaHeading extends StatelessWidget {
  const SuvarnaHeading(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Text(label,
          style: theme.textTheme.headlineLarge?.copyWith(
              color: theme.brightness == Brightness.dark
                  ? theme.colorScheme.primary
                  : null)),
    );
  }
}

class SuvarnaRuleRow extends StatelessWidget {
  const SuvarnaRuleRow({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.selected = false,
    this.fill,
  });

  final Widget label;
  final Widget value;
  final VoidCallback? onTap;
  final bool selected;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 28),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [label, value],
            ),
          ),
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
            top: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Material(
          color: fill ?? Colors.transparent,
          child: onTap == null
              ? content
              : Semantics(
                  button: true,
                  selected: selected,
                  child: InkWell(onTap: onTap, child: content),
                ),
        ),
      ),
    );
  }
}
