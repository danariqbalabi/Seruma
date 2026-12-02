import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/design.dart';
import '../core/rupiah.dart';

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
  final income = TextEditingController(text: '1.000.000');
  bool discount = false;

  @override
  void dispose() {
    income.dispose();
    super.dispose();
  }

  Widget estimateCard({
    required IconData icon,
    required String title,
    required String result,
    required List<Widget> controls,
    required String detailTitle,
    required List<Widget> details,
  }) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: blueWash,
                      foregroundColor: brand,
                      child: Icon(icon, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(title, style: theme.textTheme.titleMedium),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  result,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                ...controls,
              ],
            ),
          ),
          ExpansionTile(
            title: Text(detailTitle),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: details,
          ),
        ],
      ),
    );
  }

  Future<void> openBpjs() async {
    try {
      if (await launchUrl(
        Uri.https('www.bpjsketenagakerjaan.go.id', '/Bukan-Penerima-Upah.html'),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // The browser may be unavailable on this device.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Situs BPJS belum bisa dibuka.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    );
    final months = serviceMonths(widget.start, date);
    final base = parseRupiah(income.text);
    final jkk = base == null || base < 1000000 || base > 1000000000
        ? null
        : (base / 100).round();
    const jkm = 6800;
    final total = jkk == null
        ? null
        : ((jkk + jkm) / (discount ? 2 : 1)).round();

    return Scaffold(
      appBar: AppBar(title: const Text('Estimasi hak')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          estimateCard(
            icon: Icons.payments_outlined,
            title: 'THR keagamaan',
            result: money.format(proportionalThr(widget.wage, months)),
            controls: [
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(DateTime.now().year + 5),
                  );
                  if (picked != null && mounted) {
                    setState(() => date = picked);
                  }
                },
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(DateFormat('dd/MM/yyyy').format(date)),
              ),
            ],
            detailTitle: 'Rincian perhitungan THR',
            details: [
              Text('Upah bulanan ${money.format(widget.wage)}'),
              Text('$months bulan penuh sejak mulai kerja'),
              const SizedBox(height: 8),
              const Text(
                'Simulasi memakai jumlah bulan kerja dibagi 12, lalu dikali upah bulanan. Hasil maksimal satu kali upah bulanan. Periksa besaran dan waktu pembayaran dalam kesepakatan.',
              ),
            ],
          ),
          const SizedBox(height: 16),
          estimateCard(
            icon: Icons.health_and_safety_outlined,
            title: 'Estimasi BPJS BPU',
            result: total == null ? '—' : '${money.format(total)} / bulan',
            controls: [
              TextField(
                controller: income,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Dasar penghasilan BPU (Rp)',
                  errorText: base != null && jkk == null
                      ? 'Isi antara Rp1.000.000 dan Rp1.000.000.000'
                      : null,
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: discount,
                onChanged: (value) => setState(() => discount = value ?? false),
                title: const Text('BPJS mengonfirmasi keringanan 50%'),
              ),
            ],
            detailTitle: 'Rincian iuran BPJS',
            details: [
              if (jkk != null) Text('JKK standar ${money.format(jkk)}'),
              Text('JKM standar ${money.format(jkm)}'),
              const SizedBox(height: 8),
              const Text(
                'Gunakan dasar penghasilan kelas kepesertaan dari BPJS. Aktifkan keringanan jika berlaku untuk periode ini.',
              ),
              TextButton(
                onPressed: openBpjs,
                child: const Text('Lihat ketentuan BPU di BPJS'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
