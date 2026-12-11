import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Empty state konsisten dengan animasi Lottie kecil.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({super.key, required this.message, this.compact = false});

  final String message;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 104.0 : 150.0;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: Lottie.asset(
              'assets/lottie/empty_data.json',
              fit: BoxFit.contain,
              repeat: true,
              errorBuilder: (_, _, _) => Icon(
                Icons.water_drop_outlined,
                size: compact ? 30 : 42,
                color: const Color(0xFF7B93A0),
              ),
            ),
          ),
          SizedBox(height: compact ? 2 : 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
