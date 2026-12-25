import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/daily_models.dart';

/// Semantic colour tokens for 日尝. Every screen reads these instead of
/// hard-coding a palette, so day / night switch together in one motion.
@immutable
class DailyColors extends ThemeExtension<DailyColors> {
  const DailyColors({
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.accent,
    required this.accentDeep,
    required this.accentText,
    required this.accentOn,
    required this.secondary,
    required this.secondaryOn,
    required this.warm,
    required this.danger,
    required this.success,
    required this.glassTintColor,
    required this.glassSpecular,
    required this.glassWarmRim,
    required this.glassShadow,
    required this.divider,
    required this.fieldFill,
    required this.sheetBackground,
    required this.sheetBorder,
    required this.navTintColor,
    required this.navSelected,
    required this.navSelectedForeground,
    required this.navUnselected,
    required this.primaryStart,
    required this.primaryEnd,
    required this.primaryForeground,
    required this.primaryGlow,
    required this.ambientA,
    required this.ambientB,
    required this.ambientC,
    required this.scrimColor,
    required this.customScrim,
    required this.switchOff,
  });

  final Color ink;
  final Color inkSoft;
  final Color inkFaint;
  final Color accent;
  final Color accentDeep;
  final Color accentText;
  final Color accentOn;
  final Color secondary;
  final Color secondaryOn;
  final Color warm;
  final Color danger;
  final Color success;
  final Color glassTintColor;
  final Color glassSpecular;
  final Color glassWarmRim;
  final Color glassShadow;
  final Color divider;
  final Color fieldFill;
  final Color sheetBackground;
  final Color sheetBorder;
  final Color navTintColor;
  final Color navSelected;
  final Color navSelectedForeground;
  final Color navUnselected;
  final Color primaryStart;
  final Color primaryEnd;
  final Color primaryForeground;
  final Color primaryGlow;
  final Color ambientA;
  final Color ambientB;
  final Color ambientC;
  final Color scrimColor;
  final Color customScrim;
  final Color switchOff;

  /// Turns a wallpaper's three seed colours into a complete, contrast-safe
  /// palette. Glass, buttons, dock, ambient light and paper all follow the
  /// wallpaper; day and night only change the lightness/atmosphere.
  factory DailyColors.fromTone({
    required bool night,
    required WallpaperTone tone,
  }) {
    final base = HSLColor.fromColor(Color(tone.baseColor));
    final accent = HSLColor.fromColor(Color(tone.accentColor));
    final second = HSLColor.fromColor(Color(tone.secondaryColor));
    final hb = base.hue;
    final ha = accent.hue;
    final hs = second.hue;
    final sb = base.saturation;
    final sa = accent.saturation;
    final ss = second.saturation;
    Color hsl(double h, double s, double l) => HSLColor.fromAHSL(
      1.0,
      h % 360.0,
      s.clamp(0.0, 1.0),
      l.clamp(0.0, 1.0),
    ).toColor();
    Color a(Color c, double alpha) => c.withValues(alpha: alpha);
    double ratio(Color x, Color y) {
      final lx = x.computeLuminance();
      final ly = y.computeLuminance();
      return (math.max(lx, ly) + 0.05) / (math.min(lx, ly) + 0.05);
    }

    // Keep the hue vivid while picking the lightest/darkest value that still
    // clears the contrast target. Yellow, red and blue have very different
    // luminance at the same HSL lightness, so a single fixed number would fail.
    Color adaptiveDark(
      double h,
      double s,
      double lo,
      double hi,
      List<(Color, double)> targets,
    ) {
      for (var i = 0; i < 100; i++) {
        final candidate = hsl(h, s, hi - (hi - lo) * i / 99.0);
        if (targets.every((t) => ratio(candidate, t.$1) >= t.$2)) {
          return candidate;
        }
      }
      return hsl(h, s, lo);
    }

    Color adaptiveLight(
      double h,
      double s,
      double lo,
      double hi,
      List<(Color, double)> targets,
    ) {
      for (var i = 0; i < 100; i++) {
        final candidate = hsl(h, s, lo + (hi - lo) * i / 99.0);
        if (targets.every((t) => ratio(candidate, t.$1) >= t.$2)) {
          return candidate;
        }
      }
      return hsl(h, s, hi);
    }

    if (!night) {
      final glassTint = hsl(hb, (sb * 0.58).clamp(0.22, 0.42), 0.965);
      final scrim = hsl(hb, (sb * 0.48).clamp(0.20, 0.42), 0.935);
      final ink = hsl(hb, (sb * 0.34).clamp(0.18, 0.30), 0.16);
      final inkSoft = hsl(hb, (sb * 0.42).clamp(0.22, 0.38), 0.35);
      final inkFaint = adaptiveDark(
        hb,
        (sb * 0.34).clamp(0.16, 0.30),
        0.28,
        0.55,
        [(glassTint, 3.3)],
      );
      final accentColor = hsl(ha, sa.clamp(0.64, 0.94), 0.53);
      final accentDeep = hsl(ha, sa.clamp(0.62, 0.92), 0.42);
      final accentText = adaptiveDark(
        ha,
        (sa * 0.92).clamp(0.60, 0.86),
        0.12,
        0.46,
        [(glassTint, 4.8), (scrim, 4.8)],
      );
      final primaryStart = hsl(ha, sa.clamp(0.66, 0.95), 0.80);
      final primaryEnd = hsl(ha, sa.clamp(0.64, 0.92), 0.72);
      final primaryForeground = hsl(ha, 0.30, 0.075);
      const secondaryOn = Color(0xFFFFF9EE);
      final secondary = adaptiveDark(
        hs,
        (ss * 0.82).clamp(0.46, 0.68),
        0.15,
        0.44,
        [(glassTint, 4.8), (secondaryOn, 4.8)],
      );
      final warmRim = hsl(ha, sa.clamp(0.68, 0.95), 0.76);
      final navSelected = hsl(ha, (sa * 0.55).clamp(0.22, 0.38), 0.155);
      return DailyColors(
        ink: ink,
        inkSoft: inkSoft,
        inkFaint: inkFaint,
        accent: accentColor,
        accentDeep: accentDeep,
        accentText: accentText,
        accentOn: primaryForeground,
        secondary: secondary,
        secondaryOn: secondaryOn,
        warm: hsl(ha, sa.clamp(0.70, 0.95), 0.78),
        danger: const Color(0xFFB9342A),
        success: secondary,
        glassTintColor: glassTint,
        glassSpecular: Colors.white,
        glassWarmRim: warmRim,
        glassShadow: hsl(hb, (sb * 0.55).clamp(0.25, 0.45), 0.25),
        divider: a(ink, 0.10),
        fieldFill: const Color(0x75FFFFFF),
        sheetBackground: hsl(hb, (sb * 0.42).clamp(0.16, 0.30), 0.96),
        sheetBorder: const Color(0xCCFFFFFF),
        navTintColor: hsl(hb, (sb * 0.52).clamp(0.20, 0.38), 0.96),
        navSelected: navSelected,
        navSelectedForeground: hsl(ha, 0.22, 0.965),
        navUnselected: a(ink, 0.70),
        primaryStart: primaryStart,
        primaryEnd: primaryEnd,
        primaryForeground: primaryForeground,
        primaryGlow: a(hsl(ha, sa.clamp(0.64, 0.92), 0.60), 0.30),
        ambientA: hsl(ha, sa.clamp(0.72, 0.95), 0.64),
        ambientB: hsl(hs, ss.clamp(0.55, 0.9), 0.66),
        ambientC: hsl((ha + 38) % 360, (sa * 0.9).clamp(0.55, 0.9), 0.72),
        scrimColor: scrim,
        customScrim: a(scrim, 0.70),
        switchOff: a(ink, 0.14),
      );
    }

    final glassTint = hsl(hb, (sb * 0.95).clamp(0.26, 0.44), 0.155);
    final scrim = hsl(hb, (sb * 0.82).clamp(0.26, 0.42), 0.10);
    final ink = hsl(hb, (sb * 0.36).clamp(0.15, 0.30), 0.94);
    final inkSoft = hsl(hb, (sb * 0.36).clamp(0.14, 0.26), 0.82);
    final inkFaint = adaptiveLight(
      hb,
      (sb * 0.32).clamp(0.14, 0.24),
      0.45,
      0.78,
      [(glassTint, 4.8)],
    );
    final accentColor = hsl(ha, sa.clamp(0.68, 0.94), 0.72);
    final accentDeep = hsl(ha, sa.clamp(0.66, 0.92), 0.63);
    final accentText = adaptiveLight(
      ha,
      (sa * 0.82).clamp(0.62, 0.90),
      0.55,
      0.92,
      [(glassTint, 4.8), (scrim, 4.8)],
    );
    final primaryStart = hsl(ha, sa.clamp(0.66, 0.94), 0.82);
    final primaryEnd = hsl(ha, sa.clamp(0.64, 0.92), 0.72);
    final primaryForeground = hsl(ha, 0.30, 0.075);
    final secondaryOn = hsl(hs, 0.38, 0.09);
    final secondary = adaptiveLight(hs, ss.clamp(0.52, 0.78), 0.45, 0.90, [
      (glassTint, 4.8),
      (secondaryOn, 4.8),
    ]);
    final specular = hsl(hb, (sb * 0.36).clamp(0.12, 0.30), 0.93);
    final warmRim = hsl(ha, sa.clamp(0.66, 0.92), 0.75);
    final navForeground = hsl(ha, 0.35, 0.09);
    final navSelected = adaptiveLight(ha, sa.clamp(0.64, 0.90), 0.65, 0.90, [
      (navForeground, 7.2),
    ]);
    return DailyColors(
      ink: ink,
      inkSoft: inkSoft,
      inkFaint: inkFaint,
      accent: accentColor,
      accentDeep: accentDeep,
      accentText: accentText,
      accentOn: primaryForeground,
      secondary: secondary,
      secondaryOn: secondaryOn,
      warm: hsl(ha, sa.clamp(0.68, 0.92), 0.80),
      danger: const Color(0xFFFF9B90),
      success: secondary,
      glassTintColor: glassTint,
      glassSpecular: specular,
      glassWarmRim: warmRim,
      glassShadow: Colors.black,
      divider: a(ink, 0.13),
      fieldFill: a(ink, 0.08),
      sheetBackground: hsl(hb, (sb * 0.82).clamp(0.24, 0.40), 0.115),
      sheetBorder: a(specular, 0.24),
      navTintColor: hsl(hb, (sb * 0.90).clamp(0.24, 0.42), 0.14),
      navSelected: navSelected,
      navSelectedForeground: navForeground,
      navUnselected: a(ink, 0.72),
      primaryStart: primaryStart,
      primaryEnd: primaryEnd,
      primaryForeground: primaryForeground,
      primaryGlow: a(hsl(ha, sa.clamp(0.64, 0.90), 0.68), 0.24),
      ambientA: hsl(ha, sa.clamp(0.72, 0.95), 0.66),
      ambientB: hsl(hs, ss.clamp(0.55, 0.86), 0.68),
      ambientC: hsl((ha + 38) % 360, (sa * 0.9).clamp(0.55, 0.9), 0.72),
      scrimColor: scrim,
      customScrim: a(scrim, 0.72),
      switchOff: a(ink, 0.18),
    );
  }

  static const DailyColors day = DailyColors(
    ink: Color(0xFF34211B),
    inkSoft: Color(0xFF72544A),
    inkFaint: Color(0xFF9C8176),
    accent: Color(0xFFF0673F),
    accentDeep: Color(0xFFD94B2C),
    accentText: Color(0xFFB23A1F),
    accentOn: Color(0xFF2B1612),
    secondary: Color(0xFF2F7F68),
    secondaryOn: Color(0xFFFFF9EE),
    warm: Color(0xFFFFD18A),
    danger: Color(0xFFB9342A),
    success: Color(0xFF28755E),
    glassTintColor: Color(0xFFFFF9EF),
    glassSpecular: Color(0xFFFFFFFF),
    glassWarmRim: Color(0xFFFFB37A),
    glassShadow: Color(0xFF7A361E),
    divider: Color(0x1A34211B),
    fieldFill: Color(0x75FFFFFF),
    sheetBackground: Color(0xFFFBF2E7),
    sheetBorder: Color(0xCCFFFFFF),
    navTintColor: Color(0xFFFFF6E9),
    navSelected: Color(0xFF34211B),
    navSelectedForeground: Color(0xFFFFF5E4),
    navUnselected: Color(0xB334211B),
    primaryStart: Color(0xFFFFAA66),
    primaryEnd: Color(0xFFFF7C55),
    primaryForeground: Color(0xFF2D1713),
    primaryGlow: Color(0x52FF8A5C),
    ambientA: Color(0xFFFFB55F),
    ambientB: Color(0xFFFF839A),
    ambientC: Color(0xFF79CDA5),
    scrimColor: Color(0xFFFFF0DC),
    customScrim: Color(0xADFFF2DF),
    switchOff: Color(0x2434211B),
  );

  static const DailyColors night = DailyColors(
    ink: Color(0xFFFFF1E2),
    inkSoft: Color(0xFFD8BEB8),
    inkFaint: Color(0xFFA88E90),
    accent: Color(0xFFFFAA70),
    accentDeep: Color(0xFFFF865C),
    accentText: Color(0xFFFFC08A),
    accentOn: Color(0xFF2B1612),
    secondary: Color(0xFF8EE0B7),
    secondaryOn: Color(0xFF13251E),
    warm: Color(0xFFFFD18A),
    danger: Color(0xFFFF9B90),
    success: Color(0xFF8FE0B7),
    glassTintColor: Color(0xFF321C2B),
    glassSpecular: Color(0xFFFFE8D4),
    glassWarmRim: Color(0xFFFF9A74),
    glassShadow: Color(0xFF000000),
    divider: Color(0x21FFF2E0),
    fieldFill: Color(0x14FFF5E6),
    sheetBackground: Color(0xFF261520),
    sheetBorder: Color(0x38FFE4D0),
    navTintColor: Color(0xFF2C1827),
    navSelected: Color(0xFFFFB471),
    navSelectedForeground: Color(0xFF2A1714),
    navUnselected: Color(0xB3FFF1E2),
    primaryStart: Color(0xFFFFC17D),
    primaryEnd: Color(0xFFFFA164),
    primaryForeground: Color(0xFF2B1715),
    primaryGlow: Color(0x3DFF9A5A),
    ambientA: Color(0xFFFF8A5A),
    ambientB: Color(0xFFE2629A),
    ambientC: Color(0xFF54C7A1),
    scrimColor: Color(0xFF190F1C),
    customScrim: Color(0xB3221420),
    switchOff: Color(0x2EFFF1E2),
  );

  @override
  DailyColors copyWith({
    Color? ink,
    Color? inkSoft,
    Color? inkFaint,
    Color? accent,
    Color? accentDeep,
    Color? accentText,
    Color? accentOn,
    Color? secondary,
    Color? secondaryOn,
    Color? warm,
    Color? danger,
    Color? success,
    Color? glassTintColor,
    Color? glassSpecular,
    Color? glassWarmRim,
    Color? glassShadow,
    Color? divider,
    Color? fieldFill,
    Color? sheetBackground,
    Color? sheetBorder,
    Color? navTintColor,
    Color? navSelected,
    Color? navSelectedForeground,
    Color? navUnselected,
    Color? primaryStart,
    Color? primaryEnd,
    Color? primaryForeground,
    Color? primaryGlow,
    Color? ambientA,
    Color? ambientB,
    Color? ambientC,
    Color? scrimColor,
    Color? customScrim,
    Color? switchOff,
  }) {
    return DailyColors(
      ink: ink ?? this.ink,
      inkSoft: inkSoft ?? this.inkSoft,
      inkFaint: inkFaint ?? this.inkFaint,
      accent: accent ?? this.accent,
      accentDeep: accentDeep ?? this.accentDeep,
      accentText: accentText ?? this.accentText,
      accentOn: accentOn ?? this.accentOn,
      secondary: secondary ?? this.secondary,
      secondaryOn: secondaryOn ?? this.secondaryOn,
      warm: warm ?? this.warm,
      danger: danger ?? this.danger,
      success: success ?? this.success,
      glassTintColor: glassTintColor ?? this.glassTintColor,
      glassSpecular: glassSpecular ?? this.glassSpecular,
      glassWarmRim: glassWarmRim ?? this.glassWarmRim,
      glassShadow: glassShadow ?? this.glassShadow,
      divider: divider ?? this.divider,
      fieldFill: fieldFill ?? this.fieldFill,
      sheetBackground: sheetBackground ?? this.sheetBackground,
      sheetBorder: sheetBorder ?? this.sheetBorder,
      navTintColor: navTintColor ?? this.navTintColor,
      navSelected: navSelected ?? this.navSelected,
      navSelectedForeground:
          navSelectedForeground ?? this.navSelectedForeground,
      navUnselected: navUnselected ?? this.navUnselected,
      primaryStart: primaryStart ?? this.primaryStart,
      primaryEnd: primaryEnd ?? this.primaryEnd,
      primaryForeground: primaryForeground ?? this.primaryForeground,
      primaryGlow: primaryGlow ?? this.primaryGlow,
      ambientA: ambientA ?? this.ambientA,
      ambientB: ambientB ?? this.ambientB,
      ambientC: ambientC ?? this.ambientC,
      scrimColor: scrimColor ?? this.scrimColor,
      customScrim: customScrim ?? this.customScrim,
      switchOff: switchOff ?? this.switchOff,
    );
  }

  @override
  DailyColors lerp(covariant ThemeExtension<DailyColors>? other, double t) {
    if (other is! DailyColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return DailyColors(
      ink: c(ink, other.ink),
      inkSoft: c(inkSoft, other.inkSoft),
      inkFaint: c(inkFaint, other.inkFaint),
      accent: c(accent, other.accent),
      accentDeep: c(accentDeep, other.accentDeep),
      accentText: c(accentText, other.accentText),
      accentOn: c(accentOn, other.accentOn),
      secondary: c(secondary, other.secondary),
      secondaryOn: c(secondaryOn, other.secondaryOn),
      warm: c(warm, other.warm),
      danger: c(danger, other.danger),
      success: c(success, other.success),
      glassTintColor: c(glassTintColor, other.glassTintColor),
      glassSpecular: c(glassSpecular, other.glassSpecular),
      glassWarmRim: c(glassWarmRim, other.glassWarmRim),
      glassShadow: c(glassShadow, other.glassShadow),
      divider: c(divider, other.divider),
      fieldFill: c(fieldFill, other.fieldFill),
      sheetBackground: c(sheetBackground, other.sheetBackground),
      sheetBorder: c(sheetBorder, other.sheetBorder),
      navTintColor: c(navTintColor, other.navTintColor),
      navSelected: c(navSelected, other.navSelected),
      navSelectedForeground: c(
        navSelectedForeground,
        other.navSelectedForeground,
      ),
      navUnselected: c(navUnselected, other.navUnselected),
      primaryStart: c(primaryStart, other.primaryStart),
      primaryEnd: c(primaryEnd, other.primaryEnd),
      primaryForeground: c(primaryForeground, other.primaryForeground),
      primaryGlow: c(primaryGlow, other.primaryGlow),
      ambientA: c(ambientA, other.ambientA),
      ambientB: c(ambientB, other.ambientB),
      ambientC: c(ambientC, other.ambientC),
      scrimColor: c(scrimColor, other.scrimColor),
      customScrim: c(customScrim, other.customScrim),
      switchOff: c(switchOff, other.switchOff),
    );
  }
}

ThemeData buildDailyTheme({
  required bool night,
  WallpaperTone tone = kDefaultTone,
}) {
  final colors = DailyColors.fromTone(night: night, tone: tone);
  final brightness = night ? Brightness.dark : Brightness.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: colors.accent,
    onPrimary: colors.accentOn,
    secondary: colors.secondary,
    onSecondary: colors.secondaryOn,
    error: colors.danger,
    onError: night ? const Color(0xFF2B1012) : Colors.white,
    surface: colors.sheetBackground,
    onSurface: colors.ink,
    surfaceContainerHighest: colors.fieldFill,
    onSurfaceVariant: colors.inkSoft,
    outline: colors.inkFaint,
    outlineVariant: colors.divider,
    shadow: colors.glassShadow,
    scrim: Colors.black,
    inverseSurface: colors.ink,
    onInverseSurface: colors.scrimColor,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Manrope',
    scaffoldBackgroundColor: Colors.transparent,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    extensions: <ThemeExtension<dynamic>>[colors],
  );
  final serif = 'NotoSerifSC';
  final textTheme = base.textTheme.copyWith(
    displayLarge: TextStyle(
      fontFamily: serif,
      fontSize: 40,
      fontWeight: FontWeight.w700,
      height: 1.18,
      letterSpacing: -0.6,
      color: colors.ink,
    ),
    displayMedium: TextStyle(
      fontFamily: serif,
      fontSize: 36,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: -0.4,
      color: colors.ink,
    ),
    headlineLarge: TextStyle(
      fontFamily: serif,
      fontSize: 32,
      fontWeight: FontWeight.w700,
      height: 1.24,
      letterSpacing: -0.2,
      color: colors.ink,
    ),
    headlineMedium: TextStyle(
      fontFamily: serif,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      height: 1.28,
      letterSpacing: -0.1,
      color: colors.ink,
    ),
    headlineSmall: TextStyle(
      fontFamily: serif,
      fontSize: 24,
      fontWeight: FontWeight.w700,
      height: 1.32,
      color: colors.ink,
    ),
    titleLarge: TextStyle(
      fontFamily: serif,
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.34,
      color: colors.ink,
    ),
    titleMedium: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w700,
      height: 1.4,
      color: colors.ink,
    ),
    titleSmall: TextStyle(
      fontSize: 14.5,
      fontWeight: FontWeight.w700,
      height: 1.4,
      color: colors.ink,
    ),
    bodyLarge: TextStyle(
      fontSize: 15.5,
      fontWeight: FontWeight.w400,
      height: 1.68,
      color: colors.ink,
    ),
    bodyMedium: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.62,
      color: colors.inkSoft,
    ),
    bodySmall: TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w400,
      height: 1.5,
      color: colors.inkSoft,
    ),
    labelLarge: TextStyle(
      fontSize: 14.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.1,
      color: colors.ink,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
      color: colors.ink,
    ),
    labelSmall: TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.2,
      color: colors.inkSoft,
    ),
  );
  return base.copyWith(
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    iconTheme: IconThemeData(color: colors.ink, size: 24),
    dividerTheme: DividerThemeData(
      color: colors.divider,
      thickness: 1,
      space: 1,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.accent,
      selectionColor: colors.accent.withValues(alpha: 0.28),
      selectionHandleColor: colors.accent,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: night
          ? const Color(0xFFFFF0DF)
          : const Color(0xFF34211B),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      contentTextStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: night ? const Color(0xFF2A1714) : const Color(0xFFFFF5E5),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: colors.ink,
        borderRadius: BorderRadius.circular(12),
      ),
      textStyle: TextStyle(
        color: colors.scrimColor,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class MoodStyle {
  const MoodStyle({
    required this.id,
    required this.label,
    required this.icon,
    required this.fill,
    required this.dayForeground,
    required this.nightForeground,
  });

  final String id;
  final String label;
  final IconData icon;
  final Color fill;
  final Color dayForeground;
  final Color nightForeground;

  Color foreground({required bool night}) =>
      night ? nightForeground : dayForeground;
}

const List<MoodStyle> kMoodStyles = [
  MoodStyle(
    id: 'calm',
    label: '平静',
    icon: Icons.spa_rounded,
    fill: Color(0xFFA8E2CC),
    dayForeground: Color(0xFF236957),
    nightForeground: Color(0xFFA4E8D1),
  ),
  MoodStyle(
    id: 'happy',
    label: '开心',
    icon: Icons.wb_sunny_rounded,
    fill: Color(0xFFFFD27A),
    dayForeground: Color(0xFF8E470E),
    nightForeground: Color(0xFFFFD891),
  ),
  MoodStyle(
    id: 'excited',
    label: '兴奋',
    icon: Icons.auto_awesome_rounded,
    fill: Color(0xFFFFB38A),
    dayForeground: Color(0xFF8A3B17),
    nightForeground: Color(0xFFFFD0B0),
  ),
  MoodStyle(
    id: 'full',
    label: '充实',
    icon: Icons.local_fire_department_rounded,
    fill: Color(0xFFFF9C85),
    dayForeground: Color(0xFF9A321D),
    nightForeground: Color(0xFFFFB9A5),
  ),
  MoodStyle(
    id: 'cozy',
    label: '松弛',
    icon: Icons.self_improvement_rounded,
    fill: Color(0xFFCBB8F0),
    dayForeground: Color(0xFF5C428E),
    nightForeground: Color(0xFFE2CFFF),
  ),
  MoodStyle(
    id: 'missing',
    label: '想念',
    icon: Icons.favorite_rounded,
    fill: Color(0xFFF5B0CA),
    dayForeground: Color(0xFF8B3155),
    nightForeground: Color(0xFFFFC6DC),
  ),
  MoodStyle(
    id: 'tired',
    label: '有点累',
    icon: Icons.nights_stay_rounded,
    fill: Color(0xFFA9C7E8),
    dayForeground: Color(0xFF325A7E),
    nightForeground: Color(0xFFC1DDF8),
  ),
  MoodStyle(
    id: 'anxious',
    label: '焦虑',
    icon: Icons.waves_rounded,
    fill: Color(0xFFB9C8E8),
    dayForeground: Color(0xFF3F568A),
    nightForeground: Color(0xFFC9D9FF),
  ),
  MoodStyle(
    id: 'sad',
    label: '悲伤',
    icon: Icons.sentiment_dissatisfied_rounded,
    fill: Color(0xFF9FB9D6),
    dayForeground: Color(0xFF284B6E),
    nightForeground: Color(0xFFBBD8F2),
  ),
  MoodStyle(
    id: 'angry',
    label: '愤怒',
    icon: Icons.bolt_rounded,
    fill: Color(0xFFFF927F),
    dayForeground: Color(0xFF8A281C),
    nightForeground: Color(0xFFFFB7A8),
  ),
];

MoodStyle moodStyleFor(String id) {
  for (final mood in kMoodStyles) {
    if (mood.id == id) return mood;
  }
  return kMoodStyles.first;
}

/// The twelve fruit-market pastels used by the wheel, dish seals and meal dots.
const List<Color> kDishColors = [
  Color(0xFFFFC078),
  Color(0xFFFF9F8C),
  Color(0xFFFFE28F),
  Color(0xFFCBE39B),
  Color(0xFFA9E2CB),
  Color(0xFFA6DCEB),
  Color(0xFFB7C8F0),
  Color(0xFFD7BBEA),
  Color(0xFFF3B6D0),
  Color(0xFFFFD0AE),
  Color(0xFFFF8F9D),
  Color(0xFFF2E2C4),
];

const Color kDishInk = Color(0xFF332019);

Color dishColor(int index) =>
    kDishColors[((index % kDishColors.length) + kDishColors.length) %
        kDishColors.length];
