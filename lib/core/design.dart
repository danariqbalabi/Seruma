import 'package:flutter/material.dart';

const ink = Color(0xff1e3a55);
const cream = Color(0xffffffff);
const coral = Color(0xffb42318);
const brand = Color(0xff1f6fb8);
const muted = Color(0xff5a6e82);
const line = Color(0xffe6eef6);
const blueWash = Color(0xffe6f1fb);
const teal = Color(0xff138074);
const mint = Color(0xffe1f5ee);

ThemeData serumaTheme() {
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  final base = ThemeData(
    fontFamily: 'Plus Jakarta Sans',
    colorScheme: ColorScheme.fromSeed(seedColor: brand, surface: Colors.white)
        .copyWith(
          primary: brand,
          secondary: const Color(0xff138074),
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
      indicatorColor: blueWash,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected) ? brand : muted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: shape,
        textStyle: const TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: shape,
        side: const BorderSide(color: Color(0xffb5d4f4)),
        textStyle: const TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xfff7fafd),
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
        color: const Color(0xffe7edf3),
        child: Center(
          child: Container(
            width: viewport.width,
            height: viewport.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x261e3a55),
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

class HandoffGradient extends StatelessWidget {
  const HandoffGradient({
    super.key,
    required this.child,
    this.radius = 28,
    this.toolbar = false,
  });
  final Widget child;
  final double radius;
  final bool toolbar;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xff1f6fb8), Color(0xff1a7499)],
        ),
      ),
      child: Stack(
        children: [
          if (!toolbar) ...[
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00157478), Color(0xff147478)],
                  ),
                ),
              ),
            ),
            const Positioned(
              top: 28,
              right: -174,
              child: _GradientCircle(size: 280, color: Color(0x12ffffff)),
            ),
            const Positioned(
              bottom: -198,
              left: -105,
              child: _GradientCircle(size: 315, color: Color(0x12113769)),
            ),
          ],
          child,
        ],
      ),
    ),
  );
}

class _GradientCircle extends StatelessWidget {
  const _GradientCircle({required this.size, required this.color});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

class Welcome extends StatelessWidget {
  const Welcome({super.key, this.start, this.demo});
  final VoidCallback? start;
  final ValueChanged<bool>? demo;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: HandoffGradient(
      radius: 0,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
              children: [
                const UmaMascot(size: 146),
                const SizedBox(height: 12),
                const Text(
                  'Seruma',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Hubungan kerja yang jelas untuk keluarga dan pekerja',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    height: 1.55,
                  ),
                ),
                if (demo != null) ...[
                  const SizedBox(height: 32),
                  const Text(
                    'Coba mode demo',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _RoleTile(
                    icon: Icons.home_outlined,
                    title: 'Demo keluarga',
                    subtitle: 'Pemberi kerja',
                    color: brand,
                    fill: blueWash,
                    onTap: () => demo!(true),
                  ),
                  const SizedBox(height: 10),
                  _RoleTile(
                    icon: Icons.person_outline_rounded,
                    title: 'Demo pekerja',
                    subtitle: 'PRT / ART',
                    color: teal,
                    fill: mint,
                    onTap: () => demo!(false),
                  ),
                ],
                if (start != null) ...[
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: start,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text(
                      'Masuk atau daftar',
                      style: TextStyle(
                        decoration: TextDecoration.underline,
                        decorationColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.fill,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color fill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(icon, color: color),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: muted),
          ],
        ),
      ),
    ),
  );
}

class UmaMascot extends StatefulWidget {
  const UmaMascot({super.key, required this.size});
  final double size;
  @override
  State<UmaMascot> createState() => _UmaMascotState();
}

class _UmaMascotState extends State<UmaMascot>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );
  bool greeted = false;
  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Sapa Uma',
        onPressed: () {
          setState(() => greeted = !greeted);
          if (!MediaQuery.disableAnimationsOf(context)) motion.forward(from: 0);
        },
        icon: AnimatedBuilder(
          animation: motion,
          child: Image.asset(
            'assets/uma-transparan.png',
            width: widget.size,
            height: widget.size,
            excludeFromSemantics: true,
          ),
          builder: (context, child) => Transform.rotate(
            angle:
                .13 *
                (1 - motion.value) *
                Curves.elasticOut.transform(motion.value) *
                (motion.value == 0 ? 0 : 1),
            child: Transform.translate(
              offset: Offset(0, -14 * (1 - (motion.value * 2 - 1).abs())),
              child: child,
            ),
          ),
        ),
      ),
      if (greeted)
        Semantics(
          liveRegion: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Text(
                'Halo, aku Uma!',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
    ],
  );
}
