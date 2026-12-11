import 'package:flutter/material.dart';

/// Transisi halaman global SIATAB: fade halus + slide vertikal tipis.
/// Dipasang lewat [PageTransitionsTheme] agar semua MaterialPageRoute
/// (login, list, form) otomatis ikut beranimasi.
class AppPageTransitions {
  AppPageTransitions._();

  static const _builder = _FadeSlidePageTransitionsBuilder();

  static const PageTransitionsTheme theme = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: _builder,
      TargetPlatform.iOS: _builder,
      TargetPlatform.macOS: _builder,
      TargetPlatform.windows: _builder,
      TargetPlatform.linux: _builder,
      TargetPlatform.fuchsia: _builder,
    },
  );
}

class _FadeSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const _FadeSlidePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.035),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
