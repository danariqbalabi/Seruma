import 'package:flutter_test/flutter_test.dart';
import 'package:seruma/main.dart';

void main() {
  testWidgets('menampilkan halaman awal seruma', (tester) async {
    await tester.pumpWidget(const Seruma());
    expect(find.text('seruma.'), findsOneWidget);
  });
}
