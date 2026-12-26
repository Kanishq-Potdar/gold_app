import 'package:flutter/material.dart';

import 'metal.dart';

abstract final class SuvarnaTheme {
  static const ivory = Color(0xFFFAF7F0);
  static const paper = Colors.white;
  static const border = Color(0xFFE8E2D5);
  static const inset = Color(0xFFF4F1EA);
  static const ink = Color(0xFF1F1B16);
  static const muted = Color(0xFF716C62);

  static const small = 8.0;
  static const gutter = 12.0;
  static const margin = 16.0;
  static const section = 24.0;
  static const maxWidth = 500.0;
  static const cardRadius = BorderRadius.all(Radius.circular(24));
  static const tileRadius = BorderRadius.all(Radius.circular(16));
  static const dockRadius = BorderRadius.all(Radius.circular(32));
  static const pillRadius = BorderRadius.all(Radius.circular(999));
  static const cardShadow = [
    BoxShadow(color: Color(0x0D1F1B16), offset: Offset(0, 8), blurRadius: 24),
    BoxShadow(color: Color(0x081F1B16), offset: Offset(0, 2), blurRadius: 6),
  ];

  static BoxDecoration panel({
    Color color = paper,
    Color outline = border,
    BorderRadius radius = cardRadius,
    List<BoxShadow> shadows = cardShadow,
  }) =>
      BoxDecoration(
        color: color,
        border: Border.all(color: outline),
        borderRadius: radius,
        boxShadow: shadows,
      );

  static ThemeData forMetal(Metal metal) {
    final canvas = metal == Metal.platinum ? metal.tint : ivory;
    // Use the deeper gold for small foreground labels.
    final primary =
        metal == Metal.gold ? const Color(0xFF80570D) : metal.accent;
    const textTheme = TextTheme(
      displaySmall: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 38,
          fontWeight: FontWeight.w800,
          fontVariations: [FontVariation('wght', 800)],
          height: 44 / 38,
          letterSpacing: -.76),
      headlineSmall: TextStyle(
          fontFamily: 'Playfair Display',
          fontSize: 28,
          fontWeight: FontWeight.w600,
          height: 34 / 28),
      titleLarge: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 22,
          fontWeight: FontWeight.w800,
          fontVariations: [FontVariation('wght', 800)],
          height: 28 / 22),
      bodyMedium: TextStyle(fontSize: 13, height: 18 / 13),
      labelLarge: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      labelSmall: TextStyle(
          fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: .8),
    );
    return ThemeData(
      fontFamily: 'Manrope',
      colorScheme: ColorScheme.fromSeed(seedColor: primary).copyWith(
        primary: primary,
        onPrimary: paper,
        surface: paper,
        onSurface: ink,
        onSurfaceVariant: muted,
        outlineVariant: border,
        secondaryContainer: metal.tint,
      ),
      textTheme: textTheme.apply(bodyColor: ink, displayColor: ink),
      scaffoldBackgroundColor: canvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: TextStyle(
            fontFamily: 'Manrope',
            color: ink,
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 2),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: metal.tint,
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 21,
              color: states.contains(WidgetState.selected) ? primary : muted,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontFamily: 'Manrope',
              fontSize: 11,
              color: states.contains(WidgetState.selected) ? primary : muted,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w500,
            )),
      ),
    );
  }
}
