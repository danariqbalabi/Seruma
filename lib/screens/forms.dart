import 'package:flutter/material.dart';

import '../core/workspace.dart';

class EntryField {
  const EntryField(
    this.key,
    this.label, {
    this.options,
    this.date = false,
    this.money = false,
  });
  final String key;
  final String label;
  final List<String>? options;
  final bool date;
  final bool money;
}

Future<Data?> entryForm(
  BuildContext context,
  String title,
  List<EntryField> fields,
) => showDialog<Data>(context: context, builder: (_) => _Form(title, fields));

class _Form extends StatefulWidget {
  const _Form(this.title, this.fields);
  final String title;
  final List<EntryField> fields;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final key = GlobalKey<FormState>();
  final Data values = {};
  @override
  void initState() {
    super.initState();
    for (final field in widget.fields) {
      if (field.date && field.key != 'birth') {
        values[field.key] = dateText(DateTime.now());
      }
      if (field.options != null) values[field.key] = field.options!.first;
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    content: SizedBox(
      width: 380,
      child: Form(
        key: key,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final field in widget.fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: switch (field) {
                  EntryField(date: true) => FormField<String>(
                    initialValue: values[field.key] as String?,
                    validator: (value) =>
                        value == null ? 'Pilih tanggal' : null,
                    builder: (state) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: Text(
                            '${field.label} · ${state.value ?? 'pilih'}',
                          ),
                          onPressed: () async {
                            final now = DateTime.now();
                            final date = await showDatePicker(
                              context: context,
                              firstDate: DateTime(1920),
                              lastDate: field.key == 'birth'
                                  ? now
                                  : DateTime(now.year + 3),
                              initialDate:
                                  DateTime.tryParse(state.value ?? '') ??
                                  (field.key == 'birth' ? DateTime(1990) : now),
                            );
                            if (date != null && mounted) {
                              values[field.key] = dateText(date);
                              state.didChange(values[field.key] as String);
                            }
                          },
                        ),
                        if (state.errorText != null)
                          Text(
                            state.errorText!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                      ],
                    ),
                  ),
                  EntryField(options: final List<String> options) =>
                    DropdownButtonFormField<String>(
                      initialValue: options.first,
                      decoration: InputDecoration(labelText: field.label),
                      items: options
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(item),
                            ),
                          )
                          .toList(),
                      onChanged: (value) => values[field.key] = value,
                    ),
                  _ => TextFormField(
                    decoration: InputDecoration(labelText: field.label),
                    maxLength: field.key == 'note'
                        ? 2000
                        : field.money
                        ? 10
                        : 100,
                    maxLines: field.key == 'note' ? 3 : 1,
                    keyboardType: field.money
                        ? TextInputType.number
                        : TextInputType.text,
                    validator: (raw) {
                      final value = raw?.trim() ?? '';
                      if (value.isEmpty) return 'Wajib diisi';
                      final amount = int.tryParse(value);
                      if (field.money &&
                          (amount == null ||
                              amount <= 0 ||
                              amount > 1000000000)) {
                        return 'Masukkan rupiah tanpa tanda baca';
                      }
                      return null;
                    },
                    onSaved: (raw) => values[field.key] = field.money
                        ? int.parse(raw!.trim())
                        : raw!.trim(),
                  ),
                },
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          if (key.currentState!.validate()) {
            key.currentState!.save();
            final birth = values['birth'] as String?;
            if (birth != null) {
              final start = DateTime.parse(values['date'] as String);
              final hired = DateTime.parse(birth);
              final years =
                  start.year -
                  hired.year -
                  ((start.month < hired.month ||
                          (start.month == hired.month && start.day < hired.day))
                      ? 1
                      : 0);
              if (years < 18) {
                showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    content: const Text(
                      'Untuk perekrutan baru, usia pada tanggal mulai kerja harus minimal 18 tahun.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Kembali'),
                      ),
                    ],
                  ),
                );
                return;
              }
            }
            Navigator.pop(context, values);
          }
        },
        child: const Text('Simpan'),
      ),
    ],
  );
}
