import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PasswordRecovery extends StatefulWidget {
  const PasswordRecovery({super.key, required this.auth, required this.finish});
  final GoTrueClient auth;
  final VoidCallback finish;

  @override
  State<PasswordRecovery> createState() => _PasswordRecoveryState();
}

class _PasswordRecoveryState extends State<PasswordRecovery> {
  final password = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (password.text.length < 8) {
      setState(() => error = 'Kata sandi minimal delapan karakter.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.auth.updateUser(UserAttributes(password: password.text));
      if (mounted) widget.finish();
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Kata sandi belum diubah. Buka tautan pemulihan terbaru dan coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kata sandi baru')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        TextField(
          controller: password,
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          decoration: const InputDecoration(labelText: 'Kata sandi baru'),
        ),
        const SizedBox(height: 12),
        if (error != null) Semantics(liveRegion: true, child: Text(error!)),
        FilledButton(
          onPressed: busy ? null : save,
          child: const Text('Simpan kata sandi'),
        ),
      ],
    ),
  );
}
