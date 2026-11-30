import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef Data = Map<String, dynamic>;

String dateText(DateTime date) => date.toIso8601String().substring(0, 10);
String requestId() {
  final random = Random.secure();
  final hex = List.generate(
    32,
    (_) => random.nextInt(16).toRadixString(16),
  ).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-4${hex.substring(13, 16)}-8${hex.substring(17, 20)}-${hex.substring(20)}';
}

const presets = <String, List<String>>{
  'Rumah tangga umum': [
    'Rapikan ruang bersama',
    'Siapkan makan siang',
    'Cuci peralatan makan',
  ],
  'Ada balita': [
    'Rapikan area bermain',
    'Siapkan makan siang',
    'Cuci perlengkapan makan',
  ],
  'Rawat lansia': [
    'Rapikan ruang istirahat',
    'Siapkan makan siang',
    'Rapikan peralatan harian',
  ],
  'Pulang-pergi harian': [
    'Bersihkan ruang bersama',
    'Cuci peralatan makan',
    'Rapikan perlengkapan kerja',
  ],
};

class Workspace extends ChangeNotifier {
  Workspace(this.client, this.prefs);

  final SupabaseClient? client;
  final SharedPreferences prefs;
  final _secureStorage = const FlutterSecureStorage();
  final Map<String, Uint8List> demoProofs = {};
  String? demoNotes;
  Data data = {};
  bool demo = false;
  bool busy = false;
  bool cached = false;
  String? error;
  String? _owner;
  int _generation = 0;
  bool get family => data['family'] == true;
  bool get ended => data['ended'] == true;
  String? get owner => client?.auth.currentUser?.id;
  String? get _cacheKey => _owner == null ? null : 'outbox:$_owner';

  List<Data> get _outbox {
    final key = _cacheKey;
    if (key == null) return [];
    return (jsonDecode(prefs.getString(key) ?? '[]') as List).cast<Data>();
  }

  List<Data> get entries => (data['entries'] as List? ?? []).cast<Data>();
  List<Data> records(String kind) =>
      entries.where((row) => row['kind'] == kind).toList();
  bool queued(String id) => !demo && _outbox.any((row) => row['id'] == id);

  Future<void> attach() async {
    if (demo || _owner == owner) return;
    _generation++;
    _owner = owner;
    data = {};
    error = null;
    cached = false;
    busy = false;
    notifyListeners();
    final user = _owner;
    final generation = _generation;
    if (user == null) return;
    try {
      final raw = await _secureStorage.read(key: 'workspace-v1:$user');
      if (_generation != generation) return;
      if (raw != null) {
        data = (jsonDecode(raw) as Map).cast<String, dynamic>();
        cached = true;
        notifyListeners();
      }
    } catch (_) {
      // The online workspace remains available if storage cannot be opened.
    }
    if (_generation == generation) await refresh();
  }

  void startDemo(bool asFamily) {
    _generation++;
    if (!demo) {
      data = {
        'id': 'demo',
        'name': 'Rumah Bu Rina',
        'paired': true,
        'entries': [
          for (final (title, slot) in [
            ('Siram tanaman', 'Pagi'),
            ('Siapkan makan siang', 'Siang'),
            ('Rapikan ruang tamu', 'Sore'),
          ])
            {
              'id': requestId(),
              'kind': 'task',
              'status': 'todo',
              'data': {
                'title': title,
                'slot': slot,
                'date': dateText(DateTime.now()),
              },
            },
          {
            'id': requestId(),
            'kind': 'agreement',
            'status': 'active',
            'data': {
              'title': 'Perawatan rumah',
              'amount': 1700000,
              'note': 'Menyiapkan makan dan merawat rumah. Istirahat 60 menit per hari.',
              'date': dateText(DateTime(DateTime.now().year - 1, 1, 1)),
              'terms': {'hours': 8, 'break_minutes': 60, 'rest_days': 1},
            },
          },
          {
            'id': requestId(),
            'kind': 'payment',
            'status': 'recorded',
            'data': {
              'title': 'Gaji',
              'amount': 1700000,
              'note': 'Transfer bank',
              'date': dateText(DateTime.now()),
            },
          },
        ],
      };
    }
    demo = true;
    busy = false;
    cached = false;
    error = null;
    data['family'] = asFamily;
    notifyListeners();
  }

  void stopDemo() {
    if (!demo) return;
    demoProofs.clear();
    demoNotes = null;
    demo = false;
    _owner = null;
    data = {};
    unawaited(attach());
    notifyListeners();
  }

  String _message(Object e) {
    if (e is PostgrestException && e.code == 'P0001') return e.message;
    if (e is AuthException) return 'Sesi berakhir. Silakan masuk kembali.';
    return 'Belum bisa terhubung. Periksa internet lalu coba lagi.';
  }

  Future<void> _cacheWorkspace() async {
    final user = _owner;
    if (user == null) return;
    try {
      final key = 'workspace-v1:$user';
      if (data['id'] == null || family || ended) {
        await _secureStorage.delete(key: key);
        return;
      }
      final cache = {
        'id': data['id'],
        'name': data['name'],
        'family': false,
        'paired': true,
        'entries': entries
            .where(
              (row) =>
                  row['kind'] == 'task' ||
                  (row['kind'] == 'agreement' && row['status'] == 'active'),
            )
            .map((row) {
              final details = Map<String, dynamic>.of(row['data'] as Data)
                ..remove('birth');
              return {...row, 'data': details};
            })
            .toList(),
      };
      await _secureStorage.write(key: key, value: jsonEncode(cache));
    } catch (_) {
      // Failing to cache never changes the result of a server action.
    }
  }

  Future<void> refresh() async {
    if (demo || busy || client == null || _owner == null) return;
    final generation = _generation;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final result = await client!
          .rpc('seruma_snapshot')
          .timeout(const Duration(seconds: 12));
      if (_generation != generation) return;
      data = Map<String, dynamic>.from(result as Map);
      cached = false;
      final pending = _outbox;
      for (final item in pending) {
        try {
          await client!
              .rpc('seruma_action', params: {'action': 'done', 'payload': item})
              .timeout(const Duration(seconds: 12));
        } on PostgrestException catch (e) {
          if (e.code != 'P0001') rethrow;
          if (_generation != generation) return;
          error =
              'Salah satu tugas luring tidak bisa disinkronkan: ${e.message}';
        }
        if (_generation != generation) return;
        final remaining = _outbox
            .where((row) => row['id'] != item['id'])
            .toList();
        await prefs.setString(_cacheKey!, jsonEncode(remaining));
      }
      if (_generation != generation) return;
      if (pending.isNotEmpty) {
        final updated = await client!
            .rpc('seruma_snapshot')
            .timeout(const Duration(seconds: 12));
        if (_generation != generation) return;
        data = Map<String, dynamic>.from(updated as Map);
      }
      await _cacheWorkspace();
    } catch (e) {
      if (_generation == generation) {
        error = _message(e);
        cached = data.isNotEmpty;
      }
    } finally {
      if (_generation == generation) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> act(String action, [Data payload = const {}]) async {
    if (busy) return false;
    error = null;
    final args = {...payload, 'request': payload['request'] ?? requestId()};
    if (demo) {
      _local(action, args);
      notifyListeners();
      return true;
    }
    if (client == null || _owner == null) return false;
    final generation = _generation;
    busy = true;
    notifyListeners();
    try {
      final series =
          action == 'task' &&
          args['repeat'] != null &&
          args['repeat'] != 'Sekali';
      final procedure = switch (action) {
        'task' when series => 'seruma_task_series',
        'preset' => 'seruma_preset',
        'task_batch' => 'seruma_task_batch',
        'leave' when args['proposed_date'] != null => 'seruma_leave_proposal',
        _ => 'seruma_action',
      };
      final raw = await client!
          .rpc(
            procedure,
            params: {
              if (procedure == 'seruma_action') 'action': action,
              'payload': args,
            },
          )
          .timeout(const Duration(seconds: 12));
      if (_generation != generation) return false;
      final result = Map<String, dynamic>.from(raw as Map);
      if (result['error'] case final String message) {
        error = message;
        return false;
      }
      data = result;
      cached = false;
      await _cacheWorkspace();
      return true;
    } catch (e) {
      if (_generation != generation) return false;
      if (action == 'done' && e is! PostgrestException && e is! AuthException) {
        final pending = _outbox;
        if (!pending.any((row) => row['id'] == args['id'])) pending.add(args);
        final saved = await prefs.setString(_cacheKey!, jsonEncode(pending));
        if (saved) {
          cached = true;
          return true;
        }
      }
      error = _message(e);
      return false;
    } finally {
      if (_generation == generation) {
        busy = false;
        notifyListeners();
      }
    }
  }

  void _local(String action, Data args) {
    if (action == 'task_batch') {
      for (final task in (args['tasks'] as List).cast<Data>().reversed) {
        _local('task', task);
      }
      return;
    }
    if (action == 'task' &&
        args['repeat'] != null &&
        args['repeat'] != 'Sekali') {
      final daily = args['repeat'] == 'Harian selama 7 hari';
      final first = DateTime.parse(args['date'] as String);
      for (var i = 0; i < (daily ? 7 : 4); i++) {
        final occurrence = {
          ...args,
          'date': dateText(
            DateTime(first.year, first.month, first.day + i * (daily ? 1 : 7)),
          ),
        };
        occurrence.remove('repeat');
        _local('task', occurrence);
      }
      return;
    }
    if (action == 'preset') {
      data['task_preset'] = args['preset'];
      final tasks = presets[args['preset']]!;
      for (final (index, title) in tasks.indexed) {
        final slot = ['Pagi', 'Siang', 'Sore'][index];
        if (!records('task').any(
          (row) =>
              row['data']['title'] == title &&
              row['data']['date'] == args['date'] &&
              row['data']['slot'] == slot,
        )) {
          _local('task', {'title': title, 'date': args['date'], 'slot': slot});
        }
      }
      return;
    }
    final rows = entries;
    final now = DateTime.now().toUtc().toIso8601String();
    final row = rows.where((entry) => entry['id'] == args['id']).firstOrNull;
    final values = {...args}..remove('request');
    if (action == 'edit_task' && row?['status'] == 'todo') {
      row!['data'] = <String, dynamic>{
        ...row['data'] as Data,
        'title': args['title'],
        'date': args['date'],
        'slot': args['slot'],
      };
      row['updated_at'] = now;
      return;
    }
    if (action == 'cancel_task' && row?['status'] == 'todo') {
      row!['status'] = 'cancelled';
      row['updated_at'] = now;
      return;
    }
    if ([
      'task',
      'leave',
      'advance',
      'agreement',
      'payment',
      'message',
    ].contains(action)) {
      final status = {
        'task': 'todo',
        'leave': 'pending',
        'advance': 'pending',
        'agreement': 'draft',
        'payment': 'recorded',
        'message': 'sent',
      }[action];
      if (action == 'payment' && args['advance_id'] != null) {
        final advance = rows.firstWhere((r) => r['id'] == args['advance_id']);
        final deduction = advance['data']['amount'] as int;
        values.addAll({
          'gross': args['amount'],
          'deduction': deduction,
          'amount': (args['amount'] as int) - deduction,
        });
        advance['status'] = 'applied';
      }
      if (action == 'message' && row != null) {
        values.addAll({'payment': row['id'], 'family': family});
        (row['data'] as Data)
          ..remove('family_agreed')
          ..remove('worker_agreed');
      }
      final id = requestId();
      final attachment = values.remove('proof_base64') as String?;
      if (attachment != null) demoProofs[id] = base64Decode(attachment);
      data['entries'] = [
        {
          'id': id,
          'kind': action,
          'status': status,
          'created_at': now,
          'updated_at': now,
          'data': values,
        },
        ...rows,
      ];
    } else if (row != null) {
      final details = row['data'] as Data;
      final status = {
        'done': 'done',
        'approve_leave': 'approved',
        'accept_advance': 'approved',
        'decline_advance': 'declined',
        'offer_date': 'offered',
        'accept_date': 'approved',
        'decline_date': 'pending',
        'decline_leave': 'declined',
        'submit_agreement': 'pending',
        'accept_agreement': 'active',
        'revise_agreement': 'revised',
        'confirm_payment': 'confirmed',
        'dispute_payment': 'discussion',
      }[action];
      if (action == 'offer_date') details['offer_date'] = args['date'];
      if (action == 'accept_date') {
        details.addAll({
          'original_date': details['date'],
          'date': details['offer_date'],
        });
      }
      if (action == 'decline_date') details.remove('offer_date');
      if (status != null) row['status'] = status;
      row['updated_at'] = now;
      if (action == 'accept_agreement' || action == 'submit_agreement') {
        final previous = action == 'accept_agreement' ? 'active' : 'pending';
        for (final other in rows.where(
          (other) =>
              other != row &&
              other['kind'] == 'agreement' &&
              other['status'] == previous,
        )) {
          other['status'] = previous == 'active' ? 'superseded' : 'revised';
        }
      }
      if (action == 'dispute_payment') {
        details.addAll({'reason': values['note'], 'discussion_at': now});
      }
      if (action == 'resolve') {
        details[family ? 'family_agreed' : 'worker_agreed'] = true;
        if (details['family_agreed'] == true &&
            details['worker_agreed'] == true) {
          row['status'] = 'resolved';
        }
      }
    }
  }
}
