import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/daily_models.dart';

/// Reads a tiny decoded copy of the chosen wallpaper and extracts three seed
/// colours: the dominant atmosphere, the most appetising accent and a
/// contrasting second accent. Everything stays on-device.
class WallpaperToneAnalyzer {
  const WallpaperToneAnalyzer._();

  static Future<WallpaperTone?> analyzeFile(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 72);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final width = image.width;
      final height = image.height;
      image.dispose();
      codec.dispose();
      if (data == null) return null;
      final rgba = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      return toneFromRgba(rgba, width, height);
    } catch (_) {
      return null;
    }
  }

  /// Pure pixel analysis, exposed for unit tests. Input is tightly packed RGBA.
  static WallpaperTone? toneFromRgba(Uint8List rgba, int width, int height) {
    if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
      return null;
    }
    final buckets = List<_HueBucket>.generate(24, (_) => _HueBucket());
    var baseWeight = 0.0;
    var baseX = 0.0;
    var baseY = 0.0;
    var baseSatWeighted = 0.0;
    var colorfulWeight = 0.0;
    final stepX = math.max(1, width ~/ 72);
    final stepY = math.max(1, height ~/ 72);
    for (var y = 0; y < height; y += stepY) {
      for (var x = 0; x < width; x += stepX) {
        final i = (y * width + x) * 4;
        final a = rgba[i + 3];
        if (a < 128) continue;
        final r = rgba[i] / 255.0;
        final g = rgba[i + 1] / 255.0;
        final b = rgba[i + 2] / 255.0;
        final maxC = math.max(r, math.max(g, b));
        final minC = math.min(r, math.min(g, b));
        final delta = maxC - minC;
        if (maxC < 0.07 || delta < 0.035) continue;
        final sat = delta / maxC;
        final hue = _hueDegrees(r, g, b, maxC, delta);
        final rad = hue * math.pi / 180.0;
        final cosH = math.cos(rad);
        final sinH = math.sin(rad);

        // Dominant atmosphere: every coloured pixel votes, weighted by chroma.
        final w = 0.22 + sat;
        baseWeight += w;
        baseX += cosH * w;
        baseY += sinH * w;
        baseSatWeighted += sat * w;

        // Accent candidates: lively, well-exposed colours only.
        if (sat > 0.24 && maxC > 0.22) {
          final vibrancy =
              sat * sat * (0.35 + maxC) * (1.0 - 0.45 * (maxC - 0.58).abs());
          colorfulWeight += vibrancy;
          final bin = buckets[((hue / 15.0).floor()) % buckets.length];
          bin.weight += vibrancy;
          bin.cosSum += cosH * vibrancy;
          bin.sinSum += sinH * vibrancy;
          bin.satSum += sat * vibrancy;
          bin.valSum += maxC * vibrancy;
        }
      }
    }
    if (baseWeight <= 0 || colorfulWeight < 0.9) return null;
    final baseHue = _normalizeDegrees(
      math.atan2(baseY, baseX) * 180.0 / math.pi,
    );
    final baseSat = ((baseSatWeighted / baseWeight) * 1.3)
        .clamp(0.18, 0.62)
        .toDouble();

    _HueBucket? strongest;
    for (final bucket in buckets) {
      if (bucket.weight > 0 &&
          (strongest == null || bucket.weight > strongest.weight)) {
        strongest = bucket;
      }
    }
    if (strongest == null) return null;
    final accentHue = _normalizeDegrees(
      math.atan2(strongest.sinSum, strongest.cosSum) * 180.0 / math.pi,
    );
    final accentSat = ((strongest.satSum / strongest.weight) * 1.04)
        .clamp(0.58, 0.96)
        .toDouble();
    final accentVal = ((strongest.valSum / strongest.weight) * 1.08 + 0.08)
        .clamp(0.74, 0.96)
        .toDouble();

    _HueBucket? second;
    for (final bucket in buckets) {
      if (bucket.weight <= 0) continue;
      final bucketHue = _normalizeDegrees(
        math.atan2(bucket.sinSum, bucket.cosSum) * 180.0 / math.pi,
      );
      var distance = (bucketHue - accentHue).abs();
      if (distance > 180) distance = 360 - distance;
      if (distance < 42) continue;
      if (second == null || bucket.weight > second.weight) second = bucket;
    }
    double secondaryHue;
    double secondarySat;
    double secondaryVal;
    if (second != null) {
      secondaryHue = _normalizeDegrees(
        math.atan2(second.sinSum, second.cosSum) * 180.0 / math.pi,
      );
      secondarySat = ((second.satSum / second.weight) * 1.02)
          .clamp(0.50, 0.88)
          .toDouble();
      secondaryVal = ((second.valSum / second.weight) * 1.05 + 0.06)
          .clamp(0.68, 0.94)
          .toDouble();
    } else {
      secondaryHue = _normalizeDegrees(accentHue + 148.0);
      secondarySat = 0.58;
      secondaryVal = 0.86;
    }
    return WallpaperTone(
      baseColor: _hsvToArgb(baseHue, baseSat, 0.9),
      accentColor: _hsvToArgb(accentHue, accentSat, accentVal),
      secondaryColor: _hsvToArgb(secondaryHue, secondarySat, secondaryVal),
    );
  }

  static double _normalizeDegrees(double degrees) {
    final wrapped = degrees % 360.0;
    return wrapped < 0 ? wrapped + 360.0 : wrapped;
  }

  static double _hueDegrees(
    double r,
    double g,
    double b,
    double maxC,
    double delta,
  ) {
    double h;
    if (maxC == r) {
      h = ((g - b) / delta) % 6.0;
    } else if (maxC == g) {
      h = (b - r) / delta + 2.0;
    } else {
      h = (r - g) / delta + 4.0;
    }
    return _normalizeDegrees(h * 60.0);
  }

  static int _hsvToArgb(double hue, double sat, double val) {
    final c = val * sat;
    final hp = _normalizeDegrees(hue) / 60.0;
    final x = c * (1.0 - ((hp % 2.0) - 1.0).abs());
    double r = 0, g = 0, b = 0;
    if (hp < 1) {
      r = c;
      g = x;
    } else if (hp < 2) {
      r = x;
      g = c;
    } else if (hp < 3) {
      g = c;
      b = x;
    } else if (hp < 4) {
      g = x;
      b = c;
    } else if (hp < 5) {
      r = x;
      b = c;
    } else {
      r = c;
      b = x;
    }
    final m = val - c;
    final ri = ((r + m) * 255.0).round().clamp(0, 255);
    final gi = ((g + m) * 255.0).round().clamp(0, 255);
    final bi = ((b + m) * 255.0).round().clamp(0, 255);
    return 0xFF000000 | (ri << 16) | (gi << 8) | bi;
  }
}

class _HueBucket {
  double weight = 0;
  double cosSum = 0;
  double sinSum = 0;
  double satSum = 0;
  double valSum = 0;
}
