import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seruma/core/workspace.dart';
import 'package:seruma/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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
    await tester.tap(find.byTooltip('Menu demo'));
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
        await tester.tap(find.byTooltip('Menu demo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lihat sebagai pekerja'));
        await tester.pumpAndSettle();
      }
      for (var i = 0; i < (family ? 5 : 4); i++) {
        await tester.tap(find.byType(NavigationDestination).at(i));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    workspace.dispose();
  });
}
