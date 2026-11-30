import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../core/workspace.dart';

Uint8List compressProof(Uint8List raw) {
  final decoded = img.decodeImage(raw);
  if (decoded == null) throw const FormatException('Foto tidak bisa dibaca.');
  final oriented = img.bakeOrientation(decoded);
  var picture = img.copyResize(
    oriented,
    width: oriented.width >= oriented.height ? 960 : null,
    height: oriented.width < oriented.height ? 960 : null,
  );
  // Copy pixels into a fresh image so camera metadata is not retained.
  picture = img.Image.fromBytes(
    width: picture.width,
    height: picture.height,
    bytes: picture.getBytes(order: img.ChannelOrder.rgb).buffer,
    numChannels: 3,
    order: img.ChannelOrder.rgb,
  );
  for (final quality in [80, 64, 45, 28]) {
    final result = img.encodeJpg(picture, quality: quality);
    if (result.length < 300000) return result;
  }
  throw const FormatException('Pilih foto yang lebih kecil.');
}

Future<Uint8List?> pickProof(ImageSource source) async {
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1280,
    maxHeight: 1280,
    imageQuality: 80,
    requestFullMetadata: false,
  );
  if (file == null) return null;
  if (await file.length() > 12000000) {
    throw const FormatException('Pilih foto lebih kecil.');
  }
  return compute(compressProof, await file.readAsBytes());
}

class ProofScreen extends StatefulWidget {
  const ProofScreen({
    super.key,
    required this.workspace,
    required this.entry,
    required this.canUpload,
  });
  final Workspace workspace;
  final Data entry;
  final bool canUpload;
  @override
  State<ProofScreen> createState() => _ProofScreenState();
}

class _ProofScreenState extends State<ProofScreen> {
  bool busy = true;
  String? error;
  Uint8List? image;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load([ImageSource? source]) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      Uint8List? upload;
      if (source != null) {
        upload = await pickProof(source);
        if (upload == null || !mounted) return;
      }
      final w = widget.workspace;
      final id = widget.entry['id'] as String;
      if (w.demo) {
        if (upload != null) w.demoProofs[id] = upload;
        image = w.demoProofs[id];
      } else {
        final raw = await w.client!.rpc(
          'seruma_proof',
          params: {
            'entry': id,
            if (upload != null) 'image_base64': base64Encode(upload),
          },
        );
        image = raw['image'] == null
            ? null
            : base64Decode(raw['image'] as String);
      }
    } catch (e) {
      error = e is FormatException
          ? e.message
          : 'Bukti belum bisa diproses. Coba muat ulang.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Foto bukti')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (widget.entry['kind'] == 'task')
          const Text('Foto tugas opsional. Foto tersedia selama tujuh hari.'),
        if (busy)
          const LinearProgressIndicator()
        else if (error != null) ...[
          Text(error!),
          OutlinedButton(onPressed: load, child: const Text('Muat ulang')),
        ] else if (image != null)
          Image.memory(image!, semanticLabel: 'Foto bukti')
        else ...[
          const Text('Belum ada foto bukti.'),
          if (widget.canUpload) ...[
            FilledButton(
              onPressed: () => load(ImageSource.camera),
              child: const Text('Ambil foto'),
            ),
            OutlinedButton(
              onPressed: () => load(ImageSource.gallery),
              child: const Text('Pilih dari galeri'),
            ),
          ],
        ],
      ],
    ),
  );
}
