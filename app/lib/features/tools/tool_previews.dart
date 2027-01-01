import 'package:flutter/material.dart';

import '../../app/suvarna_layout.dart';
import '../../app/suvarna_theme.dart';
import '../../domain/metal.dart';

enum ToolPreview {
  goldLoan('Gold loan EMI', Icons.payments_outlined),
  oldGold('Old gold exchange', Icons.swap_horiz_rounded);

  const ToolPreview(this.title, this.icon);

  final String title;
  final IconData icon;

  void open(BuildContext context) {
    Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (context) => Theme(
        data: SuvarnaTheme.forMetal(Metal.gold,
            brightness: Theme.of(context).brightness),
        child: ToolPreviewScreen(preview: this),
      ),
    ));
  }
}

class ToolPreviewScreen extends StatefulWidget {
  const ToolPreviewScreen({super.key, required this.preview});

  final ToolPreview preview;

  @override
  State<ToolPreviewScreen> createState() => _ToolPreviewScreenState();
}

class _ToolPreviewScreenState extends State<ToolPreviewScreen> {
  bool _byWeight = false;

  @override
  Widget build(BuildContext context) {
    final isLoan = widget.preview == ToolPreview.goldLoan;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: SuvarnaTheme.maxWidth),
            child: ListView(
              padding: SuvarnaTheme.pageInsets,
              children: [
                SuvarnaHeading(widget.preview.title),
                const SizedBox(height: 4),
                Text('Layout preview. No estimate is calculated.',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: SuvarnaTheme.section),
                if (isLoan) ...[
                  SuvarnaSlider<bool>(
                    label: 'Loan estimate mode',
                    value: _byWeight,
                    options: const {false: 'Loan amount', true: 'Gold weight'},
                    onChanged: (byWeight) =>
                        setState(() => _byWeight = byWeight),
                  ),
                  const SizedBox(height: SuvarnaTheme.gutter),
                ],
                if (!isLoan || _byWeight) ...[
                  const _PreviewField(label: 'Gold weight', unit: 'g'),
                  const _PreviewField(label: 'Gold purity', unit: 'K'),
                ] else
                  const _PreviewField(label: 'Loan amount', unit: '₹'),
                if (isLoan) ...[
                  const _PreviewField(label: 'Annual interest rate', unit: '%'),
                  const _PreviewField(label: 'Loan tenure', unit: 'months'),
                  const _PreviewField(label: 'Loan-to-value', unit: '%'),
                ] else
                  const _PreviewField(label: 'Deduction', unit: '%'),
                const SizedBox(height: 4),
                const Divider(),
                Text(
                    isLoan
                        ? 'Estimated monthly EMI'
                        : 'Estimated exchange value',
                    style: text.titleMedium),
                Text('—', style: text.displaySmall),
                if (isLoan) ...[
                  const SuvarnaRuleRow(
                      label: Text('Estimated loan amount'), value: Text('—')),
                  const SuvarnaRuleRow(
                      label: Text('Estimated total interest'),
                      value: Text('—')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewField extends StatelessWidget {
  const _PreviewField({required this.label, required this.unit});

  final String label;
  final String unit;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: SuvarnaTheme.gutter),
        child: InputDecorator(
          decoration: InputDecoration(labelText: label),
          child: Text('— $unit',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
      );
}
