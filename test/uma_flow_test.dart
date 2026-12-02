import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seruma/core/uma.dart';
import 'package:seruma/core/workspace.dart';
import 'package:seruma/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'perbandingan perjanjian memakai data asli dan menangani kolom lama',
    () {
      final changes = compareAgreement(
        {
          'data': {
            'amount': 1700000,
            'terms': {'hours': 7, 'rest_days': 2},
          },
        },
        {
          'data': {
            'amount': 1600000,
            'terms': {'rest_days': 1},
          },
        },
      );
      expect(changes.map((change) => change.key), [
        'amount',
        'hours',
        'rest_days',
      ]);
      expect(
        changes.singleWhere((change) => change.key == 'hours').before,
        'Belum tercatat',
      );
      expect(
        changes.singleWhere((change) => change.key == 'rest_days').after,
        '2 hari',
      );
    },
  );

  Future<Workspace> start(WidgetTester tester, {required bool family}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final workspace = Workspace(null, await SharedPreferences.getInstance());
    workspace.startDemo(family);
    await tester.pumpWidget(Seruma(workspace: workspace));
    await tester.pumpAndSettle();
    return workspace;
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).first;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> end(WidgetTester tester, Workspace workspace) async {
    await tester.pumpWidget(const SizedBox.shrink());
    workspace.dispose();
  }

  testWidgets('izin Uma ditinjau pekerja sebelum dikirim ke keluarga', (
    tester,
  ) async {
    final w = await start(tester, family: false);
    await tap(tester, 'Bicara ke Uma');
    await tap(tester, 'Coba contoh demo');
    expect(w.records('leave'), isEmpty);
    await tap(tester, 'Kirim pengajuan');
    final leave = w.records('leave').single;
    expect(leave['status'], 'pending');
    expect(leave['data']['proposed_date'], isNotNull);
    w.startDemo(true);
    await tester.pumpAndSettle();
    expect(find.text('Tawarkan tanggal ini'), findsOneWidget);
    await end(tester, w);
  });

  testWidgets('demo membuat draf izin dari teks pekerja sendiri', (
    tester,
  ) async {
    final w = await start(tester, family: false);
    await tap(tester, 'Bicara ke Uma');
    final editor = find.byType(TextField).first;
    await tester.ensureVisible(editor);
    const typed = 'Besok saya izin menemani ibu ke dokter.';
    await tester.enterText(editor, typed);
    await tap(tester, 'Proses dengan Uma');
    expect(w.records('leave'), isEmpty);
    expect(find.text(typed), findsOneWidget);
    await tap(tester, 'Kirim pengajuan');
    final leave = w.records('leave').single;
    final now = DateTime.now();
    expect(
      leave['data']['date'],
      dateText(DateTime(now.year, now.month, now.day + 1)),
    );
    expect(leave['data']['note'], typed);
    expect(leave['data']['proposed_date'], isNull);
    await end(tester, w);
  });

  test('demo membiarkan tanggal kosong ketika tanggal belum jelas', () {
    final today = DateTime(2026, 12, 31);
    expect(
      umaDemoLeave('Besok saya izin.', today: today)['date'],
      '2027-01-01',
    );
    expect(umaDemoLeave('Izin besok atau lusa.', today: today)['date'], isNull);
    expect(
      umaDemoLeave('Saya mau izin periksa.', today: today)['date'],
      isNull,
    );
  });

  testWidgets('bukti transfer dengan dua nominal menunggu pilihan dan simpan', (
    tester,
  ) async {
    final w = await start(tester, family: true);
    await tester.tap(find.byType(NavigationDestination).at(3));
    await tester.pumpAndSettle();
    await tap(tester, 'Baca bukti transfer');
    await tap(tester, 'Coba contoh demo');
    expect(w.records('payment'), hasLength(1));
    await tap(tester, umaMoney.format(1750000));
    final note = find.byType(TextFormField).last;
    await tester.ensureVisible(note);
    await tester.enterText(note, 'Transfer uji');
    await tap(tester, 'Simpan pembayaran');
    expect(w.records('payment').first['data']['amount'], 1750000);
    expect(w.records('payment').first['status'], 'recorded');
    await end(tester, w);
  });

  testWidgets('kutipan chat memberi dua kartu dan simpan menghormati pilihan', (
    tester,
  ) async {
    final w = await start(tester, family: true);
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    await tap(tester, 'Tambah tugas');
    await tap(tester, 'Tempel chat jadi jadwal');
    await tap(tester, 'Coba contoh demo');
    expect(w.records('task'), hasLength(3));
    final first = find.byType(Checkbox).first;
    await tester.ensureVisible(first);
    await tester.tap(first);
    await tester.pumpAndSettle();
    await tap(tester, 'Simpan tugas terpilih');
    expect(w.records('task'), hasLength(4));
    expect(w.records('task').first['data']['title'], 'Angkat jemuran');
    await end(tester, w);
  });

  testWidgets(
    'penjelasan perjanjian menampilkan angka asli pada layar ponsel',
    (tester) async {
      final w = await start(tester, family: true);
      await tester.tap(find.byType(NavigationDestination).at(2));
      await tester.pumpAndSettle();
      await tap(tester, 'Lihat perubahan');
      expect(find.text('Ringkasan perjanjian pertama.'), findsOneWidget);
      await tap(tester, 'Proses dengan Uma');
      expect(find.text('Sorotan Uma'), findsOneWidget);
      expect(find.textContaining(umaMoney.format(1700000)), findsWidgets);
      final listen = find.text('Dengarkan ringkasan');
      await tester.scrollUntilVisible(listen, 140);
      expect(listen, findsOneWidget);
      await end(tester, w);
    },
  );
}
