import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../core/design.dart';
import '../core/uma.dart';
import '../core/workspace.dart';
import 'forms.dart';
import 'proofs.dart';

class UmaAction extends StatelessWidget {
  const UmaAction(this.label, this.icon, {super.key, required this.onPressed});
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      backgroundColor: blueWash,
      foregroundColor: brand,
      side: const BorderSide(color: line),
    ),
    icon: Icon(icon, size: 18),
    label: Text(label),
    onPressed: onPressed,
  );
}

typedef PhotoCrop = ({
  Uint8List photo,
  double left,
  double right,
  double top,
  double bottom,
});

Uint8List _cropPhoto(PhotoCrop crop) {
  final source = img.decodeJpg(crop.photo);
  if (source == null) throw const FormatException('Foto belum bisa dibaca.');
  if (crop.left == 0 && crop.right == 1 && crop.top == 0 && crop.bottom == 1) {
    return crop.photo;
  }
  final left = (source.width * crop.left).floor();
  final top = (source.height * crop.top).floor();
  final width = (source.width * crop.right).ceil() - left;
  final height = (source.height * crop.bottom).ceil() - top;
  return compressProof(
    img.encodeJpg(
      img.copyCrop(source, x: left, y: top, width: width, height: height),
    ),
  );
}

class UmaPage extends StatefulWidget {
  const UmaPage({
    super.key,
    required this.workspace,
    required this.kind,
    required this.speak,
    this.agreement,
  });

  final Workspace workspace;
  final UmaKind kind;
  final Future<void> Function(String) speak;
  final Data? agreement;

  @override
  State<UmaPage> createState() => _UmaPageState();
}

class _UmaPageState extends State<UmaPage> with WidgetsBindingObserver {
  final input = TextEditingController();
  final note = TextEditingController();
  final amount = TextEditingController();
  final form = GlobalKey<FormState>();
  final tasks = <_TaskDraft>[];
  UmaRecording? recorder;
  AudioPlayer? playback;
  Timer? timer;
  Uint8List? audio;
  Uint8List? photo;
  Uint8List? preparedPhoto;
  final highlights = <String>[];
  final amounts = <int>[];
  var horizontal = const RangeValues(0, 1);
  var vertical = const RangeValues(0, 1);
  String? day;
  String? proposed;
  String? leaveTime;
  String paymentType = 'Gaji';
  String? error;
  String? previousPayload;
  String? transaction;
  bool review = false;
  bool attaching = true;
  bool recording = false;
  bool busy = false;
  bool explained = false;
  int elapsed = 0;
  Duration? recordedDuration;

  Workspace get w => widget.workspace;
  UmaKind get kind => widget.kind;
  String get title => switch (kind) {
    UmaKind.leave => 'Bicara ke Uma',
    UmaKind.receipt => 'Baca bukti transfer',
    UmaKind.tasks => 'Tempel chat jadi jadwal',
    UmaKind.agreement => 'Lihat perubahan',
  };
  (Color, Color, Color, IconData) get palette => switch (kind) {
    UmaKind.leave => (ink, brand, blueWash, Icons.mic_none_rounded),
    UmaKind.receipt => (ink, brand, seaMist, Icons.receipt_long_outlined),
    UmaKind.tasks => (brand, ink, sunshine, Icons.calendar_view_week_outlined),
    UmaKind.agreement => (ink, brand, cream, Icons.compare_arrows_rounded),
  };

  UmaExpression get expression {
    if (recording) return UmaExpression.listen;
    if (busy) return UmaExpression.thinking;
    if (error != null) return UmaExpression.retry;
    if (review || explained) return UmaExpression.success;
    if (!w.demo && w.cached) return UmaExpression.worried;
    return switch (kind) {
      UmaKind.leave => UmaExpression.listen,
      UmaKind.receipt => UmaExpression.scan,
      UmaKind.tasks => UmaExpression.schedule,
      UmaKind.agreement => UmaExpression.explain,
    };
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    unawaited(recorder?.dispose());
    unawaited(playback?.dispose());
    input.dispose();
    note.dispose();
    amount.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && recording) {
      unawaited(stopRecording());
    }
    if (state == AppLifecycleState.paused) unawaited(playback?.stop());
  }

  Future<void> playRecording() async {
    final bytes = audio;
    if (bytes == null) return;
    try {
      final player = playback ??= AudioPlayer();
      await player.stop();
      await player.play(BytesSource(bytes, mimeType: 'audio/wav'));
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Rekaman belum bisa diputar. Kamu bisa rekam lagi atau ketik.',
        );
      }
    }
  }

  Future<void> startRecording() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await playback?.stop();
      recorder ??= UmaRecording();
      final allowed = await recorder!.start();
      if (!mounted) return;
      if (!allowed) {
        error =
            'Akses mikrofon belum diizinkan. Kamu bisa ketik atau isi manual.';
        return;
      }
      audio = null;
      recording = true;
      elapsed = 0;
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !recording) return;
        setState(() => elapsed++);
        if (elapsed >= 30) unawaited(stopRecording());
      });
    } catch (_) {
      error = 'Mikrofon belum bisa dipakai. Coba lagi atau ketik.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> stopRecording() async {
    if (!recording) return;
    timer?.cancel();
    setState(() {
      recording = false;
      busy = true;
    });
    try {
      final bytes = await recorder?.stop();
      if (!mounted) return;
      audio = bytes;
      recordedDuration = Duration(seconds: elapsed);
      if (bytes == null) error = 'Rekaman terlalu singkat. Coba rekam lagi.';
    } catch (_) {
      error = 'Rekaman belum bisa dibuka. Kamu bisa ketik sebagai gantinya.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> choosePhoto(ImageSource source) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final selected = await pickProof(source);
      if (!mounted || selected == null) return;
      photo = selected;
      horizontal = vertical = const RangeValues(0, 1);
    } on FormatException catch (issue) {
      error = issue.message;
    } catch (_) {
      error = 'Foto belum bisa dibuka. Pilih foto lain atau isi manual.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<Uint8List?> preparePhoto() async {
    final selected = photo;
    if (selected == null) return null;
    return compute(_cropPhoto, (
      photo: selected,
      left: horizontal.start,
      right: horizontal.end,
      top: vertical.start,
      bottom: vertical.end,
    ));
  }

  Future<void> process({bool sample = false, bool manual = false}) async {
    if (busy || recording) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await playback?.stop();
      if (kind == UmaKind.receipt) preparedPhoto = await preparePhoto();
      if (!mounted) return;
      final data = manual
          ? <String, dynamic>{}
          : sample
          ? umaDemo(kind)
          : w.demo && kind == UmaKind.leave
          ? umaDemoLeave(input.text, today: DateTime.now())
          : await requestUma(
              w,
              kind,
              text:
                  input.text.trim().isEmpty ||
                      kind == UmaKind.agreement ||
                      (kind == UmaKind.leave && audio != null)
                  ? null
                  : input.text.trim(),
              media: kind == UmaKind.leave ? audio : preparedPhoto,
              agreement: widget.agreement?['id'] as String?,
            );
      if (!mounted) return;
      if (kind == UmaKind.agreement) {
        highlights
          ..clear()
          ..addAll((data['highlights'] as List? ?? []).whereType<String>());
        explained = true;
        return;
      }
      if (kind == UmaKind.tasks) {
        tasks
          ..clear()
          ..addAll(
            (data['tasks'] as List? ?? []).map(
              (value) => _TaskDraft(umaData(value)),
            ),
          );
        if (tasks.isEmpty) {
          error = 'Belum ada tugas yang jelas. Periksa kutipan atau tambah tugas manual.';
          return;
        }
      } else {
        day = umaDate(data['date']);
        proposed = umaDate(data['proposed_date']);
        leaveTime = umaText(data['time']);
        note.text =
            umaText(data['note']) ??
            (manual && kind == UmaKind.leave ? input.text.trim() : '');
        amounts
          ..clear()
          ..addAll((data['amounts'] as List? ?? []).whereType<int>());
        amount.text = amounts.length == 1 ? amounts.single.toString() : '';
      }
      audio = null;
      photo = null;
      input.clear();
      review = true;
    } on UmaUnavailable catch (issue) {
      error = issue.message;
    } on FormatException catch (issue) {
      error = issue.message;
    } catch (_) {
      error = 'Input belum bisa diproses. Coba lagi atau isi manual.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save(String action, Data values) async {
    if (busy) return;
    final encoded = jsonEncode(values);
    if (encoded != previousPayload) {
      transaction = requestId();
      previousPayload = encoded;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final saved = await w.act(action, {...values, 'request': transaction});
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      busy = false;
      error = w.error ?? 'Belum tersimpan. Coba lagi.';
    });
  }

  Future<void> saveForm() async {
    if (form.currentState?.validate() != true) return;
    if (day == null || (kind == UmaKind.leave && proposed == day)) {
      setState(
        () => error = day == null
            ? 'Pilih tanggal terlebih dahulu.'
            : 'Tanggal pengganti harus berbeda.',
      );
      return;
    }
    if (kind == UmaKind.leave) {
      await save('leave', {
        'date': day,
        'note': [
          if (leaveTime != null) 'Waktu: $leaveTime.',
          note.text.trim(),
        ].join(' '),
        if (proposed != null) 'proposed_date': proposed,
      });
    } else {
      await save('payment', {
        'title': paymentType,
        'amount': int.parse(amount.text.trim()),
        'date': day,
        'note': note.text.trim(),
        if (attaching && preparedPhoto != null)
          'proof_base64': base64Encode(preparedPhoto!),
      });
    }
  }

  Future<void> pickDay(String? current, ValueChanged<String> picked) async {
    final now = DateTime.now();
    final first = DateTime(1920);
    final last = DateTime(now.year + 4);
    final parsed = current == null ? now : DateTime.parse(current);
    final value = await showDatePicker(
      context: context,
      initialDate: parsed.isBefore(first) || parsed.isAfter(last)
          ? now
          : parsed,
      firstDate: first,
      lastDate: last,
    );
    if (mounted && value != null) setState(() => picked(dateText(value)));
  }

  Widget dateButton(String label, String? value, ValueChanged<String> picked) =>
      OutlinedButton.icon(
        onPressed: busy ? null : () => pickDay(value, picked),
        icon: const Icon(Icons.calendar_today_outlined, size: 18),
        label: Text(value == null ? label : '$label · ${umaDayLabel(value)}'),
      );

  Widget box(List<Widget> children, {Color? color}) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: color ?? paper,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: line),
      boxShadow: const [
        BoxShadow(color: inkFaint, offset: Offset(0, 4), blurRadius: 12),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: children,
    ),
  );

  Widget intro(String description) {
    final (start, end, highlight, icon) = palette;
    final heading = switch (kind) {
      UmaKind.leave => review ? 'Draf izin' : 'Ceritakan izinmu',
      UmaKind.receipt => review ? 'Draf pembayaran' : 'Siapkan bukti transfer',
      UmaKind.tasks => review ? 'Tinjau jadwal' : 'Susun tugas dari chat',
      UmaKind.agreement => 'Tinjau perjanjian',
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(23),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [start, end],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: RoofTexture())),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 10, 18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Icon(icon, color: highlight, size: 21),
                        Text(
                          heading,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            height: 1.12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          description,
                          style: const TextStyle(
                            color: blueWash,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  UmaMascot(size: 78, expression: expression),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget get notice => Text(
    w.demo
        ? kind == UmaKind.leave
              ? 'Di demo, teksmu dipakai untuk membuat draf di perangkat ini.'
              : 'Mode demo memakai contoh sintetis.'
        : switch (kind) {
            UmaKind.leave => 'Seruma mengirim rekaman atau teks yang kamu pilih ke Google Gemini setelah kamu menekan Proses dengan Uma.',
            UmaKind.receipt => 'Seruma mengirim foto sesuai pratinjau ke Google Gemini setelah kamu menekan Proses dengan Uma.',
            UmaKind.tasks => 'Seruma mengirim kutipan di bawah ke Google Gemini setelah kamu menekan Proses dengan Uma.',
            UmaKind.agreement => 'Setelah kamu menekan Proses dengan Uma, Seruma mengirim daftar nama bagian yang berubah ke Google Gemini untuk mengurutkan sorotan.',
          },
    style: const TextStyle(color: muted, fontSize: 13),
  );

  List<Widget> get capture => [
    intro(switch (kind) {
      UmaKind.leave =>
        w.demo
            ? 'Ketik atau tempel pesan izin untuk membuat draf.'
            : 'Rekam, ketik, atau tempel permintaan izinmu.',
      UmaKind.receipt => 'Gunakan kamera atau pilih foto dari galeri.',
      UmaKind.tasks => 'Tempel bagian percakapan yang berisi tugas.',
      UmaKind.agreement => '',
    }),
    box([
      if (kind == UmaKind.leave) ...[
        if (!w.demo) ...[
          FilledButton.icon(
            onPressed: busy
                ? null
                : recording
                ? stopRecording
                : startRecording,
            icon: Icon(recording ? Icons.stop_rounded : Icons.mic_none_rounded),
            label: Text(
              recording
                  ? 'Berhenti merekam · ${elapsed}s'
                  : audio != null
                  ? 'Rekam ulang'
                  : 'Mulai merekam',
            ),
          ),
          if (recording)
            TextButton(
              onPressed: () async {
                await stopRecording();
                if (mounted) setState(() => audio = null);
              },
              child: const Text('Batalkan rekaman'),
            ),
          if (audio != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.graphic_eq_rounded, color: brand),
              title: Text(
                'Rekaman siap · ${recordedDuration?.inSeconds ?? 0} detik',
              ),
              trailing: IconButton(
                tooltip: 'Hapus rekaman',
                onPressed: busy
                    ? null
                    : () async {
                        await playback?.stop();
                        if (mounted) setState(() => audio = null);
                      },
                icon: const Icon(Icons.close),
              ),
            ),
          if (audio != null)
            OutlinedButton.icon(
              onPressed: busy ? null : playRecording,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Putar rekaman'),
            ),
        ],
        if (!recording && audio == null)
          TextField(
            controller: input,
            enabled: !busy,
            maxLength: 1500,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Ketik atau tempel pesan izin',
              hintText: sampleLeave,
              alignLabelWithHint: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
      ],
      if (kind == UmaKind.receipt && w.demo)
        const ListTile(
          leading: Icon(Icons.receipt_long_outlined, color: brand),
          title: Text('Contoh bukti transfer'),
          subtitle: Text('Rp1.700.000 · Rp1.750.000'),
        ),
      if (kind == UmaKind.receipt && !w.demo) ...[
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: busy ? null : () => choosePhoto(ImageSource.camera),
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('Kamera'),
            ),
            OutlinedButton.icon(
              onPressed: busy ? null : () => choosePhoto(ImageSource.gallery),
              icon: const Icon(Icons.image_outlined),
              label: const Text('Galeri'),
            ),
          ],
        ),
        if (photo != null) ...[
          _CropPreview(
            photo: photo!,
            horizontal: horizontal,
            vertical: vertical,
          ),
          const Text('Pangkas sisi kiri dan kanan'),
          RangeSlider(
            values: horizontal,
            labels: RangeLabels(
              '${(horizontal.start * 100).round()}%',
              '${(horizontal.end * 100).round()}%',
            ),
            onChanged: busy
                ? null
                : (value) {
                    if (value.end - value.start >= .15) {
                      setState(() => horizontal = value);
                    }
                  },
          ),
          const Text('Pangkas bagian atas dan bawah'),
          RangeSlider(
            values: vertical,
            labels: RangeLabels(
              '${(vertical.start * 100).round()}%',
              '${(vertical.end * 100).round()}%',
            ),
            onChanged: busy
                ? null
                : (value) {
                    if (value.end - value.start >= .15) {
                      setState(() => vertical = value);
                    }
                  },
          ),
        ],
      ],
      if (kind == UmaKind.tasks && w.demo) const Text(sampleChat),
      if (kind == UmaKind.tasks && !w.demo)
        TextField(
          controller: input,
          enabled: !busy,
          minLines: 4,
          maxLines: 6,
          maxLength: 3000,
          decoration: const InputDecoration(
            labelText: 'Kutipan chat',
            hintText: 'Besok pagi cuci baju, sorenya angkat jemuran.',
            alignLabelWithHint: true,
          ),
          onChanged: (_) => setState(() {}),
        ),
      notice,
      if (!w.demo || kind == UmaKind.leave)
        FilledButton.icon(
          onPressed: busy || recording || !hasInput ? null : process,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: const Text('Proses dengan Uma'),
        ),
      if (w.demo && kind == UmaKind.leave)
        OutlinedButton.icon(
          onPressed: busy ? null : () => process(sample: true),
          icon: const Icon(Icons.play_arrow_outlined),
          label: const Text('Coba contoh demo'),
        ),
      if (w.demo && kind != UmaKind.leave)
        FilledButton.icon(
          onPressed: busy ? null : () => process(sample: true),
          icon: const Icon(Icons.auto_awesome_outlined),
          label: const Text('Coba contoh demo'),
        ),
      TextButton(
        onPressed: busy || recording
            ? null
            : kind == UmaKind.tasks
            ? () => addManualTask()
            : () => process(manual: true),
        child: Text(
          kind == UmaKind.tasks ? 'Tambah tugas manual' : 'Isi manual',
        ),
      ),
    ]),
  ];

  bool get hasInput => switch (kind) {
    UmaKind.leave => audio != null || input.text.trim().isNotEmpty,
    UmaKind.receipt => photo != null,
    UmaKind.tasks => input.text.trim().isNotEmpty,
    UmaKind.agreement => true,
  };

  Iterable<Data> get existingPayments => w.records('payment').where((row) {
    final details = umaData(row['data']);
    return day != null &&
        details['date'] == day &&
        details['amount'] == int.tryParse(amount.text.trim());
  });

  Future<void> showPayment(Data payment) => showDialog<void>(
    context: context,
    builder: (ctx) {
      final details = umaData(payment['data']);
      return AlertDialog(
        title: Text(
          '${details['title']} · ${umaMoney.format(details['amount'])}',
        ),
        content: Text(
          '${umaDayLabel(details['date'] as String)}\n${details['note']}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      );
    },
  );

  Widget get reviewForm => Form(
    key: form,
    child: box([
      if (kind == UmaKind.receipt) ...[
        DropdownButtonFormField<String>(
          initialValue: paymentType,
          decoration: const InputDecoration(labelText: 'Jenis pembayaran'),
          items: [
            for (final option in ['Gaji', 'THR', 'Penyesuaian'])
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: busy
              ? null
              : (value) => setState(() => paymentType = value!),
        ),
        if (amounts.length > 1)
          const Text(
            'Ada beberapa kemungkinan nominal. Pilih atau masukkan dari bukti.',
          ),
        if (amounts.length > 1)
          Wrap(
            spacing: 8,
            children: [
              for (final value in amounts)
                ChoiceChip(
                  label: Text(umaMoney.format(value)),
                  selected: amount.text == value.toString(),
                  onSelected: busy
                      ? null
                      : (_) => setState(() => amount.text = value.toString()),
                ),
            ],
          ),
        TextFormField(
          controller: amount,
          enabled: !busy,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Nominal rupiah'),
          onChanged: (_) => setState(() {}),
          validator: (raw) {
            final number = int.tryParse(raw?.trim() ?? '');
            return number == null || number < 1 || number > 1000000000
                ? 'Masukkan nominal rupiah yang valid.'
                : null;
          },
        ),
      ],
      dateButton(
        kind == UmaKind.leave ? 'Tanggal izin' : 'Tanggal pembayaran',
        day,
        (value) => day = value,
      ),
      if (kind == UmaKind.leave) ...[
        if (leaveTime != null)
          DropdownButtonFormField<String>(
            initialValue: leaveTime,
            decoration: const InputDecoration(labelText: 'Keterangan waktu'),
            items: [
              for (final value in umaSlots)
                DropdownMenuItem(value: value, child: Text(value)),
            ],
            onChanged: busy
                ? null
                : (value) => setState(() => leaveTime = value),
          ),
        Row(
          children: [
            Expanded(
              child: dateButton(
                'Tanggal pengganti (opsional)',
                proposed,
                (value) => proposed = value,
              ),
            ),
            if (proposed != null)
              IconButton(
                onPressed: busy ? null : () => setState(() => proposed = null),
                tooltip: 'Hapus usulan tanggal',
                icon: const Icon(Icons.close),
              ),
          ],
        ),
      ],
      TextFormField(
        controller: note,
        enabled: !busy,
        maxLines: 3,
        maxLength: 2000,
        decoration: InputDecoration(
          labelText: kind == UmaKind.leave
              ? 'Alasan izin'
              : 'Metode dan rincian',
        ),
        validator: (value) =>
            value == null || value.trim().isEmpty ? 'Wajib diisi' : null,
      ),
      if (kind == UmaKind.leave)
        OutlinedButton.icon(
          onPressed: busy
              ? null
              : () => widget.speak(
                  [
                    if (day != null) 'Tanggal izin ${umaDayLabel(day!)}.',
                    if (proposed != null)
                      'Usulan pengganti ${umaDayLabel(proposed!)}.',
                    if (leaveTime != null) 'Waktu $leaveTime.',
                    note.text.trim().isEmpty
                        ? 'Alasan belum diisi.'
                        : note.text.trim(),
                  ].join(' '),
                ),
          icon: const Icon(Icons.volume_up_outlined),
          label: const Text('Dengarkan draf'),
        ),
      if (kind == UmaKind.receipt) ...[
        for (final payment in existingPayments)
          TextButton.icon(
            onPressed: () => showPayment(payment),
            icon: const Icon(Icons.info_outline),
            label: const Text(
              'Lihat pembayaran dengan nominal dan tanggal sama',
            ),
          ),
        if (preparedPhoto != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              preparedPhoto!,
              height: 132,
              fit: BoxFit.contain,
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: attaching,
            onChanged: busy
                ? null
                : (value) => setState(() => attaching = value ?? false),
            title: const Text('Lampirkan foto ini'),
          ),
        ],
      ],
      FilledButton(
        onPressed: busy ? null : saveForm,
        child: Text(
          kind == UmaKind.leave ? 'Kirim pengajuan' : 'Simpan pembayaran',
        ),
      ),
    ]),
  );

  bool duplicate(_TaskDraft task) {
    bool same(Data item) =>
        umaText(item['title'])?.toLowerCase() ==
            task.title.trim().toLowerCase() &&
        item['date'] == task.day &&
        item['slot'] == task.slot;
    return w
            .records('task')
            .any(
              (row) => row['status'] == 'todo' && same(umaData(row['data'])),
            ) ||
        tasks
            .takeWhile((other) => other != task)
            .any((other) => other.selected && same(other.payload));
  }

  Future<void> addManualTask([_TaskDraft? draft]) async {
    final values = await entryForm(
      context,
      draft == null ? 'Tugas baru' : 'Tinjau tugas berulang',
      [
        EntryField('title', 'Nama tugas', initial: draft?.title),
        EntryField('date', 'Tanggal', initial: draft?.day, date: true),
        EntryField('slot', 'Waktu', initial: draft?.slot, options: umaSlots),
        EntryField(
          'repeat',
          'Pengulangan',
          initial: draft == null ? null : 'Harian selama 7 hari',
          options: const [
            'Sekali',
            'Harian selama 7 hari',
            'Mingguan selama 4 minggu',
          ],
        ),
      ],
    );
    if (!mounted || values == null) return;
    if (draft == null) {
      await save('task', values);
    } else {
      setState(() {
        busy = true;
        error = null;
      });
      final saved = await w.act('task', values);
      if (!mounted) return;
      setState(() {
        busy = false;
        if (saved) {
          tasks.remove(draft);
        } else {
          error = w.error ?? 'Tugas belum tersimpan.';
        }
      });
    }
  }

  Future<void> saveTasks() async {
    final selected = tasks
        .where((task) => task.selected && !task.recurring)
        .toList();
    if (selected.isEmpty || selected.any((task) => !task.valid)) {
      setState(
        () => error = selected.isEmpty
            ? 'Pilih minimal satu tugas.'
            : 'Lengkapi nama, tanggal, dan waktu pada kartu yang ditandai.',
      );
      return;
    }
    final dupes = selected.where(duplicate);
    if (dupes.isNotEmpty) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Simpan tugas yang mirip?'),
          content: Text(dupes.map((task) => '• ${task.title}').join('\n')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Tinjau lagi'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Tetap simpan'),
            ),
          ],
        ),
      );
      if (!mounted || proceed != true) return;
    }
    await save('task_batch', {
      'tasks': selected.map((task) => task.payload).toList(),
    });
  }

  Widget taskCard(_TaskDraft task, int index) => KeyedSubtree(
    key: ObjectKey(task),
    child: box(
      [
        Row(
          children: [
            if (!task.recurring)
              Checkbox(
                value: task.selected,
                onChanged: busy
                    ? null
                    : (value) => setState(() => task.selected = value ?? false),
              ),
            Expanded(
              child: Text(
                task.recurring ? 'Tugas berulang' : 'Tugas ${index + 1}',
                style: const TextStyle(color: ink, fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: 'Hapus kartu tugas',
              onPressed: busy ? null : () => setState(() => tasks.remove(task)),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        TextFormField(
          initialValue: task.title,
          enabled: !busy,
          maxLength: 100,
          decoration: const InputDecoration(labelText: 'Nama tugas'),
          onChanged: (text) => setState(() => task.title = text),
        ),
        dateButton('Tanggal', task.day, (value) => task.day = value),
        DropdownButtonFormField<String>(
          initialValue: task.slot,
          decoration: const InputDecoration(labelText: 'Waktu'),
          items: [
            for (final slot in umaSlots)
              DropdownMenuItem(value: slot, child: Text(slot)),
          ],
          onChanged: busy ? null : (value) => setState(() => task.slot = value),
        ),
        if (!task.valid && !task.recurring)
          const Text(
            'Lengkapi kartu ini sebelum disimpan.',
            style: TextStyle(color: coral),
          ),
        if (duplicate(task))
          const Text(
            'Ada tugas dengan nama, tanggal, dan waktu yang sama.',
            style: TextStyle(color: coral),
          ),
        if (task.recurring) ...[
          const Text(
            'Kutipan menyebut pengulangan. Pilih frekuensinya di formulir tugas.',
          ),
          OutlinedButton(
            onPressed: busy ? null : () => addManualTask(task),
            child: const Text('Tinjau pengulangan'),
          ),
        ],
      ],
      color: switch (task.slot) {
        'Pagi' => seaMist,
        'Siang' => cream,
        'Sore' => blueWash,
        _ => Colors.white,
      },
    ),
  );

  List<Widget> agreementReview() {
    final target = widget.agreement!;
    final before = agreementBaseline(w, target);
    final changes = compareAgreement(target, before);
    if (highlights.isNotEmpty) {
      final original = List<AgreementChange>.of(changes);
      int rank(AgreementChange item) {
        final place = highlights.indexOf(item.key);
        return place < 0 ? highlights.length + original.indexOf(item) : place;
      }

      changes.sort((a, b) => rank(a).compareTo(rank(b)));
    }
    final original = umaData(target['data']);
    final summary = changes
        .map(
          (change) => before == null
              ? '${change.label}, ${change.after}.'
              : '${change.label} berubah dari ${change.before} menjadi ${change.after}.',
        )
        .join(' ');
    return [
      intro(
        before == null
            ? 'Ringkasan perjanjian pertama.'
            : 'Cek isi dan bandingkan dengan versi sebelumnya.',
      ),
      if (changes.isEmpty)
        box([
          const Text('Tidak ada perubahan pada bagian terstruktur perjanjian.'),
        ]),
      if (!explained && changes.isNotEmpty)
        box([
          notice,
          FilledButton.icon(
            onPressed: busy ? null : () => process(sample: w.demo),
            icon: const Icon(Icons.auto_awesome_outlined),
            label: const Text('Proses dengan Uma'),
          ),
        ]),
      if (explained && highlights.isNotEmpty)
        box([
          const Text(
            'Sorotan Uma',
            style: TextStyle(color: ink, fontWeight: FontWeight.w700),
          ),
          for (final change
              in changes
                  .where((change) => highlights.contains(change.key))
                  .take(2))
            Text(
              before == null
                  ? '${change.label} · ${change.after}'
                  : '${change.label} berubah dari ${change.before} menjadi ${change.after}.',
            ),
        ], color: seaMist),
      for (final change in changes)
        box([
          Text(
            change.label,
            style: const TextStyle(fontWeight: FontWeight.w700, color: ink),
          ),
          if (before != null)
            Text(
              'Sebelumnya · ${change.before}',
              style: const TextStyle(color: muted),
            ),
          Text(
            '${before == null ? 'Tercatat' : 'Versi ini'} · ${change.after}',
            style: const TextStyle(color: brand, fontWeight: FontWeight.w600),
          ),
        ]),
      if (changes.isNotEmpty)
        OutlinedButton.icon(
          onPressed: () => widget.speak(summary),
          icon: const Icon(Icons.volume_up_outlined),
          label: const Text('Dengarkan ringkasan'),
        ),
      ExpansionTile(
        title: const Text('Lihat isi perjanjian'),
        children: [
          ListTile(
            title: Text(original['title'] as String? ?? 'Perjanjian'),
            subtitle: Text(original['note'] as String? ?? ''),
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final content = kind == UmaKind.agreement
        ? agreementReview()
        : !review
        ? capture
        : [
            intro(
              kind == UmaKind.tasks
                  ? 'Pilih kartu yang ingin kamu simpan ke jadwal.'
                  : 'Periksa tanggal dan rincian sebelum menyimpan.',
            ),
            if (kind == UmaKind.tasks) ...[
              for (final (index, task) in tasks.indexed) taskCard(task, index),
              if (tasks.any((task) => task.selected && !task.recurring))
                FilledButton(
                  onPressed: busy ? null : saveTasks,
                  child: const Text('Simpan tugas terpilih'),
                ),
              if (tasks.isEmpty)
                OutlinedButton(
                  onPressed: busy ? null : () => addManualTask(),
                  child: const Text('Tambah tugas manual'),
                ),
            ] else
              reviewForm,
          ];

    return Scaffold(
      backgroundColor: canvas,
      appBar: AppBar(
        backgroundColor: canvas,
        title: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Semantics(
                  liveRegion: true,
                  child: box([
                    Text(error!, style: const TextStyle(color: ink)),
                  ], color: coralTint),
                ),
              ),
            for (final item in content)
              Padding(padding: const EdgeInsets.only(bottom: 12), child: item),
          ],
        ),
      ),
    );
  }
}

class _TaskDraft {
  _TaskDraft(Data data)
    : title = umaText(data['title']) ?? '',
      day = umaDate(data['date']),
      slot = umaSlots.contains(data['slot']) ? data['slot'] as String : null,
      recurring = data['recurring'] == true;
  String title;
  String? day;
  String? slot;
  final bool recurring;
  bool selected = true;

  bool get valid =>
      title.trim().isNotEmpty &&
      title.trim().length <= 100 &&
      day != null &&
      slot != null;
  Data get payload => {'title': title.trim(), 'date': day, 'slot': slot};
}

class _CropPreview extends StatelessWidget {
  const _CropPreview({
    required this.photo,
    required this.horizontal,
    required this.vertical,
  });
  final Uint8List photo;
  final RangeValues horizontal;
  final RangeValues vertical;

  @override
  Widget build(BuildContext context) {
    final image = img.decodeJpg(photo);
    if (image == null) return const SizedBox.shrink();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 220),
        child: AspectRatio(
          aspectRatio: image.width / image.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final height = constraints.maxHeight;
              final left = width * horizontal.start;
              final right = width * (1 - horizontal.end);
              final top = height * vertical.start;
              final bottom = height * (1 - vertical.end);
              return Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(photo, fit: BoxFit.fill),
                  Positioned(
                    top: 0,
                    bottom: 0,
                    left: 0,
                    width: left,
                    child: const ColoredBox(color: inkScrim),
                  ),
                  Positioned(
                    top: 0,
                    bottom: 0,
                    right: 0,
                    width: right,
                    child: const ColoredBox(color: inkScrim),
                  ),
                  Positioned(
                    top: 0,
                    left: left,
                    right: right,
                    height: top,
                    child: const ColoredBox(color: inkScrim),
                  ),
                  Positioned(
                    bottom: 0,
                    left: left,
                    right: right,
                    height: bottom,
                    child: const ColoredBox(color: inkScrim),
                  ),
                  Positioned.fill(
                    left: left,
                    right: right,
                    top: top,
                    bottom: bottom,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: brand, width: 2),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
