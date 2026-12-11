import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Indikator loading dengan Lottie air yang halus.
///
/// Fallback ke [CircularProgressIndicator] bila aset gagal dimuat.
class AppLottieLoading extends StatelessWidget {
  const AppLottieLoading({super.key, this.size = 110, this.message});

  final double size;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: Lottie.asset(
              'assets/lottie/loading_water.json',
              fit: BoxFit.contain,
              repeat: true,
              errorBuilder: (_, _, _) => Center(
                child: SizedBox(
                  width: size * 0.28,
                  height: size * 0.28,
                  child: const CircularProgressIndicator(strokeWidth: 2.6),
                ),
              ),
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}
