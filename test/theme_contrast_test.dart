import 'dart:math' as math;

import 'package:daily/models/daily_models.dart';
import 'package:daily/theme/daily_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _linear(double channel) => channel <= 0.04045
    ? channel / 12.92
    : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color c) =>
    0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b);

double contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

Color blend(Color foreground, Color background, double alpha) {
  return Color.from(
    alpha: 1,
    red: foreground.r * alpha + background.r * (1 - alpha),
    green: foreground.g * alpha + background.g * (1 - alpha),
    blue: foreground.b * alpha + background.b * (1 - alpha),
  );
}

int hslArgb(double hue, double saturation, double lightness) =>
    HSLColor.fromAHSL(1, hue % 360, saturation, lightness).toColor().toARGB32();

void main() {
  final cases = <({String name, bool night, WallpaperTone tone})>[
    (name: 'editorial day', night: false, tone: kEditorialDayTone),
    (name: 'editorial night', night: true, tone: kEditorialNightTone),
    (name: 'chrome day', night: false, tone: kChromeDayTone),
    (name: 'chrome night', night: true, tone: kChromeNightTone),
    (name: 'construct day', night: false, tone: kConstructDayTone),
    (name: 'construct night', night: true, tone: kConstructNightTone),
    (name: 'acid day', night: false, tone: kAcidDayTone),
    (name: 'acid night', night: true, tone: kAcidNightTone),
    (name: 'drape day', night: false, tone: kDrapeDayTone),
    (name: 'drape night', night: true, tone: kDrapeNightTone),
    (name: 'monolith day', night: false, tone: kMonolithDayTone),
    (name: 'monolith night', night: true, tone: kMonolithNightTone),
    for (var h = 0; h < 360; h += 15)
      (
        name: 'custom hue $h day',
        night: false,
        tone: WallpaperTone(
          baseColor: hslArgb(h.toDouble(), 0.60, 0.85),
          accentColor: hslArgb(h + 24.0, 0.90, 0.55),
          secondaryColor: hslArgb(h + 170.0, 0.70, 0.55),
        ),
      ),
    for (var h = 0; h < 360; h += 15)
      (
        name: 'custom hue $h night',
        night: true,
        tone: WallpaperTone(
          baseColor: hslArgb(h.toDouble(), 0.50, 0.22),
          accentColor: hslArgb(h + 24.0, 0.92, 0.64),
          secondaryColor: hslArgb(h + 170.0, 0.72, 0.62),
        ),
      ),
  ];

  group('日尝 wallpaper-driven palette contrast', () {
    for (final c in cases) {
      final colors = DailyColors.fromTone(night: c.night, tone: c.tone);
      final label = c.name;
      final scrim = colors.scrimColor;
      final glass = blend(colors.glassTintColor, scrim, 0.68);

      test('$label text on frosted glass and paper meets WCAG AA', () {
        expect(
          contrast(colors.ink, glass),
          greaterThanOrEqualTo(7.0),
          reason: 'ink on glass',
        );
        expect(
          contrast(colors.inkSoft, glass),
          greaterThanOrEqualTo(4.5),
          reason: 'inkSoft on glass',
        );
        expect(
          contrast(colors.accentText, glass),
          greaterThanOrEqualTo(4.5),
          reason: 'accentText on glass',
        );
        expect(
          contrast(colors.accentText, scrim),
          greaterThanOrEqualTo(4.5),
          reason: 'accentText on scrim',
        );
        expect(
          contrast(colors.ink, scrim),
          greaterThanOrEqualTo(7.0),
          reason: 'ink on scrim',
        );
        expect(
          contrast(colors.success, glass),
          greaterThanOrEqualTo(4.5),
          reason: 'success on glass',
        );
        expect(
          contrast(colors.danger, glass),
          greaterThanOrEqualTo(4.5),
          reason: 'danger on glass',
        );
        expect(
          contrast(colors.inkFaint, glass),
          greaterThanOrEqualTo(3.0),
          reason: 'inkFaint on glass',
        );
      });

      test('$label buttons and dock keep readable labels', () {
        expect(
          contrast(colors.primaryForeground, colors.primaryStart),
          greaterThanOrEqualTo(4.5),
          reason: 'primary start',
        );
        expect(
          contrast(colors.primaryForeground, colors.primaryEnd),
          greaterThanOrEqualTo(4.5),
          reason: 'primary end',
        );
        expect(
          contrast(colors.navSelectedForeground, colors.navSelected),
          greaterThanOrEqualTo(7.0),
          reason: 'dock selected',
        );
        expect(
          contrast(colors.secondaryOn, colors.secondary),
          greaterThanOrEqualTo(4.5),
          reason: 'secondary',
        );
      });

      test(
        '$label custom-photo veil keeps direct text readable over black or white photos',
        () {
          for (final photo in [
            const Color(0xFF000000),
            const Color(0xFFFFFFFF),
          ]) {
            for (final alpha in c.night ? [0.72, 0.86] : [0.68, 0.82]) {
              final bg = blend(scrim, photo, alpha);
              expect(
                contrast(colors.ink, bg),
                greaterThanOrEqualTo(4.5),
                reason: 'photo=$photo alpha=$alpha',
              );
            }
          }
        },
      );
    }

    test('all twelve dish seal colours carry dark ink above AA', () {
      for (final color in kDishColors) {
        expect(contrast(kDishInk, color), greaterThanOrEqualTo(4.5));
      }
    });

    test('mood labels stay readable in both themes', () {
      expect(kMoodStyles.length, 10);
      expect(
        kMoodStyles.map((m) => m.id),
        containsAll(['excited', 'anxious', 'sad', 'angry']),
      );
      expect(
        kMoodStyles.map((m) => m.label),
        containsAll(['兴奋', '焦虑', '悲伤', '愤怒']),
      );
      final dayColors = DailyColors.fromTone(
        night: false,
        tone: kEditorialDayTone,
      );
      final nightColors = DailyColors.fromTone(
        night: true,
        tone: kEditorialNightTone,
      );
      final dayGlass = blend(
        dayColors.glassTintColor,
        dayColors.scrimColor,
        0.68,
      );
      final nightGlass = blend(
        nightColors.glassTintColor,
        nightColors.scrimColor,
        0.68,
      );
      for (final mood in kMoodStyles) {
        final dayBg = blend(mood.fill, dayGlass, 0.42);
        final nightBg = blend(mood.fill, nightGlass, 0.16);
        expect(
          contrast(mood.dayForeground, dayBg),
          greaterThanOrEqualTo(4.5),
          reason: 'day ${mood.id}',
        );
        expect(
          contrast(mood.nightForeground, nightBg),
          greaterThanOrEqualTo(4.5),
          reason: 'night ${mood.id}',
        );
      }
    });

    test(
      'changing the wallpaper really changes glass, accent and ambient colours',
      () {
        final editorial = DailyColors.fromTone(
          night: false,
          tone: kEditorialDayTone,
        );
        final chrome = DailyColors.fromTone(night: false, tone: kChromeDayTone);
        final acid = DailyColors.fromTone(night: false, tone: kAcidDayTone);
        final blueTone = WallpaperTone(
          baseColor: hslArgb(220, 0.55, 0.85),
          accentColor: hslArgb(220, 0.9, 0.55),
          secondaryColor: hslArgb(45, 0.75, 0.55),
        );
        final blue = DailyColors.fromTone(night: false, tone: blueTone);
        expect(
          {
            editorial.glassTintColor,
            chrome.glassTintColor,
            acid.glassTintColor,
            blue.glassTintColor,
          }.length,
          4,
        );
        expect(
          {editorial.accent, chrome.accent, acid.accent, blue.accent}.length,
          4,
        );
        expect(
          {
            editorial.primaryEnd,
            chrome.primaryEnd,
            acid.primaryEnd,
            blue.primaryEnd,
          }.length,
          4,
        );
        expect(
          {
            editorial.ambientA,
            chrome.ambientA,
            acid.ambientA,
            blue.ambientA,
          }.length,
          4,
        );
        expect(HSLColor.fromColor(blue.glassTintColor).hue, closeTo(220, 12));
        expect(HSLColor.fromColor(blue.accent).hue, closeTo(220, 12));
        expect(HSLColor.fromColor(editorial.accent).hue, closeTo(8, 14));
      },
    );
  });
}
