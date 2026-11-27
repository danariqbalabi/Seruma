import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:seruma/screens/proofs.dart';
import 'package:seruma/screens/rights.dart';

void main() {
  test('THR mengikuti bulan penuh dan dibatasi satu kali upah', () {
    final start = DateTime(2025, 12, 15);
    expect(serviceMonths(start, DateTime(2026, 6, 14)), 5);
    expect(serviceMonths(start, DateTime(2026, 6, 15)), 6);
    expect(proportionalThr(1800000, 6), 900000);
    expect(proportionalThr(1800000, 15), 1800000);
    expect(serviceMonths(start, DateTime(2025, 11, 1)), 0);
  });

  test('foto bukti menjadi jpeg di bawah batas unggah', () {
    final image = img.Image(width: 1200, height: 480);
    final bytes = compressProof(img.encodePng(image));
    expect(bytes.length, lessThan(300000));
    expect(img.decodeJpg(bytes)?.width, 960);
    expect(() => compressProof(Uint8List(0)), throwsFormatException);
  });
}
