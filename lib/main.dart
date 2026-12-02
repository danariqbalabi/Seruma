import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/design.dart';
import 'core/workspace.dart';
import 'screens/home.dart';
import 'screens/recovery.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  SupabaseClient? client;
  if (url.isNotEmpty && key.isNotEmpty) {
    client = (await Supabase.initialize(url: url, publishableKey: key)).client;
  }
  final workspace = Workspace(client, await SharedPreferences.getInstance());
  runApp(Seruma(workspace: workspace));
}

class Seruma extends StatefulWidget {
  const Seruma({super.key, this.workspace});
  final Workspace? workspace;

  @override
  State<Seruma> createState() => _SerumaState();
}

class _SerumaState extends State<Seruma> {
  StreamSubscription<AuthState>? subscription;
  bool login = false;
  bool? preferredFamily;
  bool recovering = false;

  @override
  void initState() {
    super.initState();
    final current = widget.workspace;
    if (current == null) return;
    current.addListener(redraw);
    subscription = current.client?.auth.onAuthStateChange.listen(
      (state) {
        if (mounted && state.event == AuthChangeEvent.passwordRecovery) {
          setState(() => recovering = true);
        }
        unawaited(current.attach());
      },
      onError: (Object error) {
        // Requests report authentication failures in workspace or sign-in screens.
      },
    );
    unawaited(current.attach());
  }

  void redraw() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    subscription?.cancel();
    widget.workspace?.removeListener(redraw);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.workspace;
    final Widget page;
    if (current == null) {
      page = const Welcome();
    } else if (recovering && current.client != null) {
      page = PasswordRecovery(
        auth: current.client!.auth,
        finish: () => setState(() => recovering = false),
      );
    } else if (current.demo || current.owner != null) {
      page = Home(
        key: ValueKey(current.demo ? 'demo' : current.owner),
        workspace: current,
        preferredFamily: preferredFamily,
        onSwitchAccount: () {
          if (mounted) {
            setState(() {
              preferredFamily = null;
              login = true;
            });
          }
        },
      );
    } else if (login) {
      page = SignIn(
        workspace: current,
        close: () => setState(() => login = false),
      );
    } else {
      page = Welcome(
        start: (family) => setState(() {
          preferredFamily = family;
          login = true;
        }),
        demo: current.startDemo,
      );
    }
    return MaterialApp(
      key: ValueKey(
        recovering
            ? 'recovery'
            : (current?.demo == true ? 'demo' : current?.owner),
      ),
      title: 'Seruma',
      debugShowCheckedModeBanner: false,
      theme: serumaTheme(),
      builder: kIsWeb ? (_, child) => MobilePreview(child: child!) : null,
      home: page,
    );
  }
}

String get _authRedirect => kIsWeb
    ? Uri.base.resolve('./').toString()
    : 'id.seruma.app://auth/recovery';

class SignIn extends StatefulWidget {
  const SignIn({super.key, required this.workspace, required this.close});
  final Workspace workspace;
  final VoidCallback close;

  @override
  State<SignIn> createState() => _SignInState();
}

class _SignInState extends State<SignIn> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool consent = false;
  bool register = false;
  String? feedback;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final client = widget.workspace.client;
    if (client == null) {
      setState(
        () => feedback = 'Server akun belum dikonfigurasi. Mode demo tersedia di halaman awal.',
      );
      return;
    }
    if (!email.text.contains('@') ||
        password.text.length < 8 ||
        (register && !consent)) {
      setState(
        () => feedback = 'Isi email dan kata sandi minimal 8 karakter. Setujui privasi jika mendaftar.',
      );
      return;
    }
    setState(() {
      busy = true;
      feedback = null;
    });
    try {
      if (register) {
        final result = await client.auth.signUp(
          email: email.text.trim(),
          password: password.text,
          data: {'consent_version': 'pilot-1'},
          emailRedirectTo: _authRedirect,
        );
        if (mounted && result.session == null) {
          setState(() {
            register = false;
            feedback =
                'Cek email untuk mengonfirmasi akun, lalu masuk kembali.';
          });
        }
      } else {
        await client.auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    } on AuthException catch (_) {
      if (mounted) {
        setState(
          () => feedback = 'Akun belum bisa diproses. Cek email, kata sandi, dan status konfirmasi.',
        );
      }
    } catch (_) {
      if (mounted) setState(() => feedback = 'Koneksi gagal. Coba lagi.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: widget.close),
      title: Text(register ? 'Buat akun' : 'Masuk'),
      actions: const [
        Padding(padding: EdgeInsets.only(right: 16), child: UmaLogo(size: 40)),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: password,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Kata sandi'),
        ),
        if (register)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: consent,
            onChanged: (value) => setState(() => consent = value ?? false),
            title: const Text(
              'Saya setuju data akun dan data kerja diproses untuk menjalankan Seruma. Data kerja dibagikan kepada pihak yang terhubung. Catatanku tersimpan di perangkat.',
            ),
          ),
        if (feedback != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(feedback!, semanticsLabel: feedback),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : submit,
          child: Text(register ? 'Daftar' : 'Masuk'),
        ),
        TextButton(
          onPressed: busy ? null : () => setState(() => register = !register),
          child: Text(register ? 'Sudah punya akun' : 'Buat akun'),
        ),
        if (!register)
          TextButton(
            onPressed: busy
                ? null
                : () async {
                    final client = widget.workspace.client;
                    if (client == null || !email.text.contains('@')) {
                      setState(
                        () => feedback =
                            'Isi email akun untuk meminta tautan pemulihan.',
                      );
                      return;
                    }
                    setState(() => busy = true);
                    try {
                      await client.auth.resetPasswordForEmail(
                        email.text.trim(),
                        redirectTo: _authRedirect,
                      );
                      if (mounted) {
                        setState(
                          () => feedback = 'Jika email terdaftar, petunjuk pemulihan akan dikirim.',
                        );
                      }
                    } catch (_) {
                      if (mounted) {
                        setState(
                          () => feedback = 'Pemulihan belum bisa dikirim.',
                        );
                      }
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
            child: const Text('Lupa kata sandi'),
          ),
      ],
    ),
  );
}
