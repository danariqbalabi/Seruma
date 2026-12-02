import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/design.dart';
import '../core/uma.dart';
import '../core/workspace.dart';
import 'documents.dart';
import 'forms.dart';
import 'rights.dart';
import 'proofs.dart';
import 'agreement_wizard.dart';
import 'notes.dart';
import 'profile.dart';
import 'uma.dart';

const when = EntryField('date', 'Tanggal', date: true);
const note = EntryField('note', 'Keterangan');
const amount = EntryField('amount', 'Nominal rupiah', money: true);
const paymentProof = EntryField(
  'proof_base64',
  'Foto bukti pembayaran (opsional)',
  proof: true,
);
final rupiah = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp',
  decimalDigits: 0,
);

class Home extends StatefulWidget {
  const Home({
    super.key,
    required this.workspace,
    required this.onSwitchAccount,
    this.preferredFamily,
  });
  final bool? preferredFamily;
  final Workspace workspace;
  final VoidCallback onSwitchAccount;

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
  int? guideStep;
  final guideTarget = GlobalKey();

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

  void setGuide(int? step) {
    setState(() => guideStep = step);
    if (step == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = guideTarget.currentContext;
      if (mounted && guideStep == step && target != null) {
        unawaited(Scrollable.ensureVisible(target, alignment: .65));
      }
    });
  }

  Widget guideStart() => TextButton.icon(
    onPressed: () => setGuide(0),
    style: TextButton.styleFrom(foregroundColor: Colors.white),
    icon: const Icon(Icons.touch_app_outlined, size: 20),
    label: const Text('Ikuti panduan demo'),
  );

  Widget guideHighlight(bool selected, Widget child) => selected
      ? Container(
          key: guideTarget,
          decoration: BoxDecoration(
            color: cream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: sunshine, width: 2),
          ),
          padding: const EdgeInsets.all(5),
          child: child,
        )
      : child;

  Widget guideHint() {
    final steps = w.family
        ? [
            'Ketuk tab Tugas untuk melihat jadwal hari ini.',
            'Ketuk Tambah tugas untuk melihat tiga cara menyusun jadwal.',
            'Ketuk tab Upah untuk membuka catatan pembayaran.',
            'Ketuk Baca bukti transfer untuk mencoba draf pembayaran.',
          ]
        : [
            'Ketuk Bicara ke Uma untuk mencoba draf izin.',
            'Ketuk tab Upah & Hak untuk melihat pembayaran dari keluarga.',
          ];
    return Material(
      color: yellowTint,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
        child: Row(
          children: [
            const Icon(Icons.touch_app_outlined, color: ink, size: 19),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  steps[guideStep!],
                  style: const TextStyle(
                    color: ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: () => setGuide(null),
              child: const Text('Lewati'),
            ),
          ],
        ),
      ),
    );
  }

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
    if (values == null || !mounted) return;
    final saved = await w.act(action, {...values, ...extra});
    if (saved && mounted && action == 'join') {
      setState(() => tab = 0);
      openWorkerAgreement();
    }
  }

  Future<void> openUma(UmaKind kind, {Data? agreement}) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => UmaPage(
          workspace: w,
          kind: kind,
          speak: speak,
          agreement: agreement,
        ),
      ),
    );
    if (saved == true && mounted) {
      message(switch (kind) {
        UmaKind.leave => 'Pengajuan izin sudah dikirim.',
        UmaKind.receipt => 'Pembayaran menunggu konfirmasi pekerja.',
        UmaKind.tasks => 'Tugas sudah masuk ke jadwal.',
        UmaKind.agreement => 'Perjanjian siap ditinjau.',
      });
    }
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
    VoidCallback? onDate,
    String? summaryBadge,
  }) {
    final done = rows.where((row) => row['status'] == 'done').length;
    final progress = rows.isEmpty ? 0.0 : done / rows.length;
    final slots = [
      ('Pagi', 'sunrise', brand, seaMist),
      ('Siang', 'sun', brand, blueWash),
      ('Sore', 'sunset', muted, blueWash),
    ];
    String slotCount(String slot) {
      final items = rows.where((row) => row['data']['slot'] == slot);
      return '${items.where((row) => row['status'] == 'done').length}/${items.length}';
    }

    final stats = Row(
      children: [
        for (final (slot, icon, color, fill) in slots)
          Expanded(
            child: Builder(
              builder: (_) {
                return Column(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: fill,
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(7),
                        child: HandoffIcon(icon, size: 18, color: color),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      slotCount(slot),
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
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, blueWash, seaMist],
            stops: [0, .64, 1],
          ),
        ),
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
                            color: oceanTeal,
                            backgroundColor: line,
                            semanticsLabel: 'Progres tugas',
                          ),
                          Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '$done/${rows.length}',
                                style: const TextStyle(
                                  color: brand,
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
                        InkWell(
                          onTap: onDate,
                          child: Text(
                            DateFormat('EEEE, d MMM', 'id_ID').format(date),
                            style: TextStyle(
                              fontSize: ring ? 15 : 13,
                              fontWeight: FontWeight.w600,
                              color: ring ? ink : muted,
                            ),
                          ),
                        ),
                        if (ring) const SizedBox(height: 5),
                        if (ring)
                          Wrap(
                            spacing: 5,
                            runSpacing: 4,
                            children: [
                              for (final (slot, icon, color, fill) in slots)
                                Tooltip(
                                  message: slot,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: fill,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      spacing: 3,
                                      children: [
                                        HandoffIcon(
                                          icon,
                                          size: 12,
                                          color: color,
                                        ),
                                        Text(
                                          slotCount(slot),
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: color,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  if (summaryBadge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: seaMist,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        summaryBadge,
                        style: const TextStyle(
                          color: ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (action != null)
                    IconButton(
                      tooltip: 'Buka tugas',
                      onPressed: action,
                      icon: const HandoffIcon('chevr', color: muted, size: 18),
                    ),
                  ?trailing,
                ],
              ),
              if (!ring) ...[
                Row(
                  children: [
                    Flexible(
                      flex: 3,
                      child: Text(
                        '$done dari ${rows.length} selesai',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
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
      ),
    );
  }

  Widget hero(List<Widget> children) => HandoffGradient(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          heroHeader(),
          if (w.demo && tab == 0 && guideStep == null) guideStart(),
          ...children,
        ],
      ),
    ),
  );

  Widget shortcut(
    String icon,
    String title,
    VoidCallback? action, {
    Color color = brand,
  }) => Expanded(
    child: InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        spacing: 8,
        children: [
          Container(
            width: 60,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: action == null
                  ? seaMist
                  : (color == ink ? cream : blueWash),
              borderRadius: BorderRadius.circular(18),
            ),
            child: HandoffIcon(
              icon,
              size: 26,
              color: action == null ? muted : color,
            ),
          ),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );

  Widget statusTag(String text, {bool done = false}) => Align(
    alignment: Alignment.centerLeft,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: done ? seaMist : yellowTint,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text(
          text,
          style: TextStyle(
            color: done ? brand : ink,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );

  Widget menu() {
    final family = widget.preferredFamily != false;
    final create = button(
      'Buat rumah tangga',
      () => form('Buat rumah tangga', 'create', const [
        EntryField('title', 'Nama rumah tangga'),
      ]),
      primary: family,
    );
    final join = button(
      'Gabung dengan kode',
      () => form('Gabung sebagai pekerja', 'join', const [
        EntryField('title', 'Kode dari keluarga'),
      ]),
      primary: !family,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section('Hubungkan akun', 'Pilih cara masuk ke hubungan kerja.'),
        if (family) ...[create, join] else ...[join, create],
        button('Keluar', () => w.client!.auth.signOut()),
      ],
    );
  }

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
        .where(
          (r) =>
              r['status'] != 'cancelled' &&
              r['data']['date'] == dateText(today),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        hero([
          taskSummary(
            today,
            tasks.toList(),
            summaryBadge: w.data['paired'] == true && !w.ended
                ? 'Terhubung'
                : null,
            action: () => setState(() {
              taskDate = today;
              tab = 1;
            }),
          ),
          const Text(
            'Akses cepat',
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
                'list',
                'Tambah tugas',
                w.ended || w.busy ? null : () => addTask(dateText(today)),
              ),
              shortcut(
                'coins',
                'Catat kasbon',
                w.ended || w.busy || w.data['paired'] != true
                    ? null
                    : addAdvance,
                color: ink,
              ),
              shortcut(
                'calculator',
                'Hitung THR',
                active == null ? null : () => openRights(active),
              ),
              shortcut(
                'megaphone',
                'Lapor RT/RW',
                active == null ? null : () => openNeighborhoodReport(active),
                color: ink,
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
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: blueWash,
                      child: HandoffIcon('wallet', color: brand, size: 20),
                    ),
                    title: Text(
                      recorded('Gaji', dateText(today).substring(0, 7))
                          ? 'Gaji bulan ini tercatat'
                          : 'Gaji bulan ini belum dicatat',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    trailing: const HandoffIcon(
                      'chevr',
                      size: 18,
                      color: muted,
                    ),
                    onTap: () => setState(() => tab = 3),
                  ),
                ),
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
                      color: ready ? brand : muted,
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
        if (row['status'] == 'pending' && row['data']['proposed_date'] != null)
          Text("Usulan pekerja · ${row['data']['proposed_date']}"),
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
              if (row['data']['proposed_date'] case final String proposed)
                button(
                  'Tawarkan tanggal ini',
                  () =>
                      w.act('offer_date', {'id': row['id'], 'date': proposed}),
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

  Widget proof(Data row, bool upload, {bool transfer = false}) {
    void open() => Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ProofScreen(
          workspace: w,
          entry: row,
          canUpload: upload && !w.ended,
        ),
      ),
    );
    if (!transfer) return button('Foto bukti', open);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: line),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        leading: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: line,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const HandoffIcon('image', size: 20, color: muted),
        ),
        title: const Text(
          'Bukti pembayaran',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        trailing: const HandoffIcon('chevr', color: muted, size: 18),
        onTap: w.busy ? null : open,
      ),
    );
  }

  Future<void> addTask(String date) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ListTile(
              title: Text(
                'Tambah tugas',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Isi sendiri'),
              subtitle: const Text('Tentukan tugas, tanggal, dan waktu.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(sheet, 'manual'),
            ),
            ListTile(
              leading: const Icon(Icons.content_paste_outlined),
              title: const Text('Tempel chat jadi jadwal'),
              subtitle: const Text('Uma menyusun draf dari kutipan pesan.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(sheet, 'chat'),
            ),
            ListTile(
              leading: const Icon(Icons.checklist_rounded),
              title: const Text('Pilih contoh jadwal'),
              subtitle: const Text(
                'Tambahkan tiga tugas siap pakai sesuai kebutuhan rumah.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(sheet, 'preset'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'manual':
        await manualTask(date);
      case 'chat':
        await openUma(UmaKind.tasks);
      case 'preset':
        await form('Pilih contoh jadwal', 'preset', [
          EntryField(
            'preset',
            'Jenis rumah tangga',
            options: presets.keys.toList(),
          ),
          EntryField('date', 'Tanggal jadwal', date: true, initial: date),
        ]);
    }
    if (mounted && guideStep == 1 && w.family) setGuide(2);
  }

  Future<void> manualTask(String date) => form('Tugas baru', 'task', [
    const EntryField('title', 'Nama tugas'),
    EntryField('date', 'Tanggal tugas', date: true, initial: date),
    const EntryField(
      'repeat',
      'Pengulangan',
      options: ['Sekali', 'Harian selama 7 hari', 'Mingguan selama 4 minggu'],
    ),
    const EntryField('slot', 'Waktu', options: ['Pagi', 'Siang', 'Sore']),
  ]);

  Future<void> addAdvance() =>
      form('Kasbon untuk dikonfirmasi', 'advance', const [
        amount,
        EntryField('date', 'Tanggal potong gaji', date: true),
        EntryField('note', 'Keterangan (opsional)', optional: true),
      ]);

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

  String taskIcon(String title) {
    final text = title.toLowerCase();
    if (text.contains('tanaman')) return 'leaf';
    if (text.contains('baju') || text.contains('pakaian')) return 'shirt';
    if (text.contains('jemput') || text.contains('antar')) return 'car';
    if (text.contains('makan') || text.contains('masak')) return 'pot';
    return 'list';
  }

  Widget workerToday() {
    final rows = w
        .records('task')
        .where(
          (row) =>
              row['status'] != 'cancelled' &&
              row['data']['date'] == dateText(taskDate),
        )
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
            onDate: pickTaskDate,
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
              icon: const HandoffIcon('speaker', color: brand),
            ),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (rows.isEmpty) ...[
                const UmaMascot(size: 86, expression: UmaExpression.success),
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
                      vertical: 10,
                    ),
                    leading: Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: blueWash,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: HandoffIcon(
                        taskIcon(row['data']['title'] as String),
                        size: 26,
                        color: brand,
                      ),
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
                        foregroundColor: brand,
                        side: const BorderSide(color: outline),
                        minimumSize: const Size(56, 56),
                      ),
                      icon: const HandoffIcon('check', color: muted, size: 26),
                    ),
                  ),
                ),
              if (done.isNotEmpty)
                Card(
                  color: blueWash,
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ExpansionTile(
                    leading: const Icon(
                      Icons.check_circle_outline,
                      color: brand,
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
                  icon: const HandoffIcon('cal', color: brand),
                  style: OutlinedButton.styleFrom(
                    shape: const StadiumBorder(),
                    side: const BorderSide(color: brand),
                    minimumSize: const Size(0, 56),
                  ),
                  label: const Text('Ajukan izin'),
                ),
              if (!w.ended)
                guideHighlight(
                  w.demo && guideStep == 0,
                  UmaAction(
                    'Bicara ke Uma',
                    Icons.mic_none_rounded,
                    onPressed: w.busy
                        ? null
                        : () async {
                            await openUma(UmaKind.leave);
                            if (mounted && guideStep == 0) setGuide(1);
                          },
                  ),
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

  Future<void> editTask(Data row) => form(
    'Ubah tugas',
    'edit_task',
    [
      EntryField(
        'title',
        'Nama tugas',
        initial: row['data']['title'] as String,
      ),
      EntryField(
        'date',
        'Tanggal',
        date: true,
        initial: row['data']['date'] as String,
      ),
      EntryField(
        'slot',
        'Waktu',
        options: const ['Pagi', 'Siang', 'Sore'],
        initial: row['data']['slot'] as String,
      ),
    ],
    {'id': row['id']},
  );

  Future<void> cancelTask(Data row) async {
    if (await confirm(
      'Batalkan tugas?',
      'Tugas ini akan hilang dari jadwal dan tetap tercatat di riwayat.',
    )) {
      await w.act('cancel_task', {'id': row['id']});
    }
  }

  Widget tasks() {
    final date = dateText(taskDate);
    final rows = w
        .records('task')
        .where((r) => r['status'] != 'cancelled' && r['data']['date'] == date)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          date == dateText(DateTime.now())
              ? 'Jadwal hari ini'
              : 'Jadwal ${DateFormat('d MMMM', 'id_ID').format(taskDate)}',
          style: const TextStyle(color: muted, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        taskSummary(taskDate, rows),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                const UmaMascot(size: 86, expression: UmaExpression.schedule),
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
                  HandoffIcon(
                    switch (slot) {
                      'Pagi' => 'sunrise',
                      'Siang' => 'sun',
                      _ => 'sunset',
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
                if (!w.ended && row['status'] == 'todo')
                  Wrap(
                    spacing: 8,
                    children: [
                      button('Ubah tugas', () => editTask(row)),
                      button('Batalkan tugas', () => cancelTask(row)),
                    ],
                  ),
                if (row['status'] == 'done') proof(row, !w.family),
              ]),
          ],
        const SizedBox(height: 14),
        if (!w.ended && w.family)
          guideHighlight(
            w.demo && guideStep == 1,
            button('Tambah tugas', () => addTask(date), primary: true),
          ),
        const SizedBox(height: 6),
        TextButton.icon(
          onPressed: pickTaskDate,
          icon: const Icon(Icons.calendar_today_outlined, size: 17),
          label: const Text('Lihat jadwal hari lain'),
        ),
        if (date != dateText(DateTime.now()))
          TextButton(
            onPressed: () => setState(() => taskDate = DateTime.now()),
            child: const Text('Kembali ke hari ini'),
          ),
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
          final presetTitles = presets[w.data['task_preset']];
          final dayTitles = w
              .records('task')
              .where(
                (row) =>
                    row['status'] != 'cancelled' &&
                    row['data']['date'] == dateText(taskDate),
              )
              .map((row) => row['data']['title'] as String)
              .toSet();
          final scope = (presetTitles ?? dayTitles.take(3)).join(', ');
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
              if (!w.ended && ['pending', 'active'].contains(row['status']))
                UmaAction(
                  'Lihat perubahan',
                  Icons.compare_arrows_rounded,
                  onPressed: w.busy
                      ? null
                      : () => openUma(UmaKind.agreement, agreement: row),
                ),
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
                        const Icon(
                          Icons.event_outlined,
                          color: brand,
                          size: 20,
                        ),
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
                      ], color: seaMist),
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

  Future<void> openNeighborhoodReport(Data agreement) =>
      exportDocument(context, w, agreement, const [], true);

  Widget payments() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      panel(const [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: cream,
            child: HandoffIcon('wallet', color: brand, size: 23),
          ),
          title: Text('Pembayaran rumah tangga'),
          subtitle: Text('Lihat rincian dan konfirmasi kedua pihak.'),
        ),
      ], color: blueWash),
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
            paymentProof,
          ]),
          primary: true,
        ),
      if (w.family && w.data['paired'] == true && !w.ended)
        guideHighlight(
          w.demo && guideStep == 3,
          UmaAction(
            'Baca bukti transfer',
            Icons.document_scanner_outlined,
            onPressed: w.busy
                ? null
                : () async {
                    await openUma(UmaKind.receipt);
                    if (mounted && guideStep == 3) setGuide(null);
                  },
          ),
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
        if ((item['data']['note'] as String? ?? '').isNotEmpty)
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
              const [amount, when, note, paymentProof],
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
              icon: const HandoffIcon('speaker', color: brand),
            ),
        ],
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 11),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [blueWash, seaMist]),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Text(
          rupiah.format(details['amount']),
          style: const TextStyle(
            fontSize: 31,
            fontWeight: FontWeight.w800,
            color: ink,
          ),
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
              backgroundColor: coralTint,
              label: Text(
                "Kasbon -${rupiah.format(details['deduction'])}",
                style: const TextStyle(color: coral),
              ),
            ),
          ],
        ),
      Text(details['note'] as String),
      if (details['corrects_id'] case final String originalId)
        Text(
          'Tambahan untuk pembayaran ${w.records('payment').where((record) => record['id'] == originalId).firstOrNull?['data']['date'] ?? originalId}',
          style: const TextStyle(color: muted),
        ),
      if (w.family && !w.ended && details['corrects_id'] == null)
        button(
          'Catat pembayaran tambahan',
          () => form(
            'Pembayaran tambahan',
            'payment',
            const [
              amount,
              when,
              EntryField('note', 'Alasan penyesuaian'),
              paymentProof,
            ],
            {'title': 'Penyesuaian', 'corrects_id': row['id']},
          ),
        ),
      statusTag(
        label(row['status']),
        done: ['confirmed', 'resolved'].contains(row['status']),
      ),
      proof(row, w.family && row['status'] == 'recorded', transfer: !w.family),
      if (!w.family && row['status'] == 'recorded' && !w.ended)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: brand,
                shape: const StadiumBorder(),
                minimumSize: const Size(0, 56),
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
              icon: const HandoffIcon('check', color: Colors.white),
              label: const Text('Sudah terima'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: ink,
                shape: const StadiumBorder(),
                minimumSize: const Size(0, 56),
                side: const BorderSide(color: warmCoral),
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
                          trailing:
                              entry['kind'] == 'payment' ||
                                  entry['kind'] == 'agreement' &&
                                      [
                                        'active',
                                        'superseded',
                                      ].contains(entry['status'])
                              ? IconButton(
                                  tooltip: 'Ekspor PDF arsip',
                                  icon: const Icon(
                                    Icons.picture_as_pdf_outlined,
                                  ),
                                  onPressed: () =>
                                      exportDocument(ctx, w, entry),
                                )
                              : null,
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

  Future<void> profilePage(String title, List<Widget> children) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(title)),
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: children,
            ),
          ),
        ),
      );

  Future<void> profileInvite() async {
    if (w.demo || w.data['paired'] == true) {
      await profilePage('Kode undangan', [
        panel([const Text('Pekerja sudah terhubung dengan rumah tangga ini.')]),
      ]);
      return;
    }
    if (w.ended) return;
    if (w.data['invite'] == null && !await w.act('invite')) return;
    if (!mounted) return;
    final code = w.data['invite'] as String?;
    if (code == null) return;
    await profilePage('Kode undangan', [
      panel([
        const Text(
          'Bagikan kode ini ke pekerja. Kode berlaku 24 jam dan sekali pakai.',
        ),
        SelectableText(
          code,
          style: const TextStyle(
            fontSize: 30,
            letterSpacing: 3,
            fontWeight: FontWeight.w700,
          ),
        ),
        button('Salin kode', () async {
          await Clipboard.setData(ClipboardData(text: code));
          if (mounted) message('Kode disalin.');
        }, primary: true),
      ]),
    ]);
  }

  Future<void> profileArchives(List<Data> agreements) =>
      profilePage('Unduh arsip PDF', [
        if (agreements.isEmpty)
          panel([const Text('Belum ada perjanjian yang siap dibagikan.')])
        else
          for (final agreement in agreements)
            ProfileRow(
              icon: 'doccheck',
              title: agreement['data']['title'] as String,
              subtitle: label(agreement['status']),
              onTap: () => exportDocument(context, w, agreement),
            ),
        if (!w.demo) ...[
          const SizedBox(height: 12),
          button('Arsip hubungan kerja', archives),
          button('Cocokkan dokumen', verifyDocument),
        ],
      ]);

  Future<void> profilePrivacy() => profilePage('Privasi & data', [
    panel([
      const Text(
        'Data rumah tangga',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      const Text(
        'Tugas, izin, perjanjian, dan pembayaran dibagikan kepada keluarga dan pekerja yang terhubung. Foto bukti tugas dihapus setelah tujuh hari.',
      ),
    ]),
    panel([
      const Text('Catatanku', style: TextStyle(fontWeight: FontWeight.w700)),
      const Text(
        'Catatan pribadi pekerja dienkripsi dan disimpan di perangkat. Pekerja mengendalikan catatan yang ingin dibagikan.',
      ),
    ]),
    panel([
      const Text(
        'Riwayat setelah berakhir',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      const Text(
        'Setelah hubungan kerja berakhir, kedua pihak masih bisa membuka riwayat dan mengekspor perjanjian.',
      ),
    ]),
  ]);

  Future<void> profileNotifications() {
    final pending = w
        .records('leave')
        .where((row) => row['status'] == 'pending')
        .length;
    final discussions = w
        .records('payment')
        .where((row) => row['status'] == 'discussion')
        .length;
    return profilePage('Notifikasi', [
      if (pending == 0 && discussions == 0)
        panel([
          const Text('Belum ada pemberitahuan yang perlu ditindaklanjuti.'),
        ]),
      if (pending > 0)
        panel([Text('$pending pengajuan izin menunggu jawaban.')]),
      if (discussions > 0)
        panel([Text('$discussions pembayaran sedang dibahas.')]),
    ]);
  }

  Widget settings() {
    final name = w.demo ? 'Bu Rina' : w.data['name'] as String? ?? 'Keluarga';
    final paired = w.data['paired'] == true;
    final agreements = w
        .records('agreement')
        .where((row) => ['active', 'superseded'].contains(row['status']))
        .toList();
    final active = agreements
        .where((row) => row['status'] == 'active')
        .firstOrNull;
    final start = DateTime.tryParse(active?['data']['date'] as String? ?? '');
    final joined = start == null
        ? null
        : 'Sejak ${DateFormat('d MMMM y', 'id_ID').format(start)}';
    final worker = w.demo ? 'Sari' : 'Pekerja terhubung';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileHeader(
          name: name,
          initial: w.demo ? 'R' : name.characters.first.toUpperCase(),
          workers: paired && !w.ended ? '1' : '0',
          tenure: start == null
              ? '-'
              : '${serviceMonths(start, DateTime.now())} bln',
          agreementVersion: active == null ? '-' : 'v${agreements.length}',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              const Text(
                'Pekerja',
                style: TextStyle(color: muted, fontWeight: FontWeight.w600),
              ),
              if (paired)
                ProfileRow(
                  icon: 'user',
                  title: worker,
                  subtitle: w.ended
                      ? 'Hubungan kerja berakhir'
                      : joined ?? 'Terhubung dengan rumah tangga',
                  avatar: w.demo ? 'S' : 'P',
                  onTap: () => profilePage('Data pekerja', [
                    panel([
                      Text(
                        worker,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        joined ?? 'Tanggal mulai tersedia setelah ada perjanjian aktif.',
                      ),
                      if (active != null)
                        Text(
                          'Upah bulanan ${rupiah.format(active['data']['amount'])}',
                        ),
                    ]),
                    if (active != null)
                      button('Lihat perjanjian', () => openWorkerAgreement()),
                  ]),
                ),
              if (!w.ended)
                ProfileRow(
                  icon: 'key',
                  title: 'Kode undangan',
                  onTap: w.busy ? null : profileInvite,
                ),
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Lainnya',
                  style: TextStyle(color: muted, fontWeight: FontWeight.w600),
                ),
              ),
              ProfileRow(
                icon: 'megaphone',
                title: 'Lapor ke RT/RW',
                onTap: () {
                  if (active == null) {
                    message('Buat dan sepakati perjanjian terlebih dahulu.');
                  } else {
                    unawaited(openNeighborhoodReport(active));
                  }
                },
              ),
              ProfileRow(
                icon: 'archive',
                title: 'Unduh arsip PDF',
                onTap: () => profileArchives(agreements),
              ),
              ProfileRow(
                icon: 'lock',
                title: 'Privasi & data',
                onTap: profilePrivacy,
              ),
              ProfileRow(
                icon: 'bell',
                title: 'Notifikasi',
                onTap: profileNotifications,
              ),
              if (w.demo)
                ProfileRow(
                  icon: 'swap',
                  title: 'Ganti peran',
                  demo: true,
                  onTap: switchDemoRole,
                ),
              if (!w.demo && paired && !w.ended)
                ProfileRow(
                  icon: 'logout',
                  title: 'Akhiri hubungan kerja',
                  onTap: w.busy
                      ? null
                      : () async {
                          if (await confirm(
                            'Akhiri hubungan kerja?',
                            'Kedua akun tetap bisa melihat riwayat. Tugas dan pembayaran baru ditutup.',
                          )) {
                            await w.act('end');
                          }
                        },
                ),
              if (!w.demo && w.ended) ...relationshipActions(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: coral,
                  minimumSize: const Size(0, 52),
                ),
                onPressed: w.busy
                    ? null
                    : () {
                        if (w.demo) {
                          w.stopDemo();
                        } else {
                          unawaited(w.client!.auth.signOut());
                        }
                      },
                icon: const HandoffIcon('logout', size: 20, color: coral),
                label: Text(w.demo ? 'Keluar dari demo' : 'Keluar'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void switchDemoRole() {
    setState(() {
      tab = 0;
      guideStep = null;
    });
    w.startDemo(!w.family);
  }

  Future<void> signOutWorker() async {
    final confirmed = await confirm(
      'Keluar dari akun ini?',
      'Setelah keluar, kamu bisa masuk dengan akun lain.',
    );
    if (!mounted || !confirmed) return;
    final showSignIn = widget.onSwitchAccount;
    try {
      await w.client!.auth.signOut();
      showSignIn();
    } catch (_) {
      if (mounted) message('Belum bisa keluar. Coba lagi.');
    }
  }

  Widget workerProfile() {
    final user = w.demo ? null : w.client?.auth.currentUser;
    final name = w.demo
        ? 'Sari'
        : umaText(user?.userMetadata?['full_name']) ?? 'Akun pekerja';
    final account = umaText(user?.email) ?? umaText(user?.phone);
    final agreements = w
        .records('agreement')
        .where((row) => ['active', 'superseded'].contains(row['status']));
    final active = agreements
        .where((row) => row['status'] == 'active')
        .firstOrNull;
    final start = DateTime.tryParse(active?['data']['date'] as String? ?? '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileHeader(
          name: name,
          initial: name.characters.first.toUpperCase(),
          account: account,
          tenure: start == null
              ? '-'
              : '${serviceMonths(start, DateTime.now())} bln',
          agreementVersion: active == null ? '-' : 'v${agreements.length}',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              if (w.demo)
                ProfileRow(
                  icon: 'swap',
                  title: 'Ganti peran',
                  subtitle: 'Lihat sebagai keluarga',
                  demo: true,
                  onTap: switchDemoRole,
                ),
              ProfileRow(
                icon: 'logout',
                title: w.demo ? 'Keluar dari demo' : 'Keluar / ganti akun',
                onTap: w.busy ? null : (w.demo ? w.stopDemo : signOutWorker),
              ),
              panel([
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const HandoffIcon('home', color: brand),
                  title: Text(w.data['name'] as String? ?? 'Rumah tangga'),
                  subtitle: Text(
                    w.ended
                        ? 'Hubungan kerja berakhir'
                        : 'Rumah tangga terhubung',
                  ),
                ),
              ], color: blueWash),
              if (active != null)
                ProfileRow(
                  icon: 'doccheck',
                  title: 'Lihat perjanjian',
                  onTap: openWorkerAgreement,
                ),
              ProfileRow(
                icon: 'lock',
                title: 'Privasi & data',
                onTap: profilePrivacy,
              ),
            ],
          ),
        ),
      ],
    );
  }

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
    ],
  );

  Widget demoMenu({Color color = ink, Widget? child}) {
    final items = [
      PopupMenuItem(
        value: 'switch',
        child: Text(
          w.family ? 'Lihat sebagai pekerja' : 'Lihat sebagai keluarga',
        ),
      ),
      const PopupMenuItem(value: 'exit', child: Text('Keluar dari demo')),
    ];
    return PopupMenuButton<String>(
      tooltip: 'Menu demo',
      icon: child == null ? HandoffIcon('dots', color: color) : null,
      child: child,
      itemBuilder: (_) => items,
      onSelected: (value) {
        if (value == 'exit') {
          w.stopDemo();
        } else {
          switchDemoRole();
        }
      },
    );
  }

  Widget textSizeButton({bool header = false}) => IconButton(
    onPressed: () async {
      setState(() => large = !large);
      await w.prefs.setBool('large-text', large);
    },
    tooltip: 'Ubah ukuran teks',
    style: header
        ? IconButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: const Color(0x29ffffff),
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          )
        : null,
    icon: Text(
      'Aa',
      style: TextStyle(
        color: header ? Colors.white : ink,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget heroHeader() {
    final name = w.demo
        ? (w.family ? 'Bu Rina' : 'Sari')
        : w.data['name'] as String? ?? 'Seruma';
    final initial = w.demo && w.family
        ? 'R'
        : name.characters.firstOrNull ?? 'S';
    final avatar = Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: w.family ? outline : seaMist, width: 2),
      ),
      child: Text(
        initial.toUpperCase(),
        style: TextStyle(
          color: brand,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    const white = TextStyle(
      color: Colors.white,
      fontSize: 20,
      fontWeight: FontWeight.w600,
    );
    if (w.family) {
      final greeting = switch (DateTime.now().hour) {
        < 11 => 'Selamat pagi,',
        < 15 => 'Selamat siang,',
        < 19 => 'Selamat sore,',
        _ => 'Selamat malam,',
      };
      return Row(
        children: [
          const UmaLogo(size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  greeting,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                Text(name, style: white, textAlign: TextAlign.end),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (w.demo)
            demoMenu(child: avatar)
          else
            InkWell(
              onTap: () => setState(() {
                tab = 4;
                guideStep = null;
              }),
              borderRadius: BorderRadius.circular(14),
              child: avatar,
            ),
        ],
      );
    }
    return Row(
      children: [
        if (w.demo) demoMenu(child: avatar) else avatar,
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            w.demo ? 'Halo, $name' : name,
            style: white.copyWith(fontSize: 22),
          ),
        ),
        textSizeButton(header: true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final linked = w.data['id'] != null;
    final isFamily = w.family;
    final titles = isFamily
        ? ['Beranda', 'Tugas', 'Perjanjian', 'Upah', 'Profil']
        : ['Hari Ini', 'Upah & Hak', 'Catatanku', 'Bantuan', 'Profil'];
    final icons = isFamily
        ? ['home', 'list', 'doccheck', 'wallet', 'user']
        : ['sun', 'wallet', 'notebook', 'lifebuoy', 'user'];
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
              demoWorkspace: w.demo ? w : null,
            ),
            3 => help(),
            4 => workerProfile(),
            _ => workerToday(),
          };
    final hasHero = linked && (tab == 0 || tab == 4 || !isFamily && tab == 1);
    final screen = Scaffold(
      appBar: hasHero
          ? null
          : AppBar(
              title: Text(
                linked ? titles[tab.clamp(0, titles.length - 1)] : 'Seruma',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 20,
                ),
              ),
              actions: [
                if (!linked) const UmaLogo(size: 40),
                if (w.demo)
                  demoMenu()
                else
                  IconButton(
                    onPressed: w.busy ? null : w.refresh,
                    tooltip: 'Muat ulang',
                    icon: const Icon(Icons.refresh),
                  ),
                textSizeButton(),
              ],
            ),
      bottomNavigationBar: linked
          ? DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: line)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (w.demo && guideStep != null) guideHint(),
                  NavigationBar(
                    height: isFamily ? 80 : 92,
                    selectedIndex: tab.clamp(0, titles.length - 1),
                    onDestinationSelected: (index) {
                      unawaited(tts.stop());
                      setState(() {
                        if (isFamily && index == 1 && tab != 1) {
                          taskDate = DateTime.now();
                        }
                        tab = index;
                      });
                      if (!w.demo || guideStep == null) return;
                      if (isFamily && index == 1 && guideStep == 0) {
                        setGuide(1);
                      } else if (isFamily && index == 3 && guideStep == 2) {
                        setGuide(3);
                      } else if (!isFamily && index == 1 && guideStep == 1) {
                        setGuide(null);
                      } else if (isFamily && index != 1 && guideStep == 1 ||
                          isFamily && index != 3 && guideStep == 3 ||
                          !isFamily && index != 0 && guideStep == 0) {
                        setGuide(null);
                      }
                    },
                    destinations: [
                      for (var i = 0; i < titles.length; i++)
                        NavigationDestination(
                          icon:
                              w.demo &&
                                  ((isFamily && guideStep == 0 && i == 1) ||
                                      (isFamily && guideStep == 2 && i == 3) ||
                                      (!isFamily && guideStep == 1 && i == 1))
                              ? CircleAvatar(
                                  radius: 20,
                                  backgroundColor: sunshine,
                                  child: HandoffIcon(
                                    icons[i],
                                    size: 22,
                                    color: ink,
                                  ),
                                )
                              : isFamily && i == 2
                              ? const CircleAvatar(
                                  backgroundColor: brand,
                                  foregroundColor: Colors.white,
                                  child: HandoffIcon(
                                    'doccheck',
                                    size: 24,
                                    color: Colors.white,
                                  ),
                                )
                              : HandoffIcon(
                                  icons[i],
                                  size: 22,
                                  color: i == tab ? brand : muted,
                                ),
                          label: titles[i],
                        ),
                    ],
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
      'cancelled': 'Dibatalkan',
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
