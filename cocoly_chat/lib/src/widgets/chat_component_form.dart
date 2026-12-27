import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../cocoly_chat.dart';

class CocolyChatComponentForm extends StatefulWidget {
  const CocolyChatComponentForm({
    super.key,
    required this.fields,
    required this.submitLabel,
    required this.busy,
    required this.onSubmit,
  });

  final List<CocolyComponentField> fields;
  final String submitLabel;
  final bool busy;
  final ValueChanged<Map<String, Object>> onSubmit;

  @override
  State<CocolyChatComponentForm> createState() =>
      _CocolyChatComponentFormState();
}

class _CocolyChatComponentFormState extends State<CocolyChatComponentForm> {
  final Map<String, Object> _values = {};
  final Set<String> _missing = {};

  void _update(String id, Object? value) {
    setState(() {
      if (value == null || value == '') {
        _values.remove(id);
      } else {
        _values[id] = value;
      }
      _missing.remove(id);
    });
  }

  void _submit() {
    setState(() {
      _missing
        ..clear()
        ..addAll(
          widget.fields
              .where(
                (field) => field.required && !_values.containsKey(field.id),
              )
              .map((field) => field.id),
        );
    });
    if (_missing.isEmpty) widget.onSubmit(Map.of(_values));
  }

  InputDecoration _decoration(CocolyComponentField field, {String? hint}) {
    final icon = switch (field.type) {
      'email' => PhosphorIconsRegular.envelope,
      'phone' => PhosphorIconsRegular.phone,
      'date' => PhosphorIconsRegular.calendarBlank,
      _ => PhosphorIconsRegular.textT,
    };
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: _missing.contains(field.id)
            ? Colors.red.shade700
            : CocolyChatTheme.border,
      ),
    );
    return InputDecoration(
      border: outline,
      enabledBorder: outline,
      focusedBorder: outline,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      prefixIcon: Icon(icon, size: 16, color: CocolyChatTheme.secondaryText),
      counterText: '',
      hintText: hint,
      hintStyle: CocolyChatTheme.text(14, color: CocolyChatTheme.secondaryText),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      border: Border.all(color: CocolyChatTheme.border),
      borderRadius: BorderRadius.circular(12),
      color: CocolyChatTheme.surface,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final field in widget.fields) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  field.label,
                  style: CocolyChatTheme.text(13, weight: FontWeight.w600),
                ),
              ),
              if (field.required)
                Text(
                  'Required',
                  style: CocolyChatTheme.text(
                    11,
                    color: CocolyChatTheme.secondaryText,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (field.type == 'select' || field.type == 'boolean')
            DropdownButtonFormField<String>(
              icon: const Icon(PhosphorIconsRegular.caretDown, size: 18),
              initialValue: _values[field.id]?.toString(),
              isExpanded: true,
              style: CocolyChatTheme.text(14),
              decoration: _decoration(field, hint: 'Choose an option'),
              items:
                  (field.type == 'boolean'
                          ? const [
                              CocolyComponentOption(id: 'true', label: 'Yes'),
                              CocolyComponentOption(id: 'false', label: 'No'),
                            ]
                          : field.options)
                      .map(
                        (option) => DropdownMenuItem(
                          value: option.id,
                          child: Text(option.label),
                        ),
                      )
                      .toList(),
              onChanged: widget.busy
                  ? null
                  : (value) => _update(
                      field.id,
                      field.type == 'boolean' ? value == 'true' : value,
                    ),
            )
          else
            TextFormField(
              enabled: !widget.busy,
              style: CocolyChatTheme.text(14),
              maxLength: field.type == 'number' ? null : 2000,
              keyboardType: switch (field.type) {
                'email' => TextInputType.emailAddress,
                'phone' => TextInputType.phone,
                'number' => const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                'date' => TextInputType.datetime,
                _ => TextInputType.text,
              },
              decoration: _decoration(
                field,
                hint: field.type == 'date' ? 'YYYY-MM-DD' : null,
              ),
              onChanged: (value) {
                if (field.type == 'number') {
                  _update(field.id, num.tryParse(value));
                } else {
                  _update(field.id, value);
                }
              },
            ),
          if (_missing.contains(field.id))
            Text(
              'Choose an answer for ${field.label}.',
              style: CocolyChatTheme.text(12, color: Colors.red.shade700),
            ),
          const SizedBox(height: 14),
        ],
        FilledButton(
          onPressed: widget.busy ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: CocolyChatTheme.primaryText(context),
          ),
          child: Text(
            widget.busy ? 'Submitting…' : widget.submitLabel,
            style: CocolyChatTheme.text(
              14,
              weight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ],
    ),
  );
}
