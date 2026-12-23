import 'package:flutter/material.dart';

/// Monochrome Apple Liquid Glass / visionOS-inspired theme.
/// Strictly avoids rainbow accents and decorative color fills in favor of
/// translucent frosted layers, crisp specular borders, and clean typography.
class AppTheme {
  static const Color lightBg = Color(0xFFEEF1F6);
  static const Color lightSurface = Color(0xCCFFFFFF);
  static const Color lightBorder = Color(0xFFD8DEE8);
  static const Color lightInk = Color(0xFF0B0D12);
  static const Color lightInkMuted = Color(0xFF5B6472);

  static const Color darkBg = Color(0xFF07080B);
  static const Color darkSurface = Color(0x14FFFFFF);
  static const Color darkBorder = Color(0x22FFFFFF);
  static const Color darkInk = Color(0xFFF5F7FA);
  static const Color darkInkMuted = Color(0xFF949DAA);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: const ColorScheme.light(
        primary: lightInk,
        onPrimary: Colors.white,
        secondary: Color(0xFF3F4756),
        surface: Colors.white,
        surfaceContainerHighest: Color(0xFFE5E9F0),
        outline: lightBorder,
      ),
      scaffoldBackgroundColor: lightBg,
      cardColor: lightSurface,
      dividerColor: const Color(0x14000000),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: lightInk, size: 20),
        titleTextStyle: TextStyle(
          color: lightInk,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: Colors.white.withValues(alpha: 0.72),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Colors.white, width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        side: const BorderSide(color: Color(0x20000000)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white.withValues(alpha: 0.55),
        selectedColor: lightInk,
        showCheckmark: false,
        labelStyle: const TextStyle(
          color: lightInkMuted,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0x14000000),
        thickness: 0.8,
        space: 1,
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: darkInk,
        onPrimary: darkBg,
        secondary: Color(0xFFB4BCC8),
        surface: Color(0xFF10131A),
        surfaceContainerHighest: Color(0xFF181C26),
        outline: darkBorder,
      ),
      scaffoldBackgroundColor: darkBg,
      cardColor: const Color(0xFF12151C),
      dividerColor: const Color(0x1AFFFFFF),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: darkInk, size: 20),
        titleTextStyle: TextStyle(
          color: darkInk,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: Colors.white.withValues(alpha: 0.06),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
              color: Colors.white.withValues(alpha: 0.12), width: 0.9),
        ),
      ),
      chipTheme: ChipThemeData(
        side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white.withValues(alpha: 0.06),
        selectedColor: Colors.white.withValues(alpha: 0.92),
        showCheckmark: false,
        labelStyle: const TextStyle(
          color: darkInkMuted,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: const TextStyle(
          color: darkBg,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0x1AFFFFFF),
        thickness: 0.8,
        space: 1,
      ),
    );
  }
}
