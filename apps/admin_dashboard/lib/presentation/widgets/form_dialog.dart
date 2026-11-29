import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../../domain/entities.dart';
import '../view_models.dart';

enum FieldType { text, multiline, integer, decimal, toggle, select, multi, email, password, date, dateTime, file }

class Field {
  const Field(
    this.key,
    this.label, {
    this.type = FieldType.text,
    this.required = true,
    this.options = const {},
    this.initial,
    this.help,
    this.purpose = 'catalog',
  });

  final String key;
  final String label;
  final FieldType type;
  final bool required;

  /// value -> label, for select and multi.
  final Map<String, String> options;
  final Object? initial;
  final String? help;

  /// Upload purpose for [FieldType.file].
  final String purpose;
}

/// Turns the raw editor values into the JSON body: blank optional values become null.
Map<String, dynamic> formBody(List<Field> fields, Map<String, Object?> values) {
  return {
    for (final field in fields)
      field.key: switch (field.type) {
        FieldType.toggle => values[field.key] ?? false,
        FieldType.multi => [...(values[field.key] as Set<String>? ?? const <String>{})],
        FieldType.integer => int.tryParse('${values[field.key] ?? ''}'),
        FieldType.dateTime =>
          values[field.key] == null || '${values[field.key]}'.isEmpty
              ? null
              : DateTime.tryParse('${values[field.key]}'.trim().replaceFirst(' ', 'T'))?.toUtc().toIso8601String(),
        _ => '${values[field.key] ?? ''}'.trim().isEmpty ? null : '${values[field.key]}'.trim(),
      },
  };
}

String? validateField(Field field, Object? value) {
  final text = '${value ?? ''}'.trim();
  if (field.type == FieldType.multi) {
    return field.required && (value as Set<String>? ?? const <String>{}).isEmpty ? 'Choose at least one' : null;
  }
  if (field.type == FieldType.toggle) return null;
  if (text.isEmpty) return field.required ? '${field.label} is required' : null;
  return switch (field.type) {
    FieldType.integer => int.tryParse(text) == null ? 'Enter a whole number' : null,
    FieldType.decimal => RegExp(r'^\d+(\.\d{1,6})?$|^-\d+(\.\d{1,6})?$').hasMatch(text) ? null : 'Enter a number',
    FieldType.email => text.contains('@') ? null : 'Enter a valid email',
    FieldType.date => RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text) ? null : 'Use YYYY-MM-DD',
    FieldType.dateTime => DateTime.tryParse(text.replaceFirst(' ', 'T')) == null ? 'Use YYYY-MM-DD HH:MM' : null,
    _ => null,
  };
}

/// Shows a form and submits it with [submit]. Stays open, showing the error, when the server rejects it.
Future<Object?> showFormDialog(
  BuildContext context, {
  required String title,
  required List<Field> fields,
  required Command Function(Map<String, dynamic> body) submit,
  String action = 'Save',
  String? message,
}) {
  return showDialog<Object?>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _FormDialog(title: title, fields: fields, submit: submit, action: action, message: message),
  );
}

class _FormDialog extends ConsumerStatefulWidget {
  const _FormDialog({
    required this.title,
    required this.fields,
    required this.submit,
    required this.action,
    this.message,
  });

  final String title;
  final String? message;
  final List<Field> fields;
  final Command Function(Map<String, dynamic>) submit;
  final String action;

  @override
  ConsumerState<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends ConsumerState<_FormDialog> {
  final _form = GlobalKey<FormState>();
  late final Map<String, Object?> _values = {
    for (final f in widget.fields)
      f.key: switch (f.type) {
        FieldType.toggle => f.initial as bool? ?? false,
        FieldType.multi => <String>{...((f.initial as Iterable?)?.map((e) => '$e') ?? const <String>[])},
        _ => f.initial?.toString() ?? '',
      },
  };
  String? _error;
  bool _busy = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref.read(actionProvider.notifier).run(widget.submit(formBody(widget.fields, _values)));
    if (!mounted) return;
    switch (result) {
      case ActionSuccess(:final data):
        Navigator.pop(context, data ?? true);
      case ActionFailure(:final message):
        setState(() {
          _busy = false;
          _error = message;
        });
    }
  }

  Future<void> _pickFile(Field field) async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null || !mounted) return;
    setState(() => _busy = true);
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final result = await ref.read(actionProvider.notifier).upload(field.purpose, bytes, file.name);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (result) {
        case ActionSuccess(:final data):
          _values[field.key] = data;
        case ActionFailure(:final message):
          _error = message;
      }
    });
  }

  Widget _input(Field field) {
    final key = ValueKey(field.key);
    InputDecoration decoration() => InputDecoration(
      labelText: field.required ? '${field.label} *' : field.label,
      helperText: field.help,
      helperMaxLines: 3,
    );
    switch (field.type) {
      case FieldType.toggle:
        return SwitchListTile(
          key: key,
          contentPadding: EdgeInsets.zero,
          title: Text(field.label),
          subtitle: field.help == null ? null : Text(field.help!),
          value: _values[field.key] as bool,
          onChanged: (v) => setState(() => _values[field.key] = v),
        );
      case FieldType.select:
        final current = _values[field.key] as String;
        return DropdownButtonFormField<String>(
          key: key,
          isExpanded: true,
          initialValue: field.options.containsKey(current) ? current : null,
          decoration: decoration(),
          items: [
            for (final e in field.options.entries)
              DropdownMenuItem(
                value: e.key,
                child: Text(e.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => _values[field.key] = v ?? '',
          validator: (v) => validateField(field, v),
        );
      case FieldType.multi:
        final selected = _values[field.key] as Set<String>;
        return FormField<Set<String>>(
          key: key,
          validator: (_) => validateField(field, selected),
          builder: (state) => InputDecorator(
            decoration: decoration().copyWith(errorText: state.errorText),
            child: Wrap(
              spacing: SlSpace.xs,
              runSpacing: SlSpace.xs,
              children: [
                for (final e in field.options.entries)
                  FilterChip(
                    label: Text(e.value),
                    selected: selected.contains(e.key),
                    showCheckmark: true,
                    selectedColor: SlColors.blush,
                    onSelected: (on) => setState(() => on ? selected.add(e.key) : selected.remove(e.key)),
                  ),
              ],
            ),
          ),
        );
      case FieldType.file:
        final id = _values[field.key] as String;
        return FormField<String>(
          key: key,
          validator: (_) => validateField(field, _values[field.key]),
          builder: (state) => InputDecorator(
            decoration: decoration().copyWith(errorText: state.errorText),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(id.isEmpty ? 'No file selected' : 'File ready'),
                TextButton.icon(
                  onPressed: _busy ? null : () => _pickFile(field),
                  icon: const SlGlyph(Icons.upload_file),
                  label: Text(id.isEmpty ? 'Choose image' : 'Replace'),
                ),
              ],
            ),
          ),
        );
      default:
        return TextFormField(
          key: key,
          initialValue: _values[field.key] as String,
          decoration: decoration(),
          obscureText: field.type == FieldType.password,
          maxLines: field.type == FieldType.multiline ? 4 : 1,
          keyboardType: switch (field.type) {
            FieldType.integer || FieldType.decimal => TextInputType.number,
            FieldType.email => TextInputType.emailAddress,
            FieldType.multiline => TextInputType.multiline,
            _ => TextInputType.text,
          },
          inputFormatters: field.type == FieldType.integer ? [FilteringTextInputFormatter.digitsOnly] : null,
          onChanged: (v) => _values[field.key] = v,
          validator: (v) => validateField(field, v),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.message != null) ...[Text(widget.message!), const SizedBox(height: SlSpace.sm)],
                for (final field in widget.fields) ...[
                  const SizedBox(height: SlSpace.xs),
                  _input(field),
                  const SizedBox(height: SlSpace.xxs),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: SlSpace.sm),
                    child: Text(_error!, style: const TextStyle(color: SlColors.error)),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        OutlinedButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(widget.action),
        ),
      ],
    );
  }
}
