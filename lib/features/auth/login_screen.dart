import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/auth_palette.dart';
import '../../core/widgets/app_success_overlay.dart';
import '../../data/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  late final AnimationController _ripple;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();
  }

  @override
  void dispose() {
    _ripple.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final auth = context.read<AuthService>();
    final error = await auth.login(
      _usernameController.text.trim(),
      _passwordController.text,
    );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _errorMessage = error;
    });

    if (error == null && auth.isLoggedIn) {
      final navigator = Navigator.of(context);
      await showSuccessOverlay(context, message: 'Login berhasil');
      if (!mounted) return;
      if (navigator.canPop()) navigator.pop();
    }
  }

  void _showForgotPasswordHelp() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Lupa Kata Sandi'),
        content: const Text(
          'Silakan hubungi administrator balai atau admin pusat SIATAB untuk '
          'membantu mengatur ulang kata sandi akun Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) return 'Wajib diisi';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    const headerHeight = 356.0;

    return Scaffold(
      backgroundColor: AuthColors.bgLight,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: headerHeight,
            child: ClipPath(
              clipper: const _WaveHeaderClipper(),
              child: DecoratedBox(
                // Gambar latar header login.
                decoration: const BoxDecoration(
                  color: AuthColors.navyDark,
                  image: DecorationImage(
                    image: AssetImage(
                      'assets/images/login_header_background.jpg',
                    ),
                    fit: BoxFit.cover,
                    alignment: Alignment(0, -0.4),
                  ),
                ),
                child: DecoratedBox(
                  // Lapisan gelap tipis agar teks putih tetap terbaca.
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AuthColors.navyDark.withValues(alpha: 0.75),
                        AuthColors.navyDark.withValues(alpha: 0.45),
                        AuthColors.navyMid.withValues(alpha: 0.35),
                      ],
                    ),
                  ),
                  child: AnimatedBuilder(
                    animation: _ripple,
                    builder: (_, _) => CustomPaint(
                      painter: _HeaderRipplePainter(progress: _ripple.value),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      MediaQuery.sizeOf(context).height -
                      MediaQuery.paddingOf(context).vertical,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (canPop)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: IconButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.12,
                            ),
                          ),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                          ),
                          tooltip: 'Tutup',
                        ),
                      )
                    else
                      const SizedBox(height: 20),
                    const SizedBox(height: 8),
                    Image.asset(
                      'assets/images/logo_siatab.png',
                      key: const Key('logo_siatab'),
                      width: 200,
                      fit: BoxFit.contain,
                      semanticLabel: 'SIATAB',
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Sistem Informasi Air Tanah & Air Baku',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.subtitle,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Selamat Datang',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Masuk untuk mengelola data infrastruktur air.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        height: 1.4,
                        color: AuthColors.subtitle.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildCard(),
                    const SizedBox(height: 22),
                    Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.verified_user_outlined,
                            size: 16,
                            color: AuthColors.teal,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Khusus petugas berwenang',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AuthColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AuthColors.fieldBorder.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: AuthColors.navyMid.withValues(alpha: 0.10),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masuk ke Akun',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: AuthColors.navyMid,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Gunakan akun petugas terdaftar.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AuthColors.textMuted,
              ),
            ),
            const SizedBox(height: 20),
            _label('Username / Email'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _usernameController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: _decoration(
                hint: 'Masukkan username atau email',
                icon: Icons.person_outline_rounded,
              ),
              validator: _requiredValidator,
            ),
            const SizedBox(height: 18),
            _label('Kata Sandi'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: _decoration(
                hint: 'Masukkan kata sandi',
                icon: Icons.lock_outline_rounded,
                suffix: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: AuthColors.textMuted,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: _requiredValidator,
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.tidakAktifSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _errorMessage!,
                  style: GoogleFonts.plusJakartaSans(
                    color: AppColors.tidakAktif,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _showForgotPasswordHelp,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                ),
                child: Text(
                  'Lupa Kata Sandi?',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AuthColors.teal,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            _GradientButton(loading: _isSubmitting, onPressed: _submit),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Text(
    text,
    style: GoogleFonts.plusJakartaSans(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: AuthColors.navyMid,
    ),
  );

  InputDecoration _decoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        color: AuthColors.textMuted,
      ),
      prefixIcon: Icon(icon, color: AuthColors.textMuted, size: 20),
      suffixIcon: suffix,
      filled: true,
      fillColor: AuthColors.fieldFill,
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      enabledBorder: border(AuthColors.fieldBorder),
      focusedBorder: border(AuthColors.teal, 1.5),
      errorBorder: border(Colors.redAccent),
      focusedErrorBorder: border(Colors.redAccent, 1.5),
    );
  }
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({required this.onPressed, required this.loading});

  final VoidCallback onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        height: 54,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [AuthColors.buttonStart, AuthColors.buttonEnd],
          ),
        ),
        child: InkWell(
          onTap: loading ? null : onPressed,
          child: Center(
            child: loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Masuk',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Potongan lengkung gelombang halus di bagian bawah header login.
class _WaveHeaderClipper extends CustomClipper<Path> {
  const _WaveHeaderClipper();

  @override
  Path getClip(Size size) {
    final path = Path()..lineTo(0, size.height - 34);
    path.quadraticBezierTo(
      size.width * 0.25,
      size.height,
      size.width * 0.55,
      size.height - 20,
    );
    path.quadraticBezierTo(
      size.width * 0.82,
      size.height - 38,
      size.width,
      size.height - 14,
    );
    path
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Riak air lembut di pojok kanan atas header login agar selaras dengan splash.
class _HeaderRipplePainter extends CustomPainter {
  const _HeaderRipplePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.84, 86);
    const rippleCount = 4;
    const minRadius = 24.0;
    const maxRadius = 185.0;

    for (var i = 0; i < rippleCount; i++) {
      final t = (progress + i / rippleCount) % 1.0;
      final eased = Curves.easeOut.transform(t);
      final radius = minRadius + (maxRadius - minRadius) * eased;
      final fade = math.sin(t * math.pi).clamp(0.0, 1.0) * (1.0 - t * 0.35);

      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 - 0.9 * eased
          ..color = AuthColors.tealAccent.withValues(alpha: fade * 0.28),
      );
    }

    canvas.drawCircle(
      center,
      4,
      Paint()..color = AuthColors.tealAccent.withValues(alpha: 0.7),
    );
  }

  @override
  bool shouldRepaint(covariant _HeaderRipplePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
