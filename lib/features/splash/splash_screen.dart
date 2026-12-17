import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/auth_palette.dart';

/// Tampilan awal aplikasi: logo SIATAB di tengah animasi riak air di atas
/// gambar latar sumber daya air selama proses bootstrap berjalan.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _progress;
  late final AnimationController _ripple;
  late final Animation<double> _introFade;
  late final Animation<double> _introScale;

  @override
  void initState() {
    super.initState();
    _progress = AnimationController(
      vsync: this,
      // Selaras dengan durasi minimum splash di main.dart.
      duration: const Duration(milliseconds: 2000),
    )..forward();
    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();

    final introCurve = CurvedAnimation(
      parent: _progress,
      curve: const Interval(0.0, 0.22, curve: Curves.easeOutCubic),
    );
    _introFade = Tween<double>(begin: 0, end: 1).animate(introCurve);
    _introScale = Tween<double>(begin: 0.92, end: 1).animate(introCurve);
  }

  @override
  void dispose() {
    _progress.dispose();
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final h = size.height;
    final rippleSize = math.min(size.width * 0.86, h * 0.44);

    return Scaffold(
      key: const Key('splash_screen'),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        // Gambar dipasang selebar layar (tidak di-zoom) dan menempel di bawah,
        // sisa ruang di atas diisi warna langit bagian atas gambar.
        decoration: const BoxDecoration(
          color: Color(0xFF0145A0),
          image: DecorationImage(
            image: AssetImage('assets/images/splash_background.jpg'),
            fit: BoxFit.fitWidth,
            alignment: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: SafeArea(
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    // Badge di pojok kiri atas.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AnimatedBuilder(
                          animation: _ripple,
                          builder: (_, _) => _Badge(pulse: _ripple.value),
                        ),
                      ),
                    ),
                    // Logo dan nama sistem diletakkan di tengah layar.
                    const Spacer(),
                    FadeTransition(
                      opacity: _introFade,
                      child: ScaleTransition(
                        scale: _introScale,
                        child: SizedBox(
                          width: rippleSize,
                          height: rippleSize,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Positioned.fill(
                                child: AnimatedBuilder(
                                  animation: _ripple,
                                  builder: (_, _) => CustomPaint(
                                    painter: _WaterRipplePainter(
                                      progress: _ripple.value,
                                    ),
                                  ),
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset(
                                    'assets/images/logo_siatab.png',
                                    key: const Key('logo_siatab_splash'),
                                    width: rippleSize * 0.64,
                                    fit: BoxFit.contain,
                                    semanticLabel: 'SIATAB',
                                  ),
                                  const SizedBox(height: 18),
                                  Text(
                                    'Sistem Informasi Air Tanah\ndan Air Baku',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      height: 1.38,
                                      color: Colors.white,
                                      // Bayangan berlapis agar teks tampak
                                      // terangkat (pop up) dari latar.
                                      shadows: [
                                        Shadow(
                                          color: AuthColors.navyDark.withValues(
                                            alpha: 0.95,
                                          ),
                                          offset: const Offset(0, 1.5),
                                          blurRadius: 2,
                                        ),
                                        Shadow(
                                          color: AuthColors.navyDark.withValues(
                                            alpha: 0.75,
                                          ),
                                          offset: const Offset(0, 4),
                                          blurRadius: 8,
                                        ),
                                        Shadow(
                                          color: AuthColors.navyDark.withValues(
                                            alpha: 0.5,
                                          ),
                                          blurRadius: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 44),
                      child: Column(
                        children: [
                          SizedBox(
                            width: 96,
                            height: 4,
                            child: AnimatedBuilder(
                              animation: _progress,
                              builder: (_, _) => Stack(
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      color: AuthColors.progressTrack
                                          .withValues(alpha: 0.25),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                  FractionallySizedBox(
                                    widthFactor: 0.25 + 0.75 * _progress.value,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            AuthColors.tealAccent,
                                            AuthColors.progressBar,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'MEMUAT SISTEM',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10.5,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w600,
                              color: AuthColors.subtitle.withValues(
                                alpha: 0.85,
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
          ],
        ),
      ),
    );
  }
}

/// Pil "INFORMASI SUMBER DAYA AIR" dengan titik indikator berdenyut.
class _Badge extends StatelessWidget {
  const _Badge({required this.pulse});

  final double pulse;

  @override
  Widget build(BuildContext context) {
    final glow = 0.55 + 0.45 * math.sin(pulse * 2 * math.pi);
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AuthColors.badgeBackground.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AuthColors.badgeBorder.withValues(alpha: 0.75),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: AuthColors.badgeDot.withValues(alpha: glow),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AuthColors.badgeDot.withValues(alpha: glow * 0.6),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'INFORMASI SUMBER DAYA AIR',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10,
              letterSpacing: 1.05,
              fontWeight: FontWeight.w600,
              color: AuthColors.badgeText,
            ),
          ),
        ],
      ),
    );
  }
}

/// Animasi riak air konsentris yang menyebar keluar secara kontinu.
class _WaterRipplePainter extends CustomPainter {
  const _WaterRipplePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxRadius = size.shortestSide * 0.48;
    final minRadius = size.shortestSide * 0.22;

    // Cahaya lembut di pusat riak.
    final centerGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          AuthColors.tealAccent.withValues(alpha: 0.14),
          AuthColors.radar.withValues(alpha: 0.04),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: maxRadius));
    canvas.drawCircle(center, maxRadius, centerGlow);

    const rippleCount = 4;
    for (var i = 0; i < rippleCount; i++) {
      final t = (progress + i / rippleCount) % 1.0;
      final eased = Curves.easeOut.transform(t);
      final radius = minRadius + (maxRadius - minRadius) * eased;
      final fade = math.sin(t * math.pi).clamp(0.0, 1.0) * (1.0 - t * 0.35);

      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 - 1.4 * eased
        ..color = Color.lerp(
          AuthColors.tealAccent,
          AuthColors.radar,
          eased,
        )!.withValues(alpha: fade * 0.52);

      canvas.drawCircle(center, radius, ringPaint);

      // Titik kilau air yang ikut bergerak perlahan di cincin luar.
      final angle = (i * math.pi * 0.5) + progress * 2 * math.pi * 0.25;
      final dotPos = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      canvas.drawCircle(
        dotPos,
        2.2 * (1 - eased * 0.45),
        Paint()..color = AuthColors.radarDot.withValues(alpha: fade * 0.65),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaterRipplePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
