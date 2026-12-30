import 'package:flutter/material.dart';

import 'suvarna_theme.dart';

class SuvarnaHeading extends StatelessWidget {
  const SuvarnaHeading(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(label, style: Theme.of(context).textTheme.headlineLarge),
      );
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
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: SuvarnaTheme.border)),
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
