import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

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

class HandoffIcon extends StatelessWidget {
  const HandoffIcon(this.name, {super.key, this.size = 24, this.color});
  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/handoff/$name.svg',
    width: size,
    height: size,
    excludeFromSemantics: true,
    colorFilter: ColorFilter.mode(
      color ?? IconTheme.of(context).color ?? ink,
      BlendMode.srcIn,
    ),
  );
}

class HandoffGradient extends StatelessWidget {
  const HandoffGradient({
    super.key,
    required this.child,
    this.radius = 28,
    this.welcome = false,
  });
  final Widget child;
  final double radius;
  final bool welcome;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment(-.268, -1),
          end: Alignment(.268, 1),
          colors: [Color(0xff1f6fb8), Color(0xff1a7499), Color(0xff157a7a)],
          stops: [0, .55, 1],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: RoofTexture())),
          ),
          Positioned(
            right: welcome ? -160 : -120,
            top: welcome ? -80 : 150,
            child: ClipOval(
              child: SizedBox(
                width: welcome ? 420 : 360,
                height: welcome ? 340 : 260,
                child: const ColoredBox(color: Color(0x0fffffff)),
              ),
            ),
          ),
          Positioned(
            left: welcome ? -180 : -140,
            top: welcome ? 360 : -120,
            child: ClipOval(
              child: SizedBox(
                width: welcome ? 420 : 320,
                height: welcome ? 320 : 260,
                child: const ColoredBox(color: Color(0x1a001e3c)),
              ),
            ),
          ),
          child,
        ],
      ),
    ),
  );
}

/// Repeats Uma's roofline with a sparse print texture behind the content.
class RoofTexture extends CustomPainter {
  const RoofTexture();

  @override
  void paint(Canvas canvas, Size size) {
    final roof = Paint()
      ..color = const Color(0x23ffffff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final anchor = Offset(size.width * .84, size.height * .33);
    for (var index = 1; index <= 7; index++) {
      final span = 23.0 * index;
      canvas.drawPath(
        Path()
          ..moveTo(anchor.dx - span, size.height)
          ..lineTo(anchor.dx - span, anchor.dy + span * .4)
          ..lineTo(anchor.dx, anchor.dy - span * .34)
          ..lineTo(anchor.dx + span, anchor.dy + span * .4)
          ..lineTo(anchor.dx + span, size.height),
        roof,
      );
    }
    final dot = Paint()..color = const Color(0x1bffffff);
    for (var y = 5.0; y < size.height; y += 9) {
      for (var x = 5.0; x < size.width; x += 9) {
        canvas.drawCircle(Offset(x, y), .65, dot);
      }
    }
  }

  @override
  bool shouldRepaint(RoofTexture oldDelegate) => false;
}

class Welcome extends StatelessWidget {
  const Welcome({super.key, this.start, this.demo});
  final void Function(bool? family)? start;
  final ValueChanged<bool>? demo;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: HandoffGradient(
      radius: 0,
      welcome: true,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 390,
                  minHeight: (constraints.maxHeight - 56).clamp(
                    0.0,
                    double.infinity,
                  ),
                ),
                child: IntrinsicHeight(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x40082846),
                                blurRadius: 32,
                                offset: Offset(0, 14),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: const HandoffIcon(
                            'home',
                            size: 38,
                            color: brand,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Seruma',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Hubungan kerja yang jelas untuk keluarga dan pekerja',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xfff0f6fd),
                          fontSize: 15,
                          height: 1.5,
                        ),
                      ),
                      if (start != null || demo != null) ...[
                        const SizedBox(height: 34),
                        if (demo != null)
                          _DemoCard(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => _DemoPicker(onSelect: demo!),
                              ),
                            ),
                          ),
                        if (start != null) ...[
                          if (demo != null) const SizedBox(height: 22),
                          _RoleTile(
                            icon: 'home',
                            title: 'Saya Keluarga',
                            subtitle: 'Pemberi kerja',
                            color: brand,
                            fill: blueWash,
                            onTap: () => start!(true),
                          ),
                          const SizedBox(height: 12),
                          _RoleTile(
                            icon: 'user',
                            title: 'Saya Pekerja',
                            subtitle: 'PRT / ART',
                            color: teal,
                            fill: mint,
                            onTap: () => start!(false),
                          ),
                        ],
                        if (start != null) ...[
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: () => start!(null),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              minimumSize: const Size(48, 48),
                            ),
                            child: const Text(
                              'Sudah punya akun? Masuk',
                              style: TextStyle(
                                decoration: TextDecoration.underline,
                                decorationColor: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _DemoCard extends StatefulWidget {
  const _DemoCard({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_DemoCard> createState() => _DemoCardState();
}

class _DemoCardState extends State<_DemoCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 120);
    const depth = 7.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xff25766b),
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x6610344f),
            blurRadius: 18,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: AnimatedPadding(
        duration: duration,
        curve: Curves.easeOut,
        padding: EdgeInsets.only(
          top: _pressed ? depth : 0,
          bottom: _pressed ? 0 : depth,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xffe4fff1),
                  Color(0xffa3e9cf),
                  Color(0xff73d6bd),
                ],
              ),
              borderRadius: radius,
              border: Border.all(color: const Color(0xffc3f8e2)),
            ),
            child: Semantics(
              button: true,
              child: InkWell(
                onTap: widget.onTap,
                onHighlightChanged: (pressed) {
                  if (mounted && pressed != _pressed) {
                    setState(() => _pressed = pressed);
                  }
                },
                focusColor: const Color(0x33134642),
                hoverColor: const Color(0x16134642),
                child: Stack(
                  children: [
                    for (final inset in [0.0, 14.0])
                      Positioned(
                        right: inset - 37,
                        top: inset - 43,
                        child: Container(
                          width: 150 - 2 * inset,
                          height: 150 - 2 * inset,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0x70ffffff)),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 17,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xff267b70), Color(0xff0b4f50)],
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0xff0b4f50),
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 29,
                            ),
                          ),
                          const SizedBox(width: 13),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Coba Mode Demo',
                                  style: TextStyle(
                                    color: Color(0xff123c38),
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Jelajahi Seruma tanpa akun',
                                  style: TextStyle(
                                    color: Color(0xff24524c),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              color: Color(0x99effff6),
                              shape: BoxShape.circle,
                            ),
                            child: Padding(
                              padding: EdgeInsets.all(9),
                              child: Icon(
                                Icons.arrow_forward_rounded,
                                color: Color(0xff174743),
                                size: 19,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoPicker extends StatelessWidget {
  const _DemoPicker({required this.onSelect});
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        children: [
          HandoffGradient(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Kembali',
                        onPressed: () => Navigator.pop(context),
                        icon: const HandoffIcon('chevl', color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Mode Demo',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const Chip(label: Text('Data contoh, tanpa kode OTP')),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              spacing: 12,
              children: [
                _RoleTile(
                  icon: 'home',
                  title: 'Masuk sebagai Keluarga',
                  subtitle: 'Bu Rina',
                  color: brand,
                  fill: blueWash,
                  border: true,
                  onTap: () {
                    Navigator.pop(context);
                    onSelect(true);
                  },
                ),
                _RoleTile(
                  icon: 'user',
                  title: 'Masuk sebagai Pekerja',
                  subtitle: 'Sari',
                  color: teal,
                  fill: mint,
                  border: true,
                  onTap: () {
                    Navigator.pop(context);
                    onSelect(false);
                  },
                ),
                const UmaMascot(size: 92),
              ],
            ),
          ),
        ],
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
    this.border = false,
  });
  final String icon;
  final bool border;
  final String title;
  final String subtitle;
  final Color color;
  final Color fill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: border ? const BorderSide(color: line) : BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: HandoffIcon(icon, color: color, size: 28),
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
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
            const HandoffIcon('chevr', color: Color(0xff8193a6), size: 22),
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
