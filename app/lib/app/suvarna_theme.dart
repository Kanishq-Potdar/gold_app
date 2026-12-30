import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'metal.dart';

class MetalColors {
  const MetalColors(this.foreground, this.decoration, this.tint);

  final Color foreground;
  final Color decoration;
  final Color tint;

  Color get outline =>
      Color.alphaBlend(decoration.withAlpha(100), SuvarnaTheme.border);
}

abstract final class SuvarnaTheme {
  static const ivory = Color(0xFFFAF7F0);
  static const paper = Colors.white;
  static const border = Color(0xFFE8E2D5);
  static const inset = Color(0xFFF4F1EA);
  static const ink = Color(0xFF1F1B16);
  static const deepGold = Color(0xFF7D5700);
  static const muted = Color(0xFF716C62);
  static const sans = 'Manrope';
  static const serif = 'Playfair Display';
  static const error = Color(0xFFBA1A1A);
  static const noticeTint = Color(0xFFFFF0D2);
  static const noticeInk = Color(0xFF624100);

  // Use the same foreground for prices, metal names, links and active controls.
  // The lighter accent is for ornament and borders, which carry no text.
  static const _metalColors = {
    Metal.gold: MetalColors(deepGold, Color(0xFFB8892E), Color(0xFFFBF7EE)),
    Metal.silver:
        MetalColors(Color(0xFF475569), Color(0xFF8694A8), Color(0xFFF4F5F7)),
    Metal.platinum:
        MetalColors(Color(0xFF334155), Color(0xFF71829B), Color(0xFFF0F4F8)),
  };

  static MetalColors colors(Metal metal) => _metalColors[metal]!;

  static const small = 8.0;
  static const gutter = 12.0;
  static const margin = 16.0;
  static const section = 24.0;
  static const pageInsets = EdgeInsets.fromLTRB(24, 8, 24, 24);
  static const featuredGold = Color(0xFFF5EDDA);
  static const figures = [FontFeature.tabularFigures()];
  static const maxWidth = 620.0;
  static const dockMaxWidth = 468.0;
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

  static ThemeData forMetal(Metal metal, {bool homeLayout = false}) {
    final palette = colors(metal);
    final primary = palette.foreground;
    const textTheme = TextTheme(
      displaySmall: TextStyle(
          fontFamily: sans,
          fontSize: 38,
          fontWeight: FontWeight.w800,
          fontVariations: [FontVariation('wght', 800)],
          height: 44 / 38,
          letterSpacing: -.76),
      headlineSmall: TextStyle(
          fontFamily: serif,
          fontSize: 28,
          fontWeight: FontWeight.w600,
          height: 34 / 28),
      titleLarge: TextStyle(
          fontFamily: sans,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          fontVariations: [FontVariation('wght', 800)],
          height: 28 / 22),
      headlineLarge: TextStyle(
        fontSize: 32,
        height: 38 / 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.1,
      ),
      bodyMedium: TextStyle(fontSize: 14, height: 20 / 14),
      labelLarge: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      labelSmall: TextStyle(
          fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: .8),
    );
    return ThemeData(
      fontFamily: sans,
      colorScheme: ColorScheme.fromSeed(seedColor: primary).copyWith(
        primary: primary,
        onPrimary: paper,
        surface: paper,
        onSurface: ink,
        onSurfaceVariant: muted,
        outlineVariant: border,
        secondaryContainer: palette.tint,
        onSecondaryContainer: primary,
        error: error,
      ),
      chipTheme: ChipThemeData(
        selectedColor: primary,
        backgroundColor: inset,
        checkmarkColor: paper,
        shape: homeLayout
            ? const StadiumBorder()
            : RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: homeLayout ? const BorderSide(color: border) : BorderSide.none,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: paper,
        border: OutlineInputBorder(borderRadius: tileRadius),
      ),
      textTheme: (homeLayout
              ? textTheme.copyWith(
                  bodyMedium: const TextStyle(fontSize: 13, height: 18 / 13))
              : textTheme)
          .apply(bodyColor: ink, displayColor: ink),
      scaffoldBackgroundColor:
          homeLayout && metal == Metal.platinum ? palette.tint : ivory,
      appBarTheme: const AppBarTheme(
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: TextStyle(
            fontFamily: sans,
            color: ink,
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 2),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: palette.tint,
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 21,
              color: states.contains(WidgetState.selected) ? primary : muted,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontFamily: sans,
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

class SuvarnaChoiceChip extends StatelessWidget {
  const SuvarnaChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.padding,
    this.labelPadding,
  });

  final Widget label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? labelPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ChoiceChip(
      label: label,
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      padding: padding,
      labelPadding: labelPadding,
      labelStyle: theme.textTheme.labelLarge?.copyWith(
        color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
      ),
    );
  }
}
