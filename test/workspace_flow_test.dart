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
    await tester.scrollUntilVisible(find.text('Demo pekerja'), 200);
    await tester.tap(find.text('Demo pekerja'));
    await tester.pumpAndSettle();
    final task = find.text('Tandai selesai').first;
    await tester.ensureVisible(task);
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
}
