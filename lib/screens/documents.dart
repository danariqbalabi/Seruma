import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pdf;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/workspace.dart';

Future<void> exportDocument(
  BuildContext context,
  Workspace workspace,
  Data entry, [
  List<Data> messages = const [],
  bool neighborhoodReport = false,
]) async {
  try {
    String? registration;
    String? issuedAt;
    var name = workspace.data['name'];
    if (!workspace.demo) {
      final issued = await workspace.client!.rpc(
        'seruma_document',
        params: {'entry': entry['id']},
      );
      final snapshot = issued['snapshot'] as Data;
      entry = snapshot['entry'] as Data;
      name = snapshot['name'];
      messages = (snapshot['messages'] as List).cast<Data>();
      registration = issued['code'] as String;
      issuedAt = snapshot['generated_at'] as String;
    }
    final details = entry['data'] as Data;
    final title = entry['kind'] == 'agreement'
        ? 'Kesepakatan kerja'
        : 'Kronologi pembayaran';
    final lines = <String>[
      'Rumah tangga: $name',
      'Referensi: ${entry['id']}',
      'Tanggal: ${details['date']}',
      'Lingkup / jenis: ${details['title']}',
      'Nominal: Rp${details['amount']}',
      if (details['deduction'] != null) ...[
        'Gaji sebelum potongan: Rp${details['gross']}',
        'Potongan kasbon disetujui: Rp${details['deduction']}',
        'Gaji bersih: Rp${details['amount']}',
      ],
      if (details['corrects_id'] != null)
        'Pembayaran asal: ${details['corrects_id']}',
      if (issuedAt != null) ...[
        'Dokumen diterbitkan (UTC): $issuedAt',
        'Waktu WIB: ${DateTime.parse(issuedAt).toUtc().add(const Duration(hours: 7)).toIso8601String().substring(0, 19).replaceFirst('T', ' ')}',
      ],
      'Status: ${entry['status']}',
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
        footer: registration == null
            ? null
            : (_) => pdf.Text(
                'SHA-256 rekaman: $registration',
                style: const pdf.TextStyle(fontSize: 8),
              ),
        build: (_) => [
          pdf.Header(level: 0, text: workspace.demo ? '$title - DEMO' : title),
          for (final line in lines) pdf.Paragraph(text: line),
          if (registration != null)
            pdf.BarcodeWidget(
              barcode: pdf.Barcode.qrCode(),
              data: registration,
              width: 72,
              height: 72,
            ),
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
        title: Text(neighborhoodReport ? 'Lapor ke RT/RW' : title),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (neighborhoodReport)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Bagikan PDF kesepakatan, lalu pilih kontak pengurus di WhatsApp dan lampirkan PDF sebelum mengirim.',
                ),
              ),
            if (registration != null) ...[
              const Text('Kode verifikasi rekaman Seruma'),
              SelectableText(registration),
            ],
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
          if (registration != null && neighborhoodReport)
            TextButton(
              child: const Text('Buka WhatsApp'),
              onPressed: () async {
                final text =
                    'Yth. Bapak/Ibu pengurus RT/RW, kami dari $name ingin menyampaikan $title. PDF akan kami lampirkan terpisah. Kode rekaman Seruma: $registration. Terima kasih.';
                try {
                  if (await launchUrl(
                    Uri.https('wa.me', '/', {'text': text}),
                    mode: LaunchMode.externalApplication,
                  )) {
                    return;
                  }
                } catch (_) {}
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text('WhatsApp belum bisa dibuka.'),
                    ),
                  );
                }
              },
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
