import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

int serviceMonths(DateTime start, DateTime end) {
  final count =
      (end.year - start.year) * 12 +
      end.month -
      start.month -
      (end.day < start.day ? 1 : 0);
  return count.clamp(0, 1200);
}

int proportionalThr(int wage, int months) =>
    (wage * months.clamp(0, 12) + 6) ~/ 12;

class RightsEstimate extends StatefulWidget {
  const RightsEstimate({super.key, required this.wage, required this.start});
  final int wage;
  final DateTime start;
  @override
  State<RightsEstimate> createState() => _RightsEstimateState();
}

class _RightsEstimateState extends State<RightsEstimate> {
  DateTime date = DateTime.now();
  final income = TextEditingController(text: '1000000');
  bool discount = false;
  @override
  void dispose() {
    income.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    );
    final months = serviceMonths(widget.start, date);
    final base = int.tryParse(income.text);
    final jkk = base == null || base < 1000000 || base > 1000000000
        ? null
        : (base / 100).round();
    return Scaffold(
      appBar: AppBar(title: const Text('Estimasi hak')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'THR keagamaan',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text('Upah bulanan dalam kesepakatan: ${money.format(widget.wage)}.'),
          OutlinedButton(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(2000),
                lastDate: DateTime(DateTime.now().year + 5),
              );
              if (picked != null && mounted) setState(() => date = picked);
            },
            child: Text(
              'Tanggal perhitungan · ${DateFormat('dd/MM/yyyy').format(date)}',
            ),
          ),
          Text('$months bulan penuh sejak mulai kerja'),
          Text(
            money.format(proportionalThr(widget.wage, months)),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const Text(
            'Simulasi proporsional: bulan kerja dibagi 12, paling banyak satu kali upah bulanan. Periksa besaran dan waktu pembayaran dalam kesepakatan.',
          ),
          const Divider(height: 36),
          Text(
            'Estimasi BPJS BPU',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const Text(
            'Gunakan dasar penghasilan kelas kepesertaan dari BPJS. Simulasi mencakup JKK dan JKM.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: income,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Dasar penghasilan kelas BPU (Rp)',
            ),
          ),
          CheckboxListTile(
            value: discount,
            onChanged: (v) => setState(() => discount = v ?? false),
            title: const Text(
              'BPJS mengonfirmasi keringanan 50% untuk periode ini',
            ),
          ),
          if (jkk != null) ...[
            Text('JKK standar: ${money.format(jkk)} · JKM standar: Rp6.800'),
            Text(
              '${money.format(((jkk + 6800) / (discount ? 2 : 1)).round())} per bulan',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ] else
            const Text('Masukkan dasar penghasilan yang valid.'),
          TextButton(
            onPressed: () async {
              try {
                if (!await launchUrl(
                  Uri.https(
                    'www.bpjsketenagakerjaan.go.id',
                    '/Bukan-Penerima-Upah.html',
                  ),
                  mode: LaunchMode.externalApplication,
                )) {
                  throw StateError('link');
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Situs BPJS belum bisa dibuka.'),
                    ),
                  );
                }
              }
            },
            child: const Text('Lihat ketentuan BPU di BPJS Ketenagakerjaan'),
          ),
        ],
      ),
    );
  }
}
