import 'package:flutter/material.dart';

/// 1.0-TZ BR-3: the brand (concept B, "arch-Л") and one style for every screen.
/// Accent: indigo in the light theme, the arch's amber light in the dark one.
abstract final class Brand {
  static const indigo = Color(0xFF1E1B4B);
  static const amber = Color(0xFFF5B942);
  static const cream = Color(0xFFF5F0E6);
}

ThemeData lazeykaTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF4B44A8),
        brightness: brightness,
      ).copyWith(
        primary: dark ? Brand.amber : const Color(0xFF3F3A9E),
        onPrimary: dark ? const Color(0xFF2B1F00) : Colors.white,
        primaryContainer: dark
            ? const Color(0xFF4A3A0C)
            : const Color(0xFFE3E0FF),
        onPrimaryContainer: dark ? const Color(0xFFFFE0A3) : Brand.indigo,
        // Surfaces: night indigo in the dark theme, the arch's cream in the light one.
        surface: dark ? const Color(0xFF121127) : const Color(0xFFFBF8F2),
        surfaceContainerLowest: dark
            ? const Color(0xFF0D0C1E)
            : const Color(0xFFFFFFFF),
        surfaceContainerLow: dark
            ? const Color(0xFF17162F)
            : const Color(0xFFF6F2EA),
        surfaceContainer: dark
            ? const Color(0xFF1C1B36)
            : const Color(0xFFF0ECE4),
        surfaceContainerHigh: dark
            ? const Color(0xFF24233F)
            : const Color(0xFFEAE6DE),
        surfaceContainerHighest: dark
            ? const Color(0xFF2D2C4A)
            : const Color(0xFFE4E0D8),
      );
  const radius = BorderRadius.all(Radius.circular(16));
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: const CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    listTileTheme: const ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    dialogTheme: const DialogThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
  );
}
