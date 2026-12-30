import 'package:flutter/material.dart';

import '../../app/suvarna_theme.dart';
import '../../core/decimal_input.dart';
import '../../domain/metal.dart';
import '../../domain/pricing.dart';

class MarkupEditor extends StatefulWidget {
  const MarkupEditor({
    super.key,
    required this.metal,
    required this.initial,
    required this.onSave,
  });

  final Metal metal;
  final JewellerMarkup? initial;
  final Future<void> Function(JewellerMarkup?) onSave;

  @override
  State<MarkupEditor> createState() => _MarkupEditorState();
}

class _MarkupEditorState extends State<MarkupEditor> {
  late final TextEditingController _amount;
  late MarkupType _type;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(text: widget.initial?.value.toString());
    _type = widget.initial?.type ?? MarkupType.perGram;
  }

  Future<void> _save({bool clear = false}) async {
    JewellerMarkup? markup;
    if (!clear) {
      final amount =
          parseDecimalInput(_amount.text, money: _type == MarkupType.perGram);
      if (amount == null) {
        setState(() => _error = 'Enter a non-negative amount.');
        return;
      }
      try {
        roundInrToPaise(amount);
        markup = _type == MarkupType.perGram
            ? JewellerMarkup.perGram(amount)
            : JewellerMarkup.percent(amount);
      } on ArgumentError {
        setState(() => _error = 'Enter a smaller amount.');
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(markup);
      if (mounted) Navigator.of(context).pop();
    } on Exception {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save on this device.';
        });
      }
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              24, 16, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text('${widget.metal.label} jeweller markup',
                          style: Theme.of(context).textTheme.headlineSmall)),
                  IconButton(
                    tooltip: 'Close markup',
                    onPressed:
                        _saving ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text('Saved on this device for this metal.'),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                for (final type in MarkupType.values)
                  SuvarnaChoiceChip(
                    label: Text(type == MarkupType.perGram ? '₹/g' : '%'),
                    selected: _type == type,
                    onSelected: _saving
                        ? null
                        : (_) {
                            if (_type == type) return;
                            setState(() {
                              _type = type;
                              _amount.clear();
                              _error = null;
                            });
                          },
                  ),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: _amount,
                enabled: !_saving,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Markup amount',
                  suffixText: _type == MarkupType.perGram ? '₹/g' : '%',
                  errorText: _error,
                ),
                onSubmitted: (_) {
                  if (!_saving) _save();
                },
              ),
              const SizedBox(height: 16),
              Wrap(spacing: 8, children: [
                FilledButton(
                    onPressed: _saving ? null : _save,
                    child: const Text('Save markup')),
                if (widget.initial != null)
                  TextButton(
                      onPressed: _saving ? null : () => _save(clear: true),
                      child: const Text('Clear markup')),
              ]),
            ],
          ),
        ),
      );
}
