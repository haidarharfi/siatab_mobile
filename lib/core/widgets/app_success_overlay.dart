import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../theme/app_theme.dart';

/// Menampilkan animasi centang singkat sebagai konfirmasi aksi berhasil.
Future<void> showSuccessOverlay(
  BuildContext context, {
  required String message,
  Duration duration = const Duration(milliseconds: 1500),
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Sukses',
    barrierColor: Colors.black.withValues(alpha: 0.16),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) =>
        _SuccessOverlayContent(message: message, duration: duration),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
      );
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _SuccessOverlayContent extends StatefulWidget {
  const _SuccessOverlayContent({required this.message, required this.duration});

  final String message;
  final Duration duration;

  @override
  State<_SuccessOverlayContent> createState() => _SuccessOverlayContentState();
}

class _SuccessOverlayContentState extends State<_SuccessOverlayContent> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 120,
                height: 120,
                child: Lottie.asset(
                  'assets/lottie/success_check.json',
                  fit: BoxFit.contain,
                  repeat: false,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.check_circle_rounded,
                    size: 64,
                    color: AppColors.aktif,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 15,
                  color: const Color(0xFF10262E),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
