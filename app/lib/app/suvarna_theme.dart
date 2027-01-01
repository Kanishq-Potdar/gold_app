import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'metal.dart';

class MetalColors {
  const MetalColors(this.foreground, this.decoration, this.tint,
      {required this.canvas,
      required this.track,
      required this.thumb,
      this.surface = SuvarnaTheme.paper,
      this.control,
      Color? outline})
      : _outline = outline;

  final Color foreground;
  final Color decoration;
  final Color tint;
  final Color canvas;
  final Color track;
  final Color thumb;
  final Color surface;
  final Color? control;
  final Color? _outline;

  Color get outline =>
      _outline ??
      Color.alphaBlend(decoration.withAlpha(100), SuvarnaTheme.border);
}

class RateStatusColors {
  const RateStatusColors(this.gain, this.gainSurface, this.loss,
      this.lossSurface, this.notice, this.noticeSurface);

  final Color gain;
  final Color gainSurface;
  final Color loss;
  final Color lossSurface;
  final Color notice;
  final Color noticeSurface;
}

abstract final class SuvarnaTheme {
  static const ivory = Color(0xFFFAF7F0);
  static const paper = Colors.white;
  static const border = Color(0xFFE8E2D5);
  static const inset = Color(0xFFF4F1EA);
  static const ink = Color(0xFF1F1B16);
  static const deepGold = Color(0xFF7D5700);
  static const muted = Color(0xFF716C62);
  static const sans = 'DM Sans';
  static const serif = 'Lora';
  static const error = Color(0xFFBA1A1A);
  static const rateUp = Color(0xFF176343);
  static const rateUpSurface = Color(0xFFE5F4EB);
  static const rateDown = Color(0xFFA92724);
  static const rateDownSurface = Color(0xFFFBE9E6);
  static const noticeTint = Color(0xFFFFF0D2);
  static const noticeInk = Color(0xFF624100);

  // Use the same foreground for prices, metal names, links and active controls.
  // The lighter accent is for ornament and borders, which carry no text.
  static const _metalColors = {
    Metal.gold: MetalColors(deepGold, Color(0xFFB8892E), Color(0xFFFBF7EE),
        canvas: ivory, track: inset, thumb: featuredGold),
    Metal.silver: MetalColors(
        Color(0xFF46515F), Color(0xFF7C8793), Color(0xFFF1F3F5),
        canvas: Color(0xFFF5F6F7),
        track: Color(0xFFE8EBEF),
        thumb: Color(0xFFDCE1E7)),
    Metal.platinum: MetalColors(
        Color(0xFF304471), Color(0xFF687FB0), Color(0xFFEAF0FA),
        canvas: Color(0xFFF0F4FB),
        track: Color(0xFFE3EBF8),
        thumb: Color(0xFFD3E0F5)),
  };

  static const _darkMetalColors = {
    Metal.gold: MetalColors(
        Color(0xFFF0C675), Color(0xFF9C793E), Color(0xFF2B2520),
        canvas: Color(0xFF141311),
        surface: Color(0xFF201E1B),
        track: Color(0xFF33302B),
        thumb: Color(0xFF473720),
        outline: Color(0xFF514841),
        control: Color(0xFF84796B)),
    Metal.silver: MetalColors(
        Color(0xFFCCD8E6), Color(0xFF768597), Color(0xFF222A33),
        canvas: Color(0xFF13161A),
        surface: Color(0xFF1D2228),
        track: Color(0xFF282F38),
        thumb: Color(0xFF3B4552),
        outline: Color(0xFF414D5A),
        control: Color(0xFF758292)),
    Metal.platinum: MetalColors(
        Color(0xFFABC4FF), Color(0xFF758CB8), Color(0xFF222B40),
        canvas: Color(0xFF121622),
        surface: Color(0xFF1B2232),
        track: Color(0xFF28334A),
        thumb: Color(0xFF35476B),
        outline: Color(0xFF3D4B65),
        control: Color(0xFF7384A4)),
  };

  static MetalColors colors(Metal metal,
          {Brightness brightness = Brightness.light}) =>
      (brightness == Brightness.dark ? _darkMetalColors : _metalColors)[metal]!;

  static MetalColors metalOf(BuildContext context, Metal metal) =>
      colors(metal, brightness: Theme.of(context).brightness);

  static RateStatusColors statusOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const RateStatusColors(
              Color(0xFF83D5AD),
              Color(0xFF21392E),
              Color(0xFFFFA4A3),
              Color(0xFF452C2D),
              Color(0xFFF7D997),
              Color(0xFF392F1E))
          : const RateStatusColors(rateUp, rateUpSurface, rateDown,
              rateDownSurface, noticeInk, noticeTint);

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

  static ThemeData forMetal(Metal metal,
      {bool homeLayout = false, Brightness brightness = Brightness.light}) {
    final palette = colors(metal, brightness: brightness);
    final primary = palette.foreground;
    final isDark = brightness == Brightness.dark;
    final body = isDark ? const Color(0xFFF5F1E9) : ink;
    final secondaryText = isDark
        ? const Color(0xFFC2BBB0)
        : metal == Metal.gold
            ? muted
            : const Color(0xFF545D6C);
    final outline = isDark ? palette.outline : border;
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
      colorScheme:
          ColorScheme.fromSeed(seedColor: primary, brightness: brightness)
              .copyWith(
        primary: primary,
        onPrimary: isDark ? palette.canvas : paper,
        surface: palette.surface,
        onSurface: body,
        onSurfaceVariant: secondaryText,
        outline: palette.control,
        outlineVariant: outline,
        surfaceContainer: palette.track,
        secondaryContainer: palette.thumb,
        onSecondaryContainer: primary,
        error: isDark ? const Color(0xFFFFA4A3) : error,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        border: OutlineInputBorder(borderRadius: tileRadius),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        modalBackgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
      ),
      textTheme: (homeLayout
              ? textTheme.copyWith(
                  bodyMedium: const TextStyle(fontSize: 13, height: 18 / 13))
              : textTheme)
          .apply(bodyColor: body, displayColor: body),
      scaffoldBackgroundColor: palette.canvas,
      appBarTheme: AppBarTheme(
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: TextStyle(
            fontFamily: sans,
            color: primary,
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
              color: states.contains(WidgetState.selected)
                  ? primary
                  : secondaryText,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontFamily: sans,
              fontSize: 11,
              color: states.contains(WidgetState.selected)
                  ? primary
                  : secondaryText,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w500,
            )),
      ),
    );
  }
}
