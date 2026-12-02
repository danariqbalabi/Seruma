import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/design.dart';
import '../core/rupiah.dart';
import '../core/workspace.dart';
import 'proofs.dart';

class EntryField {
  const EntryField(
    this.key,
    this.label, {
    this.options,
    this.date = false,
    this.money = false,
    this.proof = false,
    this.optional = false,
    this.initial,
  });
  final String key;
  final String label;
  final List<String>? options;
  final bool date;
  final bool money;
  final bool proof;
  final bool optional;
  final String? initial;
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
  Uint8List? photo;
  bool choosingPhoto = false;
  String? photoError;
  @override
  void initState() {
    super.initState();
    for (final field in widget.fields) {
      if (field.date && field.key != 'birth') {
        values[field.key] = field.initial ?? dateText(DateTime.now());
      }
      if (field.options != null) {
        values[field.key] = field.initial ?? field.options!.first;
      }
    }
  }

  Future<void> choosePhoto(ImageSource source) async {
    setState(() {
      choosingPhoto = true;
      photoError = null;
    });
    try {
      final selected = await pickProof(source);
      if (mounted && selected != null) setState(() => photo = selected);
    } catch (error) {
      if (mounted) {
        setState(
          () => photoError = error is FormatException
              ? error.message
              : 'Foto belum bisa dibuka. Coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => choosingPhoto = false);
    }
  }

  Widget proofField(EntryField field) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(field.label),
      if (photo != null)
        Image.memory(
          photo!,
          height: 90,
          fit: BoxFit.contain,
          semanticLabel: 'Bukti yang dipilih',
        ),
      if (choosingPhoto) const LinearProgressIndicator(),
      if (photoError != null) Text(photoError!),
      Wrap(
        spacing: 8,
        children: [
          TextButton.icon(
            onPressed: choosingPhoto
                ? null
                : () => choosePhoto(ImageSource.gallery),
            icon: const Icon(Icons.image_outlined),
            label: Text(photo == null ? 'Pilih foto' : 'Ganti foto'),
          ),
          TextButton(
            onPressed: choosingPhoto
                ? null
                : () => choosePhoto(ImageSource.camera),
            child: const Text('Kamera'),
          ),
          if (photo != null)
            TextButton(
              onPressed: choosingPhoto
                  ? null
                  : () => setState(() {
                      photo = null;
                      photoError = null;
                    }),
              child: const Text('Lepas foto'),
            ),
        ],
      ),
    ],
  );

  List<String> get scheduleNudges {
    final hours = int.tryParse(values['hours'] as String? ?? '');
    final rest = int.tryParse(values['rest'] as String? ?? '');
    if (hours == null || rest == null) return [];
    return [
      if (hours > 8 || hours * (7 - rest) > 48) 'Tinjau beban kerja. Pertimbangkan mengurangi jam atau menambah hari istirahat.',
      if (rest == 0) 'Pertimbangkan menyediakan hari istirahat setiap minggu.',
    ];
  }

  Widget taskChoices(EntryField field, List<String> options) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Text(field.label, style: Theme.of(context).textTheme.titleSmall),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final option in options)
            ChoiceChip(
              label: Text(switch (option) {
                'Harian selama 7 hari' => 'Harian · 7 hari',
                'Mingguan selama 4 minggu' => 'Mingguan · 4 minggu',
                _ => option,
              }),
              avatar: switch (option) {
                'Pagi' => const Icon(Icons.wb_twilight_rounded, size: 17),
                'Siang' => const Icon(Icons.wb_sunny_outlined, size: 17),
                'Sore' => const Icon(Icons.nights_stay_outlined, size: 17),
                _ => null,
              },
              selected: values[field.key] == option,
              onSelected: (_) => setState(() => values[field.key] = option),
              materialTapTargetSize: MaterialTapTargetSize.padded,
            ),
        ],
      ),
    ],
  );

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
                  EntryField(proof: true) => proofField(field),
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
                  EntryField(options: final List<String> options)
                      when field.key == 'repeat' || field.key == 'slot' =>
                    taskChoices(field, options),
                  EntryField(options: final List<String> options) =>
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: values[field.key] as String?,
                      decoration: InputDecoration(labelText: field.label),
                      items: options
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(item),
                            ),
                          )
                          .toList(),
                      onChanged: (value) =>
                          setState(() => values[field.key] = value),
                    ),
                  _ => TextFormField(
                    initialValue: field.initial,
                    decoration: InputDecoration(labelText: field.label),
                    inputFormatters: field.money
                        ? const [RupiahInputFormatter()]
                        : null,
                    maxLength: field.key == 'note'
                        ? (values.containsKey('hours') ? 1900 : 2000)
                        : field.money
                        ? null
                        : 100,
                    maxLines: field.key == 'note' ? 3 : 1,
                    keyboardType: field.money
                        ? TextInputType.number
                        : TextInputType.text,
                    validator: (raw) {
                      final value = raw?.trim() ?? '';
                      if (value.isEmpty) {
                        return field.optional ? null : 'Wajib diisi';
                      }
                      final amount = parseRupiah(value);
                      if (field.money &&
                          (amount == null ||
                              amount <= 0 ||
                              amount > 1000000000)) {
                        return 'Masukkan 1 sampai 1.000.000.000 rupiah';
                      }
                      return null;
                    },
                    onSaved: (raw) => values[field.key] = field.money
                        ? parseRupiah(raw!)!
                        : raw!.trim(),
                  ),
                },
              ),
            if (scheduleNudges.isNotEmpty)
              Card(
                color: yellowTint,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      [
                        'Kartu Kuning - saran penjadwalan',
                        ...scheduleNudges,
                      ].join('\n'),
                    ),
                  ),
                ),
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
        onPressed: choosingPhoto
            ? null
            : () {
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
                                (start.month == hired.month &&
                                    start.day < hired.day))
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
                  if (values['hours'] != null) {
                    final hours = values.remove('hours');
                    final rest = values.remove('rest');
                    values['note'] =
                        '$hours jam kerja efektif per hari. '
                        '$rest hari libur per minggu. ${values['note']}';
                  }
                  if (photo != null) {
                    values['proof_base64'] = base64Encode(photo!);
                  }
                  Navigator.pop(context, values);
                }
              },
        child: const Text('Simpan'),
      ),
    ],
  );
}
