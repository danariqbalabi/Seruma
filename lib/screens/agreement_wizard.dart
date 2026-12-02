import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/design.dart';
import '../core/workspace.dart';

class AgreementWizard extends StatefulWidget {
  const AgreementWizard({super.key, required this.initialScope});
  final String initialScope;

  @override
  State<AgreementWizard> createState() => _AgreementWizardState();
}

class _AgreementWizardState extends State<AgreementWizard> {
  final titles = [
    'Data pekerja',
    'Tugas dan upah',
    'Jadwal kerja',
    'Hak dan ringkasan',
  ];
  final form = GlobalKey<FormState>();
  late final scope = TextEditingController(text: widget.initialScope);
  final wage = TextEditingController();
  int step = 0, hours = 8, rest = 1, pause = 60;
  DateTime? birth;
  DateTime start = DateTime.now();
  bool identity = false, health = false, thr = true, insurance = true;
  String? error;

  @override
  void dispose() {
    scope.dispose();
    wage.dispose();
    super.dispose();
  }

  Future<void> pick(bool birthday) async {
    final now = DateTime.now();
    final result = await showDatePicker(
      context: context,
      initialDate: birthday ? birth ?? DateTime(now.year - 25) : start,
      firstDate: DateTime(1920),
      lastDate: birthday ? now : DateTime(now.year + 3),
    );
    if (result != null && mounted) {
      setState(() {
        if (birthday) {
          birth = result;
        } else {
          start = result;
        }
        error = null;
      });
    }
  }

  Widget definition(String term, String explanation) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton(
      child: Text(
        term,
        style: const TextStyle(decoration: TextDecoration.underline),
      ),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        builder: (_) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(term, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Text(explanation),
            ],
          ),
        ),
      ),
    ),
  );

  Widget number(
    String name,
    int current,
    List<int> options,
    ValueChanged<int> update,
  ) => DropdownButtonFormField<int>(
    initialValue: current,
    decoration: InputDecoration(labelText: name),
    items: options
        .map((v) => DropdownMenuItem(value: v, child: Text(v.toString())))
        .toList(),
    onChanged: (v) {
      if (v != null) setState(() => update(v));
    },
  );

  Widget toggle(String title, bool value, ValueChanged<bool> update) =>
      CheckboxListTile(
        title: Text(title),
        value: value,
        onChanged: (v) => setState(() => update(v ?? false)),
      );

  List<String> get warnings => [
    if (hours > 8 || hours * (7 - rest) > 48)
      'Pertimbangkan mengurangi jam kerja.',
    if (rest == 0) 'Bahas satu hari istirahat bersama.',
    if (!thr || !insurance)
      'Bahas pemenuhan THR dan jaminan sosial sebelum mengirim kesepakatan.',
  ];

  void next() {
    if (step == 0) {
      if (birth == null || !identity || !health) {
        setState(() => error = 'Lengkapi tanggal lahir dan kedua pernyataan.');
        return;
      }
      final b = birth!;
      final age =
          start.year -
          b.year -
          ((start.month < b.month ||
                  start.month == b.month && start.day < b.day)
              ? 1
              : 0);
      if (age < 18) {
        setState(
          () => error =
              'Usia untuk perekrutan baru minimal 18 tahun saat mulai kerja.',
        );
        return;
      }
    }
    if (step == 1 && !form.currentState!.validate()) return;
    if (step < 3) {
      setState(() {
        step++;
        error = null;
      });
      return;
    }
    final summary =
        '$hours jam kerja per hari, istirahat $pause menit, libur $rest hari per minggu. THR: ${thr ? 'direncanakan' : 'perlu dibahas'}. Jaminan sosial: ${insurance ? 'direncanakan' : 'perlu dibahas'}.';
    Navigator.pop(context, <String, dynamic>{
      'title': scope.text.trim(),
      'amount': int.parse(wage.text),
      'date': dateText(start),
      'birth': dateText(birth!),
      'note': summary,
      'terms': {
        'hours': hours,
        'break_minutes': pause,
        'rest_days': rest,
        'thr': thr,
        'insurance': insurance,
        'identity': identity,
        'health': health,
      },
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kesepakatan kerja')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          LinearProgressIndicator(value: (step + 1) / 4),
          const SizedBox(height: 16),
          Text('Langkah ${step + 1} dari 4'),
          Text(titles[step], style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 16),
          if (step == 0) ...[
            OutlinedButton(
              onPressed: () => pick(true),
              child: Text(
                'Tanggal lahir · ${birth == null ? 'Pilih tanggal' : dateText(birth!)}',
              ),
            ),
            OutlinedButton(
              onPressed: () => pick(false),
              child: Text('Mulai kerja · ${dateText(start)}'),
            ),
            toggle('Pekerja memiliki KTP-el', identity, (v) => identity = v),
            toggle(
              'Pekerja memiliki surat keterangan sehat',
              health,
              (v) => health = v,
            ),
          ],
          if (step == 1)
            Form(
              key: form,
              child: Column(
                children: [
                  TextFormField(
                    controller: scope,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Lingkup pekerjaan',
                    ),
                    validator: (v) => (v ?? '').trim().isEmpty
                        ? 'Isi tugas yang disepakati'
                        : null,
                  ),
                  TextFormField(
                    controller: wage,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Upah bulanan (Rp)',
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '') ?? 0;
                      return n < 1 || n > 1000000000
                          ? 'Isi nominal rupiah tanpa tanda baca'
                          : null;
                    },
                  ),
                ],
              ),
            ),
          if (step == 2) ...[
            definition(
              'Jam kerja efektif',
              'Waktu yang dipakai untuk bekerja. Hitung waktu istirahat secara terpisah.',
            ),
            Text('Total ${hours * (7 - rest)} jam kerja per minggu'),
            number(
              'Jam kerja efektif per hari',
              hours,
              List.generate(16, (i) => i + 1),
              (v) => hours = v,
            ),
            const SizedBox(height: 12),
            number('Istirahat per hari (menit)', pause, [
              0,
              15,
              30,
              45,
              60,
              90,
              120,
            ], (v) => pause = v),
            const SizedBox(height: 12),
            number(
              'Hari libur per minggu',
              rest,
              List.generate(7, (i) => i),
              (v) => rest = v,
            ),
          ],
          if (step == 3) ...[
            definition(
              'THR keagamaan',
              'Tunjangan hari raya adalah pembayaran untuk hari raya keagamaan. Periksa nominal dan tanggal pembayarannya bersama.',
            ),
            toggle('THR keagamaan direncanakan', thr, (v) => thr = v),
            toggle(
              'Jaminan sosial direncanakan',
              insurance,
              (v) => insurance = v,
            ),
            Text(scope.text, style: Theme.of(context).textTheme.titleLarge),
            Text(
              NumberFormat.currency(
                locale: 'id_ID',
                symbol: 'Rp',
                decimalDigits: 0,
              ).format(int.tryParse(wage.text) ?? 0),
            ),
            Text(
              'Mulai ${dateText(start)} · $hours jam kerja, istirahat $pause menit, libur $rest hari per minggu.',
            ),
          ],
          if (step >= 2 && warnings.isNotEmpty)
            Card(
              color: yellowTint,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Semantics(
                  liveRegion: true,
                  child: Text(['Kartu Kuning', ...warnings].join('\n')),
                ),
              ),
            ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: next,
            child: Text(step == 3 ? 'Simpan draf' : 'Lanjut'),
          ),
          if (step > 0)
            TextButton(
              onPressed: () => setState(() {
                step--;
                error = null;
              }),
              child: const Text('Kembali'),
            ),
        ],
      ),
    ),
  );
}
