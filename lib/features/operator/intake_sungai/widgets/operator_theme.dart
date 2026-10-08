import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palet gelap khusus form operator (scoped: hanya dipakai di dalam
/// wizard intake via widget [Theme], layar admin tidak tersentuh).
class OpDark {
  OpDark._();

  static const background = Color(0xFF0B1526);
  static const card = Color(0xFF13233B);
  static const cardAlt = Color(0xFF1A2E4D);
  static const primary = Color(0xFF38BDF8);
  static const primaryDeep = Color(0xFF0E7490);
  static const accent = Color(0xFFFBBF24);
  static const success = Color(0xFF34D399);
  static const successSoft = Color(0xFF064E3B);
  static const danger = Color(0xFFF87171);
  static const dangerSoft = Color(0xFF4C1D1D);
  static const warn = Color(0xFFFBBF24);
  static const warnSoft = Color(0xFF45300A);
  static const textMain = Color(0xFFF1F5F9);
  static const textMuted = Color(0xFF94A3B8);
  static const border = Color(0xFF243B5A);
  static const gradientStart = Color(0xFF0C2B4D);
  static const gradientEnd = Color(0xFF0E7490);
}

/// Membangun ThemeData gelap khusus form operator.
ThemeData buildOperatorTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: OpDark.primary,
      secondary: OpDark.accent,
      surface: OpDark.card,
      error: OpDark.danger,
    ),
    scaffoldBackgroundColor: OpDark.background,
  );

  final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme).copyWith(
    titleLarge: GoogleFonts.plusJakartaSans(
      fontSize: 22, fontWeight: FontWeight.w700,
      letterSpacing: -0.3, color: OpDark.textMain,
    ),
    titleMedium: GoogleFonts.plusJakartaSans(
      fontSize: 16, fontWeight: FontWeight.w600, color: OpDark.textMain,
    ),
    bodyMedium: GoogleFonts.plusJakartaSans(
      fontSize: 14, color: OpDark.textMuted, height: 1.4,
    ),
    bodySmall: GoogleFonts.plusJakartaSans(fontSize: 12, color: OpDark.textMuted),
    labelLarge: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600, color: OpDark.textMain),
  );

  return base.copyWith(
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: OpDark.textMain,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.plusJakartaSans(
        fontSize: 18, fontWeight: FontWeight.w700, color: OpDark.textMain,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: OpDark.cardAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: OpDark.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: OpDark.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: OpDark.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: OpDark.danger, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: OpDark.danger, width: 1.6),
      ),
      labelStyle: GoogleFonts.plusJakartaSans(color: OpDark.textMuted, fontSize: 14),
      hintStyle: GoogleFonts.plusJakartaSans(color: OpDark.textMuted.withValues(alpha: 0.6), fontSize: 13.5),
      prefixIconColor: OpDark.textMuted,
      suffixIconColor: OpDark.textMuted,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: OpDark.primary,
        foregroundColor: const Color(0xFF06202E),
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: OpDark.textMain,
        minimumSize: const Size.fromHeight(52),
        side: const BorderSide(color: OpDark.border, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: OpDark.textMain,
      unselectedLabelColor: OpDark.textMuted,
      indicatorColor: OpDark.accent,
      labelStyle: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700),
      unselectedLabelStyle: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w500),
    ),
    dividerTheme: const DividerThemeData(color: OpDark.border, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: OpDark.cardAlt,
      contentTextStyle: GoogleFonts.plusJakartaSans(color: OpDark.textMain, fontSize: 13.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
    ),
    datePickerTheme: const DatePickerThemeData(
      backgroundColor: OpDark.card,
    ),
  );
}
