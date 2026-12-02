import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seruma/core/workspace.dart';
import 'package:seruma/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'panduan demo menuntun ke tugas dan kasbon bisa tanpa keterangan',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final workspace = Workspace(null, await SharedPreferences.getInstance());
      workspace.startDemo(true);
      await tester.pumpWidget(Seruma(workspace: workspace));

      Future<void> tap(String label) async {
        final target = find.text(label).first;
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap('Ikuti panduan demo');
      expect(find.textContaining('Ketuk tab Tugas'), findsOneWidget);
      await tester.tap(find.byType(NavigationDestination).at(1));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ketuk Tambah tugas'), findsOneWidget);
      await tap('Tambah tugas');
      await tap('Isi sendiri');
      expect(find.byType(ChoiceChip), findsNWidgets(6));
      expect(find.byIcon(Icons.wb_sunny_outlined), findsWidgets);
      expect(find.byIcon(Icons.nights_stay_outlined), findsWidgets);
      await tap('Batal');
      expect(find.textContaining('Ketuk tab Upah'), findsOneWidget);
      await tester.tap(find.byType(NavigationDestination).at(3));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ketuk Baca bukti transfer'), findsOneWidget);
      await tap('Lewati');
      await tap('Catat kasbon');
      final amount = find.byType(TextFormField).first;
      await tester.enterText(amount, '1000000');
      final editor = find.descendant(
        of: amount,
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(editor).controller.text, '1.000.000');
      await tap('Simpan');
      final saved = workspace.records('advance').single['data'];
      expect(saved['amount'], 1000000);
      expect(saved['note'], isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
      workspace.dispose();
    },
  );

  testWidgets('status tugas berubah saat demo berpindah peran', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final workspace = Workspace(null, await SharedPreferences.getInstance());
    await tester.pumpWidget(Seruma(workspace: workspace));
    await tester.ensureVisible(find.text('Coba Mode Demo'));
    await tester.tap(find.text('Coba Mode Demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk sebagai Pekerja'));
    await tester.pumpAndSettle();
    final task = find.byTooltip('Tandai selesai').first;
    await Scrollable.ensureVisible(tester.element(task), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(task);
    await tester.pumpAndSettle();
    expect(
      workspace.records('task').where((row) => row['status'] == 'done'),
      hasLength(1),
    );
    final menu = find.byTooltip('Menu demo');
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat sebagai keluarga'));
    await tester.pumpAndSettle();
    expect(find.text('1 dari 3 selesai'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    workspace.dispose();
  });
  testWidgets('semua tab keluarga dan pekerja terbuka di layar 390 dp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final workspace = Workspace(null, await SharedPreferences.getInstance());
    await tester.pumpWidget(Seruma(workspace: workspace));
    await tester.ensureVisible(find.text('Coba Mode Demo'));
    await tester.tap(find.text('Coba Mode Demo'));
    await tester.pumpAndSettle();
    final demo = find.text('Masuk sebagai Keluarga');
    await tester.ensureVisible(demo);
    await tester.tap(demo);
    await tester.pumpAndSettle();
    for (final family in [true, false]) {
      if (!family) {
        final swap = find.text('Ganti peran');
        await Scrollable.ensureVisible(tester.element(swap), alignment: 0.5);
        await tester.pumpAndSettle();
        await tester.tap(swap);
        await tester.pumpAndSettle();
      }
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byType(NavigationDestination).at(i));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    workspace.dispose();
  });
  testWidgets('profil pekerja bisa ganti peran dan keluar dari demo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final workspace = Workspace(null, await SharedPreferences.getInstance());
    workspace.startDemo(false);
    await tester.pumpWidget(Seruma(workspace: workspace));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(NavigationDestination).at(4));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Sari'), findsOneWidget);
    expect(find.text('Rumah Bu Rina'), findsOneWidget);
    final change = find.text('Ganti peran');
    await tester.ensureVisible(change);
    await tester.pumpAndSettle();
    await tester.tap(change);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(workspace.family, isTrue);
    workspace.startDemo(false);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).at(4));
    await tester.pumpAndSettle();
    final exit = find.text('Keluar dari demo');
    await tester.ensureVisible(exit);
    await tester.pumpAndSettle();
    await tester.tap(exit);
    await tester.pumpAndSettle();
    expect(workspace.demo, isFalse);
    expect(find.text('Coba Mode Demo'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    workspace.dispose();
  });
  testWidgets('keluarga bisa mengubah dan membatalkan tugas di ponsel', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final workspace = Workspace(null, await SharedPreferences.getInstance());
    workspace.startDemo(true);

    Future<void> tap(String label) async {
      final target = find.text(label).first;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(Seruma(workspace: workspace));
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    await tap('Ubah tugas');
    final input = find.byType(TextFormField).first;
    final originalName = tester.widget<TextFormField>(input).initialValue;
    expect(originalName, isNotEmpty);
    await tester.enterText(input, 'Tugas hasil revisi');
    await tap('Simpan');
    final updated = workspace
        .records('task')
        .singleWhere((row) => row['data']['title'] == 'Tugas hasil revisi');
    await tap('Batalkan tugas');
    await tap('Lanjut');
    expect(updated['status'], 'cancelled');
    expect(find.text('Tugas hasil revisi'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    workspace.dispose();
  });
  testWidgets(
    'pembayaran yang diperselisihkan selesai setelah dua persetujuan',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final workspace = Workspace(null, await SharedPreferences.getInstance());

      Future<void> tap(String label) async {
        final target = find.text(label).first;
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(Seruma(workspace: workspace));
      await tap('Coba Mode Demo');
      await tap('Masuk sebagai Keluarga');
      await tap('Upah');
      await tap('Catat pembayaran');
      await tester.enterText(find.byType(TextFormField).at(0), '1900000');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Transfer percobaan',
      );
      await tap('Simpan');
      final payment = workspace.records('payment').first;
      expect(payment['data']['amount'], 1900000);
      expect(payment['status'], 'recorded');

      await tester.tap(find.byTooltip('Menu demo'));
      await tester.pumpAndSettle();
      await tap('Lihat sebagai pekerja');
      await tap('Upah & Hak');
      await tap('Belum sesuai');
      await tap('Simpan');
      expect(payment['status'], 'discussion');
      expect(
        find.text('Hari ke-1 sejak permintaan pembahasan.'),
        findsOneWidget,
      );
      await tap('Tulis pesan');
      await tester.enterText(
        find.byType(TextFormField),
        'Sudah diperiksa bersama.',
      );
      await tap('Simpan');
      await tap('Setuju dengan hasil');
      expect(payment['status'], 'discussion');

      final menu = find.byTooltip('Menu demo');
      await tester.ensureVisible(menu);
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tap('Lihat sebagai keluarga');
      await tap('Upah');
      await tap('Setuju dengan hasil');
      expect(payment['status'], 'resolved');
      expect(find.text('Hasil disepakati'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      workspace.dispose();
    },
  );
  testWidgets(
    'catatanku demo bisa dibuka dan terisolasi dari sesi sebelumnya',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final workspace = Workspace(null, await SharedPreferences.getInstance());
      workspace.startDemo(false);
      await tester.pumpWidget(Seruma(workspace: workspace));
      await tester.tap(find.text('Catatanku'));
      await tester.pumpAndSettle();
      expect(find.text('PIN enam angka'), findsOneWidget);
      expect(find.text('Buka atau buat Catatanku'), findsOneWidget);
      workspace.demoNotes = 'rekaman terenkripsi uji';
      workspace.startDemo(true);
      await tester.pumpAndSettle();
      expect(find.text('PIN enam angka'), findsNothing);
      expect(workspace.demoNotes, isNotNull);
      workspace.stopDemo();
      await tester.pumpAndSettle();
      expect(workspace.demoNotes, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      workspace.dispose();
    },
  );
  testWidgets(
    'profil demo menampilkan ringkasan, privasi, dan aksi ganti peran',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final workspace = Workspace(null, await SharedPreferences.getInstance());
      workspace.startDemo(true);
      await tester.pumpWidget(Seruma(workspace: workspace));
      await tester.tap(find.byType(NavigationDestination).last);
      await tester.pumpAndSettle();
      expect(find.text('Bu Rina'), findsOneWidget);
      expect(find.text('v1'), findsOneWidget);
      expect(find.text('Sari'), findsOneWidget);

      await Scrollable.ensureVisible(
        tester.element(find.text('Privasi & data')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Privasi & data'));
      await tester.pumpAndSettle();
      expect(find.text('Data rumah tangga'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await Scrollable.ensureVisible(
        tester.element(find.text('Ganti peran')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ganti peran'));
      await tester.pumpAndSettle();
      expect(workspace.family, isFalse);
      expect(find.text('Halo, Sari'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      workspace.dispose();
    },
  );
}
