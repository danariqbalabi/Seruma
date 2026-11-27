import 'package:flutter/material.dart';

const ink = Color(0xff1e3a55);
const cream = Color(0xfff4f7fa);
const coral = Color(0xffb42318);

ThemeData serumaTheme() => ThemeData(
  fontFamily: 'Plus Jakarta Sans',
  colorScheme:
      ColorScheme.fromSeed(
        seedColor: const Color(0xff1f6fb8),
        surface: Colors.white,
      ).copyWith(
        primary: const Color(0xff1f6fb8),
        secondary: const Color(0xff138074),
        onSurface: ink,
        error: coral,
      ),
  navigationBarTheme: const NavigationBarThemeData(
    backgroundColor: Colors.white,
    indicatorColor: Color(0xffe6f1fb),
  ),
  scaffoldBackgroundColor: cream,
  appBarTheme: const AppBarTheme(backgroundColor: cream, foregroundColor: ink),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    border: OutlineInputBorder(),
  ),
);

class Welcome extends StatelessWidget {
  const Welcome({super.key, this.start, this.demo});

  final VoidCallback? start;
  final ValueChanged<bool>? demo;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'seruma.',
                style: TextStyle(
                  color: ink,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 20),
              Image.asset(
                'assets/uma.png',
                height: 220,
                excludeFromSemantics: true,
              ),
              const SizedBox(height: 20),
              const Text(
                'Kerja di rumah, lebih jelas.',
                style: TextStyle(
                  color: ink,
                  fontSize: 42,
                  height: 1.04,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Atur tugas, sepakati cara kerja, dan catat upah bersama.',
                style: TextStyle(color: ink, fontSize: 17),
              ),
              const SizedBox(height: 24),
              if (start != null)
                FilledButton(
                  onPressed: start,
                  child: const Text('Masuk atau daftar'),
                ),
              if (demo != null) ...[
                OutlinedButton(
                  onPressed: () => demo!(true),
                  child: const Text('Demo keluarga'),
                ),
                OutlinedButton(
                  onPressed: () => demo!(false),
                  child: const Text('Demo pekerja'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
