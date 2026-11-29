import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/design.dart';
import '../core/workspace.dart';
import 'documents.dart';
import 'forms.dart';
import 'rights.dart';
import 'proofs.dart';
import 'agreement_wizard.dart';
import 'notes.dart';

const when = EntryField('date', 'Tanggal', date: true);
const note = EntryField('note', 'Keterangan');
const amount = EntryField('amount', 'Nominal rupiah', money: true);
final rupiah = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp',
  decimalDigits: 0,
);

class Home extends StatefulWidget {
  const Home({super.key, required this.workspace});
  final Workspace workspace;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  Workspace get w => widget.workspace;
  final tts = FlutterTts();
  Timer? timer;
  int tab = 0;
  bool large = false;
  DateTime taskDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    unawaited(initializeDateFormatting('id_ID'));
    large = w.prefs.getBool("large-text") ?? false;
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          (w.family || tab != 2)) {
        unawaited(w.refresh());
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(tts.stop());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(w.refresh());
    if (state != AppLifecycleState.resumed) unawaited(tts.stop());
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> speak(String text) async {
    try {
      if (await tts.isLanguageAvailable('id-ID') != true) {
        message(
          'Unduh suara Bahasa Indonesia di pengaturan Text-to-Speech Android.',
        );
        return;
      }
      await tts.setLanguage('id-ID');
      await tts.setSpeechRate(0.48);
      await tts.speak(text);
    } catch (_) {
      if (mounted) message('Audio belum bisa diputar.');
    }
  }

  Future<void> form(
    String title,
    String action,
    List<EntryField> fields, [
    Data extra = const {},
  ]) async {
    final values = await entryForm(context, title, fields);
    if (values != null && mounted) await w.act(action, {...values, ...extra});
  }

  Future<bool> confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lanjut'),
            ),
          ],
        ),
      ) ??
      false;

  Widget button(String label, VoidCallback action, {bool primary = false}) =>
      primary
      ? FilledButton(onPressed: w.busy ? null : action, child: Text(label))
      : OutlinedButton(onPressed: w.busy ? null : action, child: Text(label));

  Widget section(String title, [String? subtitle]) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: ink,
            fontWeight: FontWeight.w700,
            fontSize: 20,
            height: 1.15,
          ),
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              subtitle,
              style: const TextStyle(color: muted, height: 1.45),
            ),
          ),
      ],
    ),
  );

  Widget panel(List<Widget> children, {Color? color}) => Card(
    color: color,
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: children,
      ),
    ),
  );

  Widget taskSummary(
    DateTime date,
    List<Data> rows, {
    bool ring = false,
    VoidCallback? action,
    Widget? trailing,
  }) {
    final done = rows.where((row) => row['status'] == 'done').length;
    final progress = rows.isEmpty ? 0.0 : done / rows.length;
    final stats = Row(
      children: [
        for (final (slot, icon, color, fill) in [
          ('Pagi', Icons.wb_twilight_rounded, teal, mint),
          ('Siang', Icons.light_mode_outlined, brand, blueWash),
          ('Sore', Icons.wb_cloudy_outlined, muted, const Color(0xffeff3f8)),
        ])
          Expanded(
            child: Builder(
              builder: (_) {
                final items = rows.where((row) => row['data']['slot'] == slot);
                return Column(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: fill,
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(7),
                        child: Icon(icon, size: 17, color: color),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${items.where((row) => row['status'] == 'done').length}/${items.length}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    Text(
                      slot,
                      style: const TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (ring) ...[
                  SizedBox.square(
                    dimension: 62,
                    child: Stack(
                      alignment: Alignment.center,
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 6,
                          color: teal,
                          backgroundColor: line,
                          semanticsLabel: 'Progres tugas',
                        ),
                        Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$done/${rows.length}',
                              style: const TextStyle(
                                color: teal,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('EEEE, d MMM', 'id_ID').format(date),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (ring) const SizedBox(height: 3),
                      if (ring)
                        Text(
                          '$done dari ${rows.length} selesai',
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                    ],
                  ),
                ),
                if (action != null)
                  IconButton(
                    tooltip: 'Buka tugas',
                    onPressed: action,
                    icon: const Icon(Icons.chevron_right_rounded, color: brand),
                  ),
                ?trailing,
              ],
            ),
            if (!ring) ...[
              Row(
                children: [
                  Text(
                    '$done dari ${rows.length} selesai',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(8),
                      color: brand,
                      backgroundColor: blueWash,
                      semanticsLabel: 'Progres tugas',
                    ),
                  ),
                ],
              ),
              const Divider(height: 21),
              stats,
            ],
          ],
        ),
      ),
    );
  }

  Widget hero(List<Widget> children) => HandoffGradient(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: children,
      ),
    ),
  );

  Widget shortcut(IconData icon, String title, VoidCallback? action) =>
      Expanded(
        child: Column(
          children: [
            IconButton.filled(
              tooltip: title,
              onPressed: action,
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: brand,
                disabledBackgroundColor: const Color(0xffc5d9e6),
                disabledForegroundColor: const Color(0xff526e7e),
                minimumSize: const Size(52, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: Icon(icon),
            ),
            const SizedBox(height: 5),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );

  Widget statusTag(String text, {bool done = false}) => Align(
    alignment: Alignment.centerLeft,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: done ? mint : const Color(0xffffefda),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text(
          text,
          style: TextStyle(
            color: done ? const Color(0xff20543e) : const Color(0xff754418),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );

  Widget menu() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      section('Hubungkan akun', 'Pilih cara masuk ke hubungan kerja.'),
      button(
        'Buat rumah tangga',
        () => form('Buat rumah tangga', 'create', const [
          EntryField('title', 'Nama rumah tangga'),
        ]),
        primary: true,
      ),
      button(
        'Gabung dengan kode',
        () => form('Gabung sebagai pekerja', 'join', const [
          EntryField('title', 'Kode dari keluarga'),
        ]),
      ),
      button('Keluar', () => w.client!.auth.signOut()),
    ],
  );

  Widget dashboard() {
    final today = DateTime.now();
    final active = w
        .records('agreement')
        .where((row) => row['status'] == 'active')
        .firstOrNull;
    final payments = w.records('payment');
    bool recorded(String type, String prefix) => payments.any(
      (row) =>
          row['data']['title'] == type &&
          (row['data']['date'] as String? ?? '').startsWith(prefix),
    );
    final pending = w
        .records('leave')
        .where((r) => r['status'] == 'pending')
        .length;
    final tasks = w
        .records('task')
        .where((r) => r['data']['date'] == dateText(today));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        hero([
          taskSummary(
            today,
            tasks.toList(),
            action: () => setState(() {
              taskDate = today;
              tab = 1;
            }),
          ),
          const Text(
            'Layanan',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              shortcut(
                Icons.playlist_add_rounded,
                'Tambah tugas',
                w.ended || w.busy ? null : () => addTask(dateText(today)),
              ),
              shortcut(
                Icons.payments_outlined,
                'Catat kasbon',
                w.ended || w.busy || w.data['paired'] != true
                    ? null
                    : addAdvance,
              ),
              shortcut(
                Icons.calculate_outlined,
                'Hitung THR',
                active == null ? null : () => openRights(active),
              ),
              shortcut(
                Icons.campaign_outlined,
                'Lapor RT/RW',
                active == null
                    ? null
                    : () => exportDocument(context, w, active),
              ),
            ],
          ),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              section('Perlu tindakan'),
              if (pending > 0) ...leaveCards(),
              if (active != null && !w.ended)
                panel([
                  const Row(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        color: brand,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Pengingat upah',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    recorded('Gaji', dateText(today).substring(0, 7))
                        ? 'Gaji bulan ini sudah dicatat.'
                        : 'Belum ada catatan gaji bulan ini.',
                  ),
                  Text(
                    recorded('THR', today.year.toString())
                        ? 'THR tahun ini sudah dicatat.'
                        : 'Periksa rencana pembayaran THR tahun ini.',
                  ),
                  button('Lihat upah', () => setState(() => tab = 3)),
                ], color: const Color(0xffebf5ef)),
              if (w.data['paired'] != true && !w.ended)
                panel([
                  const Text(
                    'Undang pekerja',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  const Text(
                    'Bagikan kode ke orang yang akan bergabung. Kode berlaku 24 jam dan hanya bisa dipakai sekali.',
                  ),
                  if (w.data['invite'] case final String code) ...[
                    SelectableText(
                      code,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 3,
                      ),
                    ),
                    button('Salin kode', () async {
                      await Clipboard.setData(ClipboardData(text: code));
                      if (mounted) message('Kode disalin.');
                    }),
                  ],
                  button(
                    'Buat kode undangan',
                    () => w.act('invite'),
                    primary: true,
                  ),
                ]),
              if (pending == 0 && w.records('leave').isEmpty)
                panel([
                  const Text(
                    'Belum ada pengajuan izin.',
                    style: TextStyle(color: muted),
                  ),
                ])
              else if (pending == 0)
                ...leaveCards(),
              section('Hubungan kerja sehat'),
              for (final (icon, title, ready) in [
                (
                  Icons.event_available_outlined,
                  'Jadwal tugas dibuat',
                  w.records('task').isNotEmpty,
                ),
                (
                  Icons.group_add_outlined,
                  'Pekerja bergabung',
                  w.data['paired'] == true,
                ),
                (
                  Icons.description_outlined,
                  'Kesepakatan aktif',
                  active != null,
                ),
              ])
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(icon, color: muted),
                    title: Text(title),
                    trailing: Icon(
                      ready
                          ? Icons.check_circle_outline_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: ready ? teal : muted,
                      semanticLabel: ready ? 'Sudah' : 'Belum',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> leaveCards() => [
    for (final row in w.records('leave'))
      panel([
        Text(
          '${row['data']['date']} · ${label(row['status'])}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        Text(row['data']['note'] as String),
        if (row['status'] == 'offered')
          Text("Usulan tanggal: ${row['data']['offer_date']}"),
        if (!w.family && !w.ended && row['status'] == 'offered')
          Wrap(
            spacing: 8,
            children: [
              button(
                'Terima tanggal',
                () => w.act('accept_date', {'id': row['id']}),
              ),
              button(
                'Pertahankan pengajuan',
                () => w.act('decline_date', {'id': row['id']}),
              ),
            ],
          ),
        if (w.family && row['status'] == 'pending' && !w.ended)
          Wrap(
            spacing: 8,
            children: [
              button(
                'Setujui izin',
                () => w.act('approve_leave', {'id': row['id']}),
              ),
              button(
                'Tawarkan tanggal lain',
                () => form(
                  'Tanggal pengganti',
                  'offer_date',
                  const [when],
                  {'id': row['id']},
                ),
              ),
              button(
                'Tolak izin',
                () => w.act('decline_leave', {'id': row['id']}),
              ),
            ],
          ),
      ]),
    if (w.records('leave').isEmpty) const Text('Belum ada pengajuan izin.'),
  ];

  Widget proof(Data row, bool upload) => button(
    'Foto bukti',
    () => Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ProofScreen(
          workspace: w,
          entry: row,
          canUpload: upload && !w.ended,
        ),
      ),
    ),
  );

  Future<void> addTask(String date) => form(
    'Tugas baru',
    'task',
    const [
      EntryField(
        'repeat',
        'Pengulangan',
        options: ['Sekali', 'Harian selama 7 hari', 'Mingguan selama 4 minggu'],
      ),
      EntryField('title', 'Nama tugas'),
      EntryField('slot', 'Waktu', options: ['Pagi', 'Siang', 'Sore']),
    ],
    {'date': date},
  );

  Future<void> addAdvance() => form(
    'Kasbon untuk dikonfirmasi',
    'advance',
    const [amount, EntryField('date', 'Tanggal potong gaji', date: true), note],
  );

  Future<void> openRights(Data agreement) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => RightsEstimate(
        wage: agreement['data']['amount'] as int,
        start: DateTime.parse(agreement['data']['date'] as String),
      ),
    ),
  );

  Future<void> pickTaskDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: taskDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 3),
    );
    if (selected != null && mounted) setState(() => taskDate = selected);
  }

  Widget workerToday() {
    final rows = w
        .records('task')
        .where((row) => row['data']['date'] == dateText(taskDate))
        .toList();
    final done = rows.where((row) => row['status'] == 'done').toList();
    final open = rows.where((row) => row['status'] != 'done');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        hero([
          taskSummary(
            taskDate,
            rows,
            ring: true,
            trailing: IconButton(
              tooltip: 'Dengarkan tugas',
              onPressed: rows.isEmpty
                  ? null
                  : () => speak(
                      rows
                          .map(
                            (row) =>
                                "${row['data']['slot']}, ${row['data']['title']}",
                          )
                          .join('. '),
                    ),
              style: IconButton.styleFrom(
                backgroundColor: blueWash,
                foregroundColor: brand,
              ),
              icon: const Icon(Icons.volume_up_outlined),
            ),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: pickTaskDate,
                  icon: const Icon(Icons.calendar_today_outlined, size: 17),
                  label: const Text('Pilih tanggal'),
                ),
              ),
              if (rows.isEmpty) ...[
                const UmaMascot(size: 86),
                const Text(
                  'Belum ada tugas untuk tanggal ini.',
                  textAlign: TextAlign.center,
                ),
              ],
              for (final row in open)
                Card(
                  margin: const EdgeInsets.only(bottom: 9),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    leading: const CircleAvatar(
                      backgroundColor: blueWash,
                      foregroundColor: brand,
                      child: Icon(Icons.checklist_rounded),
                    ),
                    title: Text(
                      row['data']['title'] as String,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      w.queued(row['id'] as String)
                          ? 'Menunggu dikirim'
                          : row['data']['slot'] as String,
                    ),
                    trailing: IconButton.outlined(
                      tooltip: 'Tandai selesai',
                      onPressed:
                          w.busy || w.ended || w.queued(row['id'] as String)
                          ? null
                          : () => w.act('done', {'id': row['id']}),
                      style: IconButton.styleFrom(
                        foregroundColor: teal,
                        side: const BorderSide(color: Color(0xffb5d4f4)),
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.check_rounded),
                    ),
                  ),
                ),
              if (done.isNotEmpty)
                Card(
                  color: const Color(0xfff4f7fa),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ExpansionTile(
                    leading: const Icon(
                      Icons.check_circle_outline,
                      color: teal,
                    ),
                    title: Text(
                      '${done.length} sudah selesai',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    children: [
                      for (final row in done)
                        ListTile(
                          title: Text(row['data']['title'] as String),
                          subtitle: Text(row['data']['slot'] as String),
                          trailing: proof(row, true),
                        ),
                    ],
                  ),
                ),
              if (!w.ended)
                OutlinedButton.icon(
                  onPressed: w.busy
                      ? null
                      : () => form('Ajukan izin', 'leave', const [
                          when,
                          EntryField('note', 'Alasan izin'),
                        ]),
                  icon: const Icon(Icons.event_outlined),
                  label: const Text('Ajukan izin'),
                ),
              if (w.records('leave').isNotEmpty) ...[
                section('Izin saya'),
                ...leaveCards(),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget tasks() {
    final date = dateText(taskDate);
    final rows = w
        .records('task')
        .where((r) => r['data']['date'] == date)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section(w.family ? 'Tugas' : 'Hari Ini', w.data['name'] as String?),
        taskSummary(taskDate, rows),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            button('Pilih tanggal', pickTaskDate),
            if (!w.ended && w.family)
              button(
                'Pakai paket tugas',
                () => form(
                  'Paket tugas untuk $date',
                  'preset',
                  [
                    EntryField(
                      'preset',
                      'Jenis rumah tangga',
                      options: presets.keys.toList(),
                    ),
                  ],
                  {'date': date},
                ),
              ),
            if (!w.ended)
              button('Tambah tugas', () => addTask(date), primary: true),
          ],
        ),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                const UmaMascot(size: 86),
                const SizedBox(height: 8),
                Text(
                  w.family
                      ? 'Buat satu tugas atau mulai dari paket.'
                      : 'Kamu belum punya tugas untuk tanggal ini.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        for (final slot in ['Pagi', 'Siang', 'Sore'])
          if (rows.any((row) => row['data']['slot'] == slot)) ...[
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 10),
              child: Row(
                children: [
                  Icon(
                    switch (slot) {
                      'Pagi' => Icons.wb_twilight_rounded,
                      'Siang' => Icons.light_mode_outlined,
                      _ => Icons.wb_cloudy_outlined,
                    },
                    color: brand,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    slot,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            for (final row in rows.where((row) => row['data']['slot'] == slot))
              panel([
                Text(
                  row['data']['title'] as String,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (w.queued(row['id'] as String))
                  statusTag('Menunggu dikirim')
                else if (row['status'] == 'done')
                  statusTag('Selesai', done: true)
                else
                  statusTag('Belum selesai'),
                if (row['status'] == 'done') proof(row, !w.family),
              ]),
          ],
      ],
    );
  }

  Widget agreements() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      section(
        'Perjanjian kerja',
        'Lingkup dan aturan kerja yang disetujui bersama.',
      ),
      if (w.family && !w.ended)
        button('Buat versi baru', () async {
          final titles = w
              .records('task')
              .map((row) => row['data']['title'] as String)
              .toSet();
          final scope = titles.take(3).join(', ');
          final values = await Navigator.push<Data>(
            context,
            MaterialPageRoute(
              builder: (_) => AgreementWizard(
                initialScope: scope.length > 100 ? '' : scope,
              ),
            ),
          );
          if (values != null && mounted) await w.act('agreement', values);
        }, primary: true),
      for (final row
          in w
              .records('agreement')
              .where((r) => w.family || r['status'] != 'draft'))
        panel([
          Text(
            label(row['status']),
            style: const TextStyle(color: coral, fontWeight: FontWeight.bold),
          ),
          Text(
            row['data']['title'] as String,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          Text(
            '${rupiah.format(row['data']['amount'])} · mulai ${row['data']['date']}',
          ),
          Text(row['data']['note'] as String),
          Wrap(
            spacing: 8,
            children: [
              button(
                'Dengarkan',
                () => speak(
                  '${row['data']['title']}. Upah ${row['data']['amount']} rupiah. ${row['data']['note']}',
                ),
              ),
              if (['active', 'superseded'].contains(row['status']))
                button('Bagikan PDF', () => exportDocument(context, w, row)),
              if (w.family &&
                  row['status'] == 'draft' &&
                  w.data['paired'] == true &&
                  !w.ended)
                button(
                  'Kirim untuk ditinjau',
                  () => w.act('submit_agreement', {'id': row['id']}),
                  primary: true,
                ),
              if (!w.family && row['status'] == 'pending' && !w.ended) ...[
                button(
                  'Minta revisi',
                  () => w.act('revise_agreement', {'id': row['id']}),
                ),
                button('Setujui isi', () async {
                  if (await confirm(
                    'Setujui kesepakatan?',
                    'Versi ini menjadi kesepakatan aktif bagi kedua pihak.',
                  )) {
                    await w.act('accept_agreement', {'id': row['id']});
                  }
                }),
              ],
            ],
          ),
        ]),
      if (w
          .records('agreement')
          .where((r) => w.family || r['status'] != 'draft')
          .isEmpty)
        const Text('Belum ada kesepakatan untuk ditinjau.'),
    ],
  );

  Widget workerPay() {
    final records = w.records('payment').toList();
    final active = w
        .records('agreement')
        .where((row) => row['status'] == 'active')
        .firstOrNull;
    final terms = active?['data']['terms'] as Data?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        hero([
          if (records.isEmpty)
            panel([const Text('Belum ada pembayaran tercatat.')])
          else
            paymentCard(records.first),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              section('Hak saya'),
              if (terms != null)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: panel([
                        const Icon(Icons.schedule, color: brand, size: 20),
                        Text(
                          "${terms['hours']} jam per hari",
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Text(
                          'Waktu kerja',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted),
                        ),
                      ], color: blueWash),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: panel([
                        const Icon(Icons.event_outlined, color: teal, size: 20),
                        Text(
                          "${terms['rest_days']} hari per minggu",
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Text(
                          'Hari libur',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted),
                        ),
                      ], color: mint),
                    ),
                  ],
                ),
              if (active != null)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.calculate_outlined, color: brand),
                    title: const Text('Estimasi THR dan BPJS'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => openRights(active),
                  ),
                ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.description_outlined, color: brand),
                  title: const Text('Perjanjian kerja'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: openWorkerAgreement,
                ),
              ),
              ...advanceCards(),
              if (records.length > 1) section('Riwayat pembayaran'),
              for (final row in records.skip(1)) paymentCard(row),
            ],
          ),
        ),
      ],
    );
  }

  void openWorkerAgreement() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AnimatedBuilder(
        animation: w,
        builder: (_, _) => Scaffold(
          appBar: AppBar(title: const Text('Perjanjian kerja')),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [agreements()],
          ),
        ),
      ),
    ),
  );

  Widget payments() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      section(
        w.family ? 'Upah' : 'Upah & Hak',
        'Lihat rincian pembayaran dan jawaban kedua pihak.',
      ),
      for (final active
          in w
              .records('agreement')
              .where((r) => r['status'] == 'active')
              .take(1))
        button('Hitung estimasi THR dan BPJS', () => openRights(active)),
      if (w.family && w.data['paired'] == true && !w.ended)
        button(
          'Catat pembayaran',
          () => form('Catat pembayaran', 'payment', const [
            EntryField(
              'title',
              'Jenis pembayaran',
              options: ['Gaji', 'THR', 'Penyesuaian'],
            ),
            when,
            amount,
            EntryField('note', 'Metode dan rincian'),
          ]),
          primary: true,
        ),
      if (w.family && w.data['paired'] == true && !w.ended)
        button('Catat kasbon', addAdvance),
      ...advanceCards(),
      if (w.records('payment').isEmpty)
        const Text('Belum ada pembayaran tercatat.'),
      for (final row in w.records('payment')) paymentCard(row),
    ],
  );

  List<Widget> advanceCards() => [
    if (w.records('advance').isNotEmpty) section('Kasbon'),
    for (final item in w.records('advance'))
      panel([
        Text(
          rupiah.format(item['data']['amount']),
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),
        Text(item['data']['note'] as String),
        Text(
          "Tanggal potong ${item['data']['date']} \u00b7 ${label(item['status'])}",
        ),
        if (!w.family && !w.ended && item['status'] == 'pending')
          Wrap(
            spacing: 8,
            children: [
              button(
                'Setujui potongan',
                () => w.act('accept_advance', {'id': item['id']}),
              ),
              button(
                'Tolak potongan',
                () => w.act('decline_advance', {'id': item['id']}),
              ),
            ],
          ),
        if (w.family && !w.ended && item['status'] == 'approved')
          button('Catat gaji dengan potongan', () async {
            final input = await entryForm(
              context,
              'Gaji sebelum potongan',
              const [amount, when, note],
            );
            if (input == null || !mounted) return;
            final net =
                (input['amount'] as int) - (item['data']['amount'] as int);
            if (net <= 0 ||
                (input['date'] as String).substring(0, 7) !=
                    (item['data']['date'] as String).substring(0, 7)) {
              message(
                'Periksa bulan gaji dan pastikan gaji bersih lebih dari nol.',
              );
              return;
            }
            if (await confirm('Catat gaji bersih?', rupiah.format(net))) {
              await w.act('payment', {
                ...input,
                'title': 'Gaji',
                'advance_id': item['id'],
              });
            }
          }),
      ]),
  ];

  Widget paymentCard(Data row) {
    final details = row['data'] as Data;
    final messages = w
        .records('message')
        .where((r) => r['data']['payment'] == row['id'])
        .toList()
        .reversed;
    final origin = DateTime.tryParse(details['discussion_at'] as String? ?? '');
    final days = origin == null
        ? null
        : DateTime.now().difference(origin).inDays.clamp(0, 36500);
    final agreed =
        details[w.family ? 'family_agreed' : 'worker_agreed'] == true;
    return panel([
      Row(
        children: [
          const Icon(Icons.receipt_long_outlined, color: brand, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              "${details['title']} \u00b7 ${details['date']}",
              style: const TextStyle(color: muted, fontWeight: FontWeight.w700),
            ),
          ),
          if (!w.family)
            IconButton(
              tooltip: 'Dengarkan rincian',
              style: IconButton.styleFrom(
                backgroundColor: blueWash,
                foregroundColor: brand,
              ),
              onPressed: () => speak(
                "${details['title']}, ${details['amount']} rupiah. ${details['note']}. ${label(row['status'])}",
              ),
              icon: const Icon(Icons.volume_up_outlined),
            ),
        ],
      ),
      Text(
        rupiah.format(details['amount']),
        style: const TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          color: brand,
        ),
      ),
      if (details['deduction'] != null)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(
              backgroundColor: blueWash,
              label: Text("Gaji ${rupiah.format(details['gross'])}"),
            ),
            Chip(
              backgroundColor: const Color(0xfffcebeb),
              label: Text(
                "Kasbon -${rupiah.format(details['deduction'])}",
                style: const TextStyle(color: coral),
              ),
            ),
          ],
        ),
      Text(details['note'] as String),
      statusTag(
        label(row['status']),
        done: ['confirmed', 'resolved'].contains(row['status']),
      ),
      proof(row, w.family && row['status'] == 'recorded'),
      if (!w.family && row['status'] == 'recorded' && !w.ended)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xff0b7165),
              ),
              onPressed: w.busy
                  ? null
                  : () async {
                      if (await confirm(
                        'Konfirmasi penerimaan?',
                        'Pastikan uang sudah diterima dan nominalnya sesuai.',
                      )) {
                        await w.act('confirm_payment', {'id': row['id']});
                      }
                    },
              icon: const Icon(Icons.check_rounded),
              label: const Text('Sudah terima'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xff8a4b08),
                side: const BorderSide(color: Color(0xffba7517)),
              ),
              onPressed: w.busy
                  ? null
                  : () => form(
                      'Apa yang belum sesuai?',
                      'dispute_payment',
                      const [
                        EntryField(
                          'note',
                          'Alasan',
                          options: [
                            'Uang belum diterima',
                            'Nominal belum sesuai',
                            'Perhitungan belum sesuai',
                            'Lainnya',
                          ],
                        ),
                      ],
                      {'id': row['id']},
                    ),
              icon: const Icon(Icons.info_outline),
              label: const Text('Belum sesuai'),
            ),
          ],
        ),
      if (['discussion', 'resolved'].contains(row['status'])) ...[
        const Divider(),
        Text(details['reason'] as String? ?? ''),
        if (days != null && row['status'] == 'discussion')
          Text(
            days >= 7
                ? 'Sudah lewat 7 hari sejak permintaan pembahasan.'
                : 'Hari ke-${days + 1} sejak permintaan pembahasan.',
          ),
        for (final item in messages)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              '${item['data']['family'] == true ? 'Keluarga' : 'Pekerja'} · ${item['data']['note']}',
            ),
          ),
        Wrap(
          spacing: 8,
          children: [
            if (!w.ended && row['status'] == 'discussion') ...[
              button(
                'Tulis pesan',
                () => form(
                  'Tulis pesan',
                  'message',
                  const [EntryField('note', 'Isi pesan')],
                  {'id': row['id']},
                ),
              ),
              if (!agreed && messages.isNotEmpty)
                button(
                  'Setuju dengan hasil',
                  () => w.act('resolve', {'id': row['id']}),
                ),
              if (agreed)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Text('Menunggu persetujuan pihak lain'),
                ),
            ],
            button(
              'Bagikan kronologi',
              () => exportDocument(context, w, row, messages.toList()),
            ),
          ],
        ),
      ],
    ]);
  }

  Future<void> archives() async {
    try {
      final list = (await w.client!.rpc('seruma_archives') as List)
          .cast<Data>();
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (ctx) => Scaffold(
            appBar: AppBar(title: const Text('Arsip hubungan kerja')),
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (list.isEmpty)
                  const Text('Belum ada hubungan kerja yang berakhir.'),
                for (final archive in list)
                  ExpansionTile(
                    title: Text(archive['name'] as String),
                    subtitle: Text(
                      'Berakhir ${(archive['ended_at'] as String).substring(0, 10)}',
                    ),
                    children: [
                      for (final entry
                          in (archive['entries'] as List).cast<Data>())
                        ListTile(
                          title: Text(
                            (entry['data']['title'] ??
                                    entry['data']['note'] ??
                                    'Catatan kerja')
                                as String,
                          ),
                          subtitle: Text(
                            [
                              if (entry['data']['date'] != null)
                                entry['data']['date'],
                              if (entry['data']['amount'] != null)
                                rupiah.format(entry['data']['amount']),
                              if (entry['data']['title'] != null &&
                                  entry['data']['note'] != null)
                                entry['data']['note'],
                              label(entry['status']),
                            ].join(' / '),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) message('Arsip belum bisa dimuat. Coba lagi.');
    }
  }

  Future<void> verifyDocument() async {
    final form = await entryForm(context, 'Cocokkan dokumen', const [
      EntryField('code', 'Kode SHA-256 dari PDF atau QR'),
    ]);
    if (form == null || !mounted) return;
    try {
      final result = await w.client!.rpc(
        'seruma_verify',
        params: {'code': form['code']},
      );
      if (!mounted) return;
      if (result == null) {
        message('Kode tidak ditemukan pada hubungan kerja kamu.');
        return;
      }
      final entry = result['entry'] as Data;
      final d = entry['data'] as Data;
      final lines = [
        result['name'],
        d['title'],
        d['date'],
        rupiah.format(d['amount']),
        d['note'],
        label(entry['status']),
        'Terbit (UTC): ${result['generated_at']}',
        for (final m in result['messages'])
          '${m['created_at']} | ${m['data']['note']}',
      ];
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Rekaman asli'),
          scrollable: true,
          content: SelectableText(lines.whereType<String>().join('\n')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) message('Kode belum bisa diperiksa. Coba lagi.');
    }
  }

  List<Widget> relationshipActions() => [
    if (!w.demo) button('Cocokkan dokumen', verifyDocument),
    if (!w.demo) button('Arsip hubungan kerja', archives),
    if (!w.demo && w.ended) ...[
      button(
        'Buat rumah tangga baru',
        () => form('Rumah tangga baru', 'create', const [
          EntryField('title', 'Nama rumah tangga'),
        ]),
      ),
      button(
        'Gabung dengan undangan baru',
        () => form('Gabung sebagai pekerja', 'join', const [
          EntryField('title', 'Kode undangan'),
        ]),
      ),
    ],
  ];

  Widget settings() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      section('Profil', w.data['name'] as String?),
      ...relationshipActions(),
      if (!w.demo && w.data['paired'] == true && !w.ended)
        button('Akhiri hubungan kerja', () async {
          if (await confirm(
            'Akhiri hubungan kerja?',
            'Kedua akun tetap bisa melihat riwayat. Tugas dan pembayaran baru ditutup.',
          )) {
            await w.act('end');
          }
        }),
      if (!w.demo) button('Keluar', () => w.client!.auth.signOut()),
    ],
  );

  Future<void> openHelp(Uri uri) async {
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
          mounted) {
        message('Tautan bantuan belum bisa dibuka.');
      }
    } catch (_) {
      if (mounted) message('Tautan bantuan belum bisa dibuka.');
    }
  }

  String? demoContact;
  String get contactKey => 'trusted-contact:${w.owner}';
  String? get trustedContact =>
      w.demo ? demoContact : w.prefs.getString(contactKey);

  Future<void> editContact() async {
    final result = await entryForm(context, 'Kontak tepercaya', const [
      EntryField('phone', 'Nomor telepon'),
    ]);
    if (result == null || !mounted) return;
    final phone = (result['phone'] as String).replaceAll(RegExp(r'[ ()-]'), '');
    if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(phone)) {
      message('Masukkan nomor telepon 7 sampai 15 angka.');
      return;
    }
    if (w.demo) {
      demoContact = phone;
    } else {
      await w.prefs.setString(contactKey, phone);
    }
    if (mounted) setState(() {});
  }

  Widget help() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      section('Bantuan'),
      panel([
        const Text(
          'Kontak tepercaya',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        if (trustedContact case final String phone) ...[
          button(
            'Telepon $phone',
            () => openHelp(Uri(scheme: 'tel', path: phone)),
          ),
          button('Hapus nomor', () async {
            if (w.demo) {
              demoContact = null;
            } else {
              await w.prefs.remove(contactKey);
            }
            if (mounted) setState(() {});
          }),
        ],
        button(
          trustedContact == null ? 'Tambahkan nomor' : 'Ubah nomor',
          editContact,
        ),
        const Text(
          'Nomor disimpan di HP ini dan hanya muncul di tab Bantuan pekerja.',
        ),
      ]),
      ...relationshipActions(),
      panel([
        const Text(
          'Perlu dukungan?',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const Text(
          'Seruma tidak mengirim pemberitahuan ke keluarga saat kamu membuka bantuan. Panggilan atau pesan mengikuti pengaturan HP dan aplikasi yang kamu pakai.',
        ),
        const Text(
          'SAPA 129 mendampingi perempuan dan anak yang mengalami kekerasan.',
        ),
        button(
          'Telepon YLBHI',
          () => openHelp(Uri(scheme: 'tel', path: '0213929840')),
        ),
        button(
          'Cari kantor LBH',
          () => openHelp(Uri.https('ylbhi.or.id', '/kontak/')),
        ),
        button(
          'Hubungi JALA PRT',
          () => openHelp(Uri.https('www.instagram.com', '/jalaprt/')),
        ),
        button('Telepon 129', () => openHelp(Uri(scheme: 'tel', path: '129'))),
        button(
          'WhatsApp SAPA',
          () => openHelp(Uri.https('wa.me', '/628111129129')),
        ),
        button(
          'Situs resmi SAPA',
          () => openHelp(Uri.https('laporsapa129.kemenpppa.go.id')),
        ),
      ]),
      panel([
        const Text(
          'Jam kerja dan istirahat',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const Text(
          'Periksa jadwal dan waktu istirahat di kesepakatan kerja. Ajukan perubahan bila jadwal perlu dibahas bersama.',
        ),
        button(
          'Dengarkan',
          () => speak(
            'Periksa jadwal dan waktu istirahat di kesepakatan kerja. Ajukan perubahan bila perlu dibahas bersama.',
          ),
        ),
      ]),
      if (!w.demo && !w.ended)
        button('Akhiri hubungan kerja', () async {
          if (await confirm(
            'Akhiri hubungan kerja?',
            'Kedua akun tetap bisa melihat riwayat. Tugas dan pembayaran baru ditutup.',
          )) {
            await w.act('end');
          }
        }),
      if (!w.demo) button('Keluar', () => w.client!.auth.signOut()),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final linked = w.data['id'] != null;
    final isFamily = w.family;
    final titles = isFamily
        ? ['Beranda', 'Tugas', 'Perjanjian', 'Upah', 'Profil']
        : ['Hari Ini', 'Upah & Hak', 'Catatanku', 'Bantuan'];
    final icons = isFamily
        ? [
            Icons.home_outlined,
            Icons.checklist,
            Icons.fact_check_outlined,
            Icons.payments_outlined,
            Icons.person_outline,
          ]
        : [
            Icons.wb_sunny_outlined,
            Icons.payments_outlined,
            Icons.lock_outline,
            Icons.support_outlined,
          ];
    final content = !linked
        ? (w.busy ? const SizedBox.shrink() : menu())
        : isFamily
        ? switch (tab) {
            1 => tasks(),
            2 => agreements(),
            3 => payments(),
            4 => settings(),
            _ => dashboard(),
          }
        : switch (tab) {
            1 => workerPay(),
            2 => Notes(
              key: ValueKey(w.demo ? 'demo' : w.owner),
              owner: w.demo ? null : w.owner,
            ),
            3 => help(),
            _ => workerToday(),
          };
    final hasHero = linked && (tab == 0 || !isFamily && tab == 1);
    final screen = Scaffold(
      appBar: AppBar(
        foregroundColor: hasHero ? Colors.white : ink,
        flexibleSpace: hasHero
            ? const HandoffGradient(
                radius: 0,
                toolbar: true,
                child: SizedBox.expand(),
              )
            : null,
        title: Row(
          children: [
            if (hasHero) ...[
              Icon(
                isFamily ? Icons.home_outlined : Icons.person_outline_rounded,
                size: 24,
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                hasHero
                    ? w.data['name'] as String? ?? 'Seruma'
                    : titles[tab.clamp(0, titles.length - 1)],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (w.demo)
            PopupMenuButton<String>(
              tooltip: 'Menu demo',
              onSelected: (value) {
                if (value == 'exit') {
                  w.stopDemo();
                } else {
                  setState(() => tab = 0);
                  w.startDemo(!w.family);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'switch',
                  child: Text(
                    w.family
                        ? 'Lihat sebagai pekerja'
                        : 'Lihat sebagai keluarga',
                  ),
                ),
                const PopupMenuItem(
                  value: 'exit',
                  child: Text('Keluar dari demo'),
                ),
              ],
            )
          else
            IconButton(
              onPressed: w.busy ? null : w.refresh,
              tooltip: 'Muat ulang',
              icon: const Icon(Icons.refresh),
            ),
          IconButton(
            onPressed: () async {
              setState(() => large = !large);
              await w.prefs.setBool("large-text", large);
            },
            tooltip: 'Ubah ukuran teks',
            icon: const Icon(Icons.text_fields),
          ),
        ],
      ),
      bottomNavigationBar: linked
          ? DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: line)),
              ),
              child: NavigationBar(
                selectedIndex: tab.clamp(0, titles.length - 1),
                onDestinationSelected: (index) {
                  unawaited(tts.stop());
                  setState(() => tab = index);
                },
                destinations: [
                  for (var i = 0; i < titles.length; i++)
                    NavigationDestination(
                      icon: isFamily && i == 2
                          ? const CircleAvatar(
                              backgroundColor: teal,
                              foregroundColor: Colors.white,
                              child: Icon(Icons.fact_check_outlined, size: 20),
                            )
                          : Icon(icons[i]),
                      label: titles[i],
                    ),
                ],
              ),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: RefreshIndicator(
              onRefresh: w.refresh,
              child: ListView(
                key: ValueKey('$isFamily:$tab'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  hasHero ? 0 : 20,
                  hasHero ? 0 : 8,
                  hasHero ? 0 : 20,
                  32,
                ),
                children: [
                  if (w.busy) const LinearProgressIndicator(),
                  if (w.cached)
                    const Text(
                      'Menampilkan data terakhir. Sambungkan internet untuk memperbarui.',
                    ),
                  if (w.error != null)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          w.error!,
                          style: const TextStyle(color: coral),
                        ),
                      ),
                    ),
                  if (w.ended)
                    const Text(
                      'Hubungan kerja selesai. Riwayat tersedia untuk dibaca.',
                    ),
                  content,
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return large
        ? MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(
                (MediaQuery.textScalerOf(context).scale(1) * 1.25).clamp(
                  1.0,
                  4.0,
                ),
              ),
            ),
            child: screen,
          )
        : screen;
  }
}

String label(Object? status) =>
    const {
      'todo': 'Belum selesai',
      'done': 'Selesai',
      'sent': 'Terkirim',
      'draft': 'Draf',
      'pending': 'Menunggu jawaban',
      'active': 'Aktif',
      'revised': 'Perlu revisi',
      'superseded': 'Versi terdahulu',
      'recorded': 'Menunggu konfirmasi',
      'confirmed': 'Sudah diterima',
      'discussion': 'Perlu diskusi',
      'resolved': 'Hasil disepakati',
      'approved': 'Disetujui',
      'declined': 'Ditolak',
      'offered': 'Menunggu jawaban pekerja',
      'applied': 'Sudah dipotong',
    }[status] ??
    'Status belum tersedia';
