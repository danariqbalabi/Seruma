import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'workspace.dart';

enum UmaKind { leave, receipt, agreement, tasks }

const umaSlots = ['Pagi', 'Siang', 'Sore'];
const sampleLeave = 'Besok saya izin untuk ke puskesmas. Bisa saya ganti lusa?';
const sampleChat = 'Besok pagi cuci baju, sorenya angkat jemuran.';

Data umaData(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};
String? umaText(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

String? umaDate(Object? value) {
  final text = umaText(value);
  final day = text == null ? null : DateTime.tryParse(text);
  return day != null && dateText(day) == text ? text : null;
}

String umaDayLabel(String day) =>
    DateFormat('d MMMM yyyy', 'id_ID').format(DateTime.parse(day));

final umaMoney = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp',
  decimalDigits: 0,
);

class UmaUnavailable implements Exception {
  const UmaUnavailable(this.message);
  final String message;
}

Future<Data> requestUma(
  Workspace workspace,
  UmaKind kind, {
  String? text,
  Uint8List? media,
  String? agreement,
}) async {
  final client = workspace.client;
  if (client == null || workspace.demo) {
    throw const UmaUnavailable('Gunakan contoh demo atau isi manual.');
  }
  try {
    final result = await client.functions
        .invoke(
          'uma-draft',
          body: {
            'operation': kind.name,
            'consent': true,
            'today': dateText(DateTime.now()),
            'text': ?text,
            if (media != null) 'media': base64Encode(media),
            'agreement': ?agreement,
          },
        )
        .timeout(const Duration(seconds: 25));
    return umaData(result.data);
  } on FunctionException catch (error) {
    throw UmaUnavailable(switch (error.status) {
      429 => 'Batas penggunaan Uma tercapai. Coba lagi nanti atau isi manual.',
      503 => 'Uma belum tersedia. Kamu bisa lanjut dengan input manual.',
      _ =>
        'Uma belum bisa membaca input ini. Coba sekali lagi atau isi manual.',
    });
  } on TimeoutException {
    throw const UmaUnavailable(
      'Uma belum merespons. Coba lagi atau isi manual.',
    );
  } catch (_) {
    throw const UmaUnavailable(
      'Koneksi ke Uma terputus. Coba lagi atau isi manual.',
    );
  }
}

Data umaDemo(UmaKind kind) {
  final now = DateTime.now();
  final tomorrow = dateText(DateTime(now.year, now.month, now.day + 1));
  return switch (kind) {
    UmaKind.leave => {
      'date': tomorrow,
      'proposed_date': dateText(DateTime(now.year, now.month, now.day + 2)),
      'note': 'Ke puskesmas',
    },
    UmaKind.receipt => {
      'date': dateText(now),
      'amounts': [1700000, 1750000],
    },
    UmaKind.tasks => {
      'tasks': [
        {'title': 'Cuci baju', 'date': tomorrow, 'slot': 'Pagi'},
        {'title': 'Angkat jemuran', 'date': tomorrow, 'slot': 'Sore'},
      ],
    },
    UmaKind.agreement => {
      'highlights': ['amount', 'hours', 'rest_days'],
    },
  };
}

Data umaDemoLeave(String text, {required DateTime today}) {
  final note = text.trim();
  final mentions = RegExp(
    r'\b(hari ini|besok|lusa|\d{4}-\d{2}-\d{2})\b',
    caseSensitive: false,
  ).allMatches(note).map((match) => match[0]!.toLowerCase()).toSet();
  final mention = mentions.length == 1 ? mentions.single : null;
  final offset = switch (mention) {
    'hari ini' => 0,
    'besok' => 1,
    'lusa' => 2,
    _ => null,
  };
  final date = offset == null
      ? umaDate(mention)
      : dateText(DateTime(today.year, today.month, today.day + offset));
  return {'note': note, 'date': date};
}

class UmaRecording {
  final _recorder = AudioRecorder();
  final _pcm = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _audio;
  Future<void>? _completed;
  bool _capturing = false;

  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
    );
    _pcm.clear();
    _capturing = true;
    final closed = Completer<void>();
    _completed = closed.future;
    _audio = stream.listen(
      (chunk) {
        final remaining = 960000 - _pcm.length;
        if (remaining > 0) {
          _pcm.add(
            chunk.length <= remaining
                ? chunk
                : Uint8List.sublistView(chunk, 0, remaining),
          );
        }
      },
      onDone: closed.complete,
      onError: (Object _) {
        if (!closed.isCompleted) closed.complete();
      },
      cancelOnError: true,
    );
    return true;
  }

  Future<Uint8List?> stop() async {
    if (!_capturing) return null;
    _capturing = false;
    await _recorder.stop();
    await _completed?.timeout(
      const Duration(milliseconds: 450),
      onTimeout: () {},
    );
    await _audio?.cancel();
    final samples = _pcm.takeBytes();
    if (samples.length < 3200) return null;
    final wav = ByteData(44);
    void label(int offset, String value) {
      for (final (index, char) in value.codeUnits.indexed) {
        wav.setUint8(offset + index, char);
      }
    }

    label(0, 'RIFF');
    wav.setUint32(4, samples.length + 36, Endian.little);
    label(8, 'WAVE');
    label(12, 'fmt ');
    wav.setUint32(16, 16, Endian.little);
    wav.setUint16(20, 1, Endian.little);
    wav.setUint16(22, 1, Endian.little);
    wav.setUint32(24, 16000, Endian.little);
    wav.setUint32(28, 32000, Endian.little);
    wav.setUint16(32, 2, Endian.little);
    wav.setUint16(34, 16, Endian.little);
    label(36, 'data');
    wav.setUint32(40, samples.length, Endian.little);
    return Uint8List.fromList([...wav.buffer.asUint8List(), ...samples]);
  }

  Future<void> dispose() async {
    await _audio?.cancel();
    await _recorder.dispose();
  }
}

const agreementFields = {
  'amount': 'Upah',
  'title': 'Lingkup kerja',
  'date': 'Tanggal mulai',
  'hours': 'Jam kerja per hari',
  'break_minutes': 'Istirahat per hari',
  'rest_days': 'Hari libur per minggu',
  'thr': 'Rencana THR',
  'insurance': 'Rencana perlindungan',
};

Object? _term(Data entry, String field) =>
    entry[field] ?? umaData(entry['terms'])[field];

String _termLabel(String field, Object? value) {
  if (value == null) return 'Belum tercatat';
  return switch (field) {
    'amount' when value is num => umaMoney.format(value),
    'date' when umaDate(value) != null => umaDayLabel(value as String),
    'hours' => '$value jam',
    'break_minutes' => '$value menit',
    'rest_days' => '$value hari',
    'thr' ||
    'insurance' when value is bool => value ? 'Direncanakan' : 'Perlu dibahas',
    _ => '$value',
  };
}

class AgreementChange {
  const AgreementChange(this.key, this.label, this.before, this.after);
  final String key;
  final String label;
  final String before;
  final String after;
}

List<AgreementChange> compareAgreement(Data target, Data? baseline) {
  final before = umaData(baseline?['data']);
  final after = umaData(target['data']);
  return [
    for (final field in agreementFields.entries)
      if (_term(after, field.key) != _term(before, field.key))
        AgreementChange(
          field.key,
          field.value,
          _termLabel(field.key, _term(before, field.key)),
          _termLabel(field.key, _term(after, field.key)),
        ),
  ];
}

Data? agreementBaseline(Workspace w, Data target) {
  final status = target['status'] == 'pending' ? 'active' : 'superseded';
  final candidates =
      w.records('agreement').where((r) => r['status'] == status).toList()
        ..sort((a, b) {
          final byTime = (b['updated_at'] as String? ?? '').compareTo(
            a['updated_at'] as String? ?? '',
          );
          return byTime != 0
              ? byTime
              : (a['id'] as String).compareTo(b['id'] as String);
        });
  return candidates.firstOrNull;
}
