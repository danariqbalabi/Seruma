import 'package:flutter/material.dart';
import 'package:seruma/core/design.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seruma/main.dart';

void main() {
  testWidgets('menampilkan halaman awal seruma', (tester) async {
    await tester.pumpWidget(const Seruma());
    expect(find.text('Seruma'), findsOneWidget);
    await tester.tap(find.byTooltip('Sapa Uma'));
    await tester.pumpAndSettle();
    expect(find.text('Halo, aku Uma!'), findsOneWidget);
  });
  testWidgets('preview mengikuti ukuran ponsel dan membatasi jendela desktop', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const marker = ValueKey('viewport');
    for (final screen in [
      const Size(1280, 960),
      const Size(1280, 720),
      const Size(360, 700),
    ]) {
      tester.view.physicalSize = screen;
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => MobilePreview(child: child!),
          home: const Scaffold(key: marker),
        ),
      );
      final expected = screen.width <= 430
          ? screen
          : Size(390, (screen.height - 32).clamp(0.0, 844.0));
      expect(tester.getSize(find.byKey(marker)), expected);
      expect(MediaQuery.sizeOf(tester.element(find.byKey(marker))), expected);
    }
  });
}
