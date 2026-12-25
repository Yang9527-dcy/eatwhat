import 'dart:math' as math;
import 'dart:typed_data';

import 'package:daily/services/wallpaper_tone_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void _fillRect(Uint8List rgba, int width, int x0, int x1, int r, int g, int b) {
  for (var i = x0; i < x1; i++) {
    final index = i * 4;
    rgba[index] = r;
    rgba[index + 1] = g;
    rgba[index + 2] = b;
    rgba[index + 3] = 255;
  }
}

double _hueDistance(double a, double b) {
  final diff = (a - b).abs() % 360;
  return math.min(diff, 360 - diff);
}

void main() {
  test('extracts a vivid accent and a contrasting secondary from pixels', () {
    const width = 40;
    final rgba = Uint8List(width * 4);
    // 60% quiet blue-grey background, 25% orange accent, 15% green secondary.
    _fillRect(rgba, width, 0, 24, 130, 150, 170);
    _fillRect(rgba, width, 24, 34, 255, 140, 20);
    _fillRect(rgba, width, 34, 40, 40, 210, 120);
    final tone = WallpaperToneAnalyzer.toneFromRgba(rgba, width, 1);
    expect(tone, isNotNull);
    final accentHue = HSLColor.fromColor(Color(tone!.accentColor)).hue;
    final secondaryHue = HSLColor.fromColor(Color(tone.secondaryColor)).hue;
    final baseHue = HSLColor.fromColor(Color(tone.baseColor)).hue;
    expect(
      _hueDistance(accentHue, 28),
      lessThan(14),
      reason: 'vivid orange should win the accent vote',
    );
    expect(
      _hueDistance(secondaryHue, 150),
      lessThan(22),
      reason: 'green is the distinct second accent',
    );
    expect(_hueDistance(baseHue, 100), lessThan(180));
    expect(tone.accentColor, isNot(tone.secondaryColor));
    expect(tone.baseColor, isNot(tone.accentColor));
  });

  test('a neutral or black image has no usable hue and returns null', () {
    final grey = Uint8List(64 * 4);
    for (var i = 0; i < 64; i++) {
      grey[i * 4] = 128;
      grey[i * 4 + 1] = 128;
      grey[i * 4 + 2] = 128;
      grey[i * 4 + 3] = 255;
    }
    expect(WallpaperToneAnalyzer.toneFromRgba(grey, 64, 1), isNull);
    expect(WallpaperToneAnalyzer.toneFromRgba(Uint8List(32), 8, 1), isNull);
    expect(WallpaperToneAnalyzer.toneFromRgba(Uint8List(0), 0, 0), isNull);
  });

  test('alpha-transparent pixels are ignored', () {
    final rgba = Uint8List(40 * 4);
    for (var i = 0; i < 40; i++) {
      rgba[i * 4] = 255;
      rgba[i * 4 + 1] = 140;
      rgba[i * 4 + 2] = 20;
      rgba[i * 4 + 3] = i < 20 ? 0 : 255;
    }
    final tone = WallpaperToneAnalyzer.toneFromRgba(rgba, 40, 1);
    expect(tone, isNotNull);
    expect(
      _hueDistance(HSLColor.fromColor(Color(tone!.accentColor)).hue, 28),
      lessThan(14),
    );
  });

  test('analyzing a missing file fails softly', () async {
    expect(
      await WallpaperToneAnalyzer.analyzeFile(
        '/definitely/missing/wallpaper.jpg',
      ),
      isNull,
    );
  });
}
