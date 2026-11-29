import 'package:flutter/material.dart';

const ink = Color(0xff172f43);
const cream = Color(0xfff5f7f3);
const coral = Color(0xffa92e24);
const brand = Color(0xff16556a);
const muted = Color(0xff4c626b);
const line = Color(0xffdce6e1);
const mint = Color(0xffdceee4);

ThemeData serumaTheme() {
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  final base = ThemeData(
    fontFamily: 'Plus Jakarta Sans',
    colorScheme: ColorScheme.fromSeed(seedColor: brand, surface: Colors.white)
        .copyWith(
          primary: brand,
          secondary: const Color(0xff226957),
          onSurface: ink,
          error: coral,
        ),
    scaffoldBackgroundColor: cream,
    appBarTheme: const AppBarTheme(
      backgroundColor: cream,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    dividerColor: line,
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: mint,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected) ? brand : muted,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: shape,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: shape,
        side: const BorderSide(color: Color(0xffb8cbc7)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xfff6f9f7),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: line),
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: line),
      ),
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
  );
}

class MobilePreview extends StatelessWidget {
  const MobilePreview({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth <= 430) return child;
      final viewport = Size(
        390,
        (constraints.maxHeight - 32).clamp(0.0, 844.0),
      );
      return ColoredBox(
        color: const Color(0xffe5ebe8),
        child: Center(
          child: Container(
            width: viewport.width,
            height: viewport.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x26172f43),
                  blurRadius: 36,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(size: viewport),
                child: child,
              ),
            ),
          ),
        ),
      );
    },
  );
}

class Welcome extends StatelessWidget {
  const Welcome({super.key, this.start, this.demo});

  final VoidCallback? start;
  final ValueChanged<bool>? demo;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(22),
            children: [
              const Text(
                'seruma.',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.2,
                ),
              ),
              const SizedBox(height: 20),
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: ColoredBox(
                  color: const Color(0xfffaf0e0),
                  child: Image.asset(
                    'assets/uma.png',
                    height: 238,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Kerja di rumah,\nlebih jelas.',
                style: TextStyle(
                  fontSize: 38,
                  height: 1.12,
                  letterSpacing: -1.8,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Atur tugas, sepakati cara kerja, dan catat upah bersama.',
                style: TextStyle(color: muted, fontSize: 15, height: 1.55),
              ),
              const SizedBox(height: 24),
              if (start != null)
                FilledButton.icon(
                  onPressed: start,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Masuk atau daftar'),
                ),
              if (demo != null) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => demo!(true),
                      child: const Text('Demo keluarga'),
                    ),
                    OutlinedButton(
                      onPressed: () => demo!(false),
                      child: const Text('Demo pekerja'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
