import 'package:pdf/widgets.dart' as pdf;
import 'package:printing/printing.dart';

import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/workspace.dart';

class Notes extends StatefulWidget {
  const Notes({super.key, required this.owner, this.demoWorkspace});
  final String? owner;
  final Workspace? demoWorkspace;

  @override
  State<Notes> createState() => _NotesState();
}

class _NotesState extends State<Notes> with WidgetsBindingObserver {
  final storage = const FlutterSecureStorage();
  final pin = TextEditingController();
  final crypto = AesGcm.with256bits();
  List<String>? notes;
  SecretKey? key;
  List<int>? salt;
  String? feedback;
  bool busy = false;
  int version = 0;
  String get slot => 'catatanku-v1:${widget.owner}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    key?.destroy();
    pin.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) lock();
  }

  void lock() {
    version++;
    pin.clear();
    key?.destroy();
    setState(() {
      key = null;
      notes = null;
      busy = false;
      feedback = null;
    });
  }

  Future<void> unlock() async {
    final password = pin.text;
    if (!RegExp(r'^[0-9]{6}$').hasMatch(password)) {
      setState(() => feedback = 'Masukkan PIN enam angka.');
      return;
    }
    final current = version;
    setState(() {
      busy = true;
      feedback = null;
    });
    SecretKey? newKey;
    try {
      final demo = widget.demoWorkspace;
      final raw = demo == null ? await storage.read(key: slot) : demo.demoNotes;
      final data = raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
      final random = Random.secure();
      final newSalt = data == null
          ? List.generate(16, (_) => random.nextInt(256))
          : base64Decode(data['salt'] as String);
      newKey = await Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: 210000,
        bits: 256,
      ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: newSalt);
      final next = data == null
          ? <String>[]
          : (jsonDecode(
              utf8.decode(
                await crypto.decrypt(
                  SecretBox(
                    base64Decode(data['body'] as String),
                    nonce: base64Decode(data['nonce'] as String),
                    mac: Mac(base64Decode(data['mac'] as String)),
                  ),
                  secretKey: newKey,
                ),
              ),
            ) as List).cast<String>();
      if (!mounted || version != current) return;
      if (data == null) await persist(next, newKey, newSalt);
      if (!mounted || version != current) return;
      setState(() {
        key = newKey;
        salt = newSalt;
        notes = next;
      });
      newKey = null;
    } catch (_) {
      if (mounted && version == current) {
        setState(() => feedback = 'Catatan belum bisa dibuka. Periksa PIN.');
      }
    } finally {
      newKey?.destroy();
      if (mounted && version == current) {
        pin.clear();
        setState(() => busy = false);
      }
    }
  }

  Future<void> persist(
    List<String> next,
    SecretKey encryptionKey,
    List<int> keySalt,
  ) async {
    final box = await crypto.encrypt(
      utf8.encode(jsonEncode(next)),
      secretKey: encryptionKey,
    );
    final payload = jsonEncode({
      'salt': base64Encode(keySalt),
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'body': base64Encode(box.cipherText),
    });
    final demo = widget.demoWorkspace;
    if (demo != null) {
      if (mounted && demo.demo) demo.demoNotes = payload;
    } else {
      await storage.write(key: slot, value: payload);
    }
  }

  Future<void> save(List<String> next) async {
    if (busy || notes == null) return;
    final current = version;
    setState(() {
      busy = true;
      feedback = null;
    });
    try {
      await persist(next, key!, salt!);
      if (mounted && current == version) setState(() => notes = next);
    } catch (_) {
      if (mounted && current == version) {
        setState(() => feedback = 'Perubahan belum tersimpan.');
      }
    } finally {
      if (mounted && current == version) setState(() => busy = false);
    }
  }

  Future<void> shareSelected(String text) async {
    final allowed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bagikan catatan ini?'),
        content: const Text(
          'Penerima dapat menyimpan salinan. Pilih aplikasi dan kontak tujuan pada langkah berikutnya.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Pilih tujuan'),
          ),
        ],
      ),
    );
    if (!mounted || notes == null || allowed != true) return;
    final session = version;
    try {
      final document = pdf.Document();
      document.addPage(
        pdf.MultiPage(
          build: (_) => [
            pdf.Header(text: 'Catatan pribadi'),
            pdf.Paragraph(text: text),
          ],
        ),
      );
      final bytes = await document.save();
      if (mounted && notes != null && version == session) {
        await Printing.sharePdf(bytes: bytes, filename: 'catatan-pilihan.pdf');
      }
    } catch (_) {
      if (mounted && notes != null) {
        setState(() => feedback = 'Catatan belum bisa dibagikan.');
      }
    }
  }

  Future<void> add() async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _NewNote(),
    );
    if (text == null || !mounted || notes == null) return;
    await save([text, ...notes!]);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Catatanku',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      Text(
        widget.demoWorkspace != null
            ? 'Catatan demo terenkripsi di sesi ini dan terhapus saat keluar dari demo.'
            : 'Terenkripsi dan tersimpan di HP ini. Simpan PIN baik-baik. Jika PIN atau perangkat hilang, catatan tidak bisa dipulihkan.',
      ),
      const SizedBox(height: 16),
      if (widget.owner == null && widget.demoWorkspace == null)
        const Text('Gunakan akun pekerja untuk menyimpan catatan lokal.')
      else if (notes == null) ...[
        TextField(
          controller: pin,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 6,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(labelText: 'PIN enam angka'),
          onSubmitted: (_) {
            if (!busy) unlock();
          },
        ),
        FilledButton(
          onPressed: busy ? null : unlock,
          child: const Text('Buka atau buat Catatanku'),
        ),
      ] else ...[
        FilledButton(
          onPressed: busy ? null : add,
          child: const Text('Tulis catatan'),
        ),
        OutlinedButton(
          onPressed: busy ? null : lock,
          child: const Text('Kunci'),
        ),
        for (final (index, text) in notes!.indexed)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(text),
                  TextButton(
                    onPressed: busy ? null : () => shareSelected(text),
                    child: const Text('Bagikan catatan ini'),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final remove = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Hapus catatan?'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Batal'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Hapus'),
                                  ),
                                ],
                              ),
                            );
                            if (remove == true && mounted && notes != null) {
                              await save([...notes!]..removeAt(index));
                            }
                          },
                    child: const Text('Hapus'),
                  ),
                ],
              ),
            ),
          ),
      ],
      if (feedback != null) Semantics(liveRegion: true, child: Text(feedback!)),
    ],
  );
}

class _NewNote extends StatefulWidget {
  const _NewNote();
  @override
  State<_NewNote> createState() => _NewNoteState();
}

class _NewNoteState extends State<_NewNote> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop();
    }
  }

  String value = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Catatan pribadi'),
    scrollable: true,
    content: TextField(
      maxLines: 5,
      maxLength: 2000,
      onChanged: (text) => setState(() => value = text.trim()),
      decoration: const InputDecoration(labelText: 'Isi catatan'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: value.isEmpty ? null : () => Navigator.pop(context, value),
        child: const Text('Simpan'),
      ),
    ],
  );
}
