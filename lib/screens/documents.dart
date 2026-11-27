import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pdf;
import 'package:printing/printing.dart';

import '../core/workspace.dart';

Future<void> exportDocument(
  BuildContext context,
  Workspace workspace,
  Data entry, [
  List<Data> messages = const [],
]) async {
  try {
    final details = entry['data'] as Data;
    final title = entry['kind'] == 'agreement'
        ? 'Kesepakatan kerja'
        : 'Kronologi pembayaran';
    final lines = <String>[
      'Rumah tangga: ${workspace.data['name']}',
      'Referensi: ${entry['id']}',
      'Tanggal: ${details['date']}',
      'Lingkup / jenis: ${details['title']}',
      'Nominal: Rp${details['amount']}',
      if (details['deduction'] != null) ...[
        'Gaji sebelum potongan: Rp${details['gross']}',
        'Potongan kasbon disetujui: Rp${details['deduction']}',
        'Gaji bersih: Rp${details['amount']}',
      ],
      'Rincian: ${details['note']}',
      if (details['submitted_at'] != null)
        'Dikirim keluarga (UTC): ${details['submitted_at']}',
      if (details['agreed_at'] != null)
        'Disetujui pekerja (UTC): ${details['agreed_at']}',
      if (details['resolved_at'] != null)
        'Hasil disepakati (UTC): ${details['resolved_at']}',
      if (entry['updated_at'] != null)
        'Pembaruan terakhir (UTC): ${entry['updated_at']}',
      if (details['reason'] != null) 'Alasan diskusi: ${details['reason']}',
      for (final item in messages)
        '${item['created_at'] ?? ''} | ${item['data']['family'] == true ? 'Keluarga' : 'Pekerja'}: ${item['data']['note']}',
    ];
    final doc = pdf.Document(title: title);
    doc.addPage(
      pdf.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pdf.Header(level: 0, text: workspace.demo ? '$title - DEMO' : title),
          for (final line in lines) pdf.Paragraph(text: line),
          pdf.Paragraph(text: 'Rekaman pendukung musyawarah.'),
        ],
      ),
    );
    final bytes = await doc.save();
    final hash = await Sha256().hash(bytes);
    final code = hash.bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Sidik jari SHA-256 berkas ini'),
            const SizedBox(height: 8),
            SelectableText(code),
            const SizedBox(height: 8),
            const Text(
              'Simpan sidik jari secara terpisah untuk membandingkan berkas yang diterima.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await Printing.sharePdf(
                  bytes: Uint8List.fromList(bytes),
                  filename: entry['kind'] == 'agreement'
                      ? 'kesepakatan-seruma.pdf'
                      : 'kronologi-seruma.pdf',
                );
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Dokumen belum bisa dibagikan.'),
                    ),
                  );
                }
              }
            },
            child: const Text('Bagikan PDF'),
          ),
        ],
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dokumen belum bisa dibuat.')),
      );
    }
  }
}
