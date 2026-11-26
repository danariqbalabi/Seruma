import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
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

class Workspace extends ChangeNotifier {
  Workspace(this.client, this.prefs);

  final SupabaseClient? client;
  final SharedPreferences prefs;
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
    if (_owner != null) await refresh();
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
      for (final item in _outbox) {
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
      final updated = await client!
          .rpc('seruma_snapshot')
          .timeout(const Duration(seconds: 12));
      if (_generation == generation) {
        data = Map<String, dynamic>.from(updated as Map);
      }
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
    final args = {...payload, 'request': requestId()};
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
      final raw = await client!
          .rpc('seruma_action', params: {'action': action, 'payload': args})
          .timeout(const Duration(seconds: 12));
      if (_generation != generation) return false;
      final result = Map<String, dynamic>.from(raw as Map);
      if (result['error'] case final String message) {
        error = message;
        return false;
      }
      data = result;
      cached = false;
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
    final rows = entries;
    final now = DateTime.now().toUtc().toIso8601String();
    final row = rows.where((entry) => entry['id'] == args['id']).firstOrNull;
    final values = {...args}..remove('request');
    if (['task', 'leave', 'agreement', 'payment', 'message'].contains(action)) {
      final status = {
        'task': 'todo',
        'leave': 'pending',
        'agreement': 'draft',
        'payment': 'recorded',
        'message': 'sent',
      }[action];
      if (action == 'message' && row != null) {
        values.addAll({'payment': row['id'], 'family': family});
        (row['data'] as Data)
          ..remove('family_agreed')
          ..remove('worker_agreed');
      }
      data['entries'] = [
        {
          'id': requestId(),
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
        'decline_leave': 'declined',
        'submit_agreement': 'pending',
        'accept_agreement': 'active',
        'revise_agreement': 'revised',
        'confirm_payment': 'confirmed',
        'dispute_payment': 'discussion',
      }[action];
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
