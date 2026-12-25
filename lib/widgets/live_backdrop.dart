import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/daily_controller.dart';
import '../logic/frame_throttle.dart';
import '../models/daily_models.dart';
import '../theme/daily_theme.dart';

/// The living canvas underneath every screen: a curated wallpaper (or the
/// user's own photo under a readability veil) plus slow, drifting light pools
/// and soda bubbles. Glass surfaces above refract this exact live layer.
class LiveBackdrop extends StatefulWidget {
  const LiveBackdrop({super.key, required this.controller});

  final DailyController controller;

  @override
  State<LiveBackdrop> createState() => _LiveBackdropState();
}

class _LiveBackdropState extends State<LiveBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ambient;
  late final FrameThrottle _ambientThrottle;

  @override
  void initState() {
    super.initState();
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 44),
    );
    _ambientThrottle = FrameThrottle(_ambient);
    widget.controller.addListener(_syncAmbientPlayback);
    _syncAmbientPlayback();
  }

  bool get _showsCustomPhoto {
    final controller = widget.controller;
    return controller.backgroundId == kCustomBackgroundId &&
        controller.customBackgroundPath != null;
  }

  void _syncAmbientPlayback() {
    if (_showsCustomPhoto) {
      if (_ambient.isAnimating) _ambient.stop();
    } else if (!_ambient.isAnimating) {
      _ambient.repeat();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncAmbientPlayback);
    _ambientThrottle.dispose();
    _ambient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final colors = Theme.of(context).extension<DailyColors>()!;
    final night = controller.isNight;
    final customPath = controller.backgroundId == kCustomBackgroundId
        ? controller.customBackgroundPath
        : null;
    final preset = controller.activePreset;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final Widget wallpaper;
    if (customPath != null) {
      wallpaper = _CustomPhoto(
        key: ValueKey('custom:$customPath:$night'),
        path: customPath,
        colors: colors,
        night: night,
      );
    } else {
      wallpaper = Image.asset(
        preset.assetFor(night: night),
        key: ValueKey('preset:${preset.id}:$night'),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (context, error, stack) =>
            ColoredBox(color: colors.scrimColor),
      );
    }

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: AnimatedSwitcher(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 760),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final curved = CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                  reverseCurve: Curves.easeInCubic,
                );
                return FadeTransition(
                  opacity: curved,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 1.06, end: 1.0).animate(curved),
                    child: child,
                  ),
                );
              },
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: wallpaper,
            ),
          ),
          // Preset-only atmosphere: drifting orbs, ribbons and soda bubbles
          // belong to the curated artwork. A personal photo is shown clean,
          // with only its readability veil and palette-derived glass above.
          if (customPath == null)
            CustomPaint(
              key: const ValueKey('preset-ambient-atmosphere'),
              painter: AmbientPainter(
                animation: _ambientThrottle,
                energy: controller.spinEnergy,
                colors: colors,
                night: night,
                reduceMotion: reduceMotion,
              ),
              size: Size.infinite,
            ),
        ],
      ),
    );
  }
}

class _CustomPhoto extends StatelessWidget {
  const _CustomPhoto({
    super.key,
    required this.path,
    required this.colors,
    required this.night,
  });

  final String path;
  final DailyColors colors;
  final bool night;

  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset(
      kBackgroundPresets.first.assetFor(night: night),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      filterQuality: FilterQuality.medium,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          File(path),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: 1440,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stack) => fallback,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                colors.scrimColor.withValues(alpha: night ? 0.86 : 0.82),
                colors.scrimColor.withValues(alpha: night ? 0.72 : 0.68),
                colors.scrimColor.withValues(alpha: night ? 0.82 : 0.78),
              ],
              stops: const [0.0, 0.48, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}

class AmbientPainter extends CustomPainter {
  AmbientPainter({
    required this.animation,
    required this.energy,
    required this.colors,
    required this.night,
    required this.reduceMotion,
  }) : super(repaint: animation);

  final ValueListenable<double> animation;
  final ValueListenable<double> energy;
  final DailyColors colors;
  final bool night;
  final bool reduceMotion;

  static double _hash(int n) {
    final x = math.sin(n * 127.1 + 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  void _orb(
    Canvas canvas,
    Size size,
    Offset center,
    double radius,
    Color color,
    double alpha,
  ) {
    if (alpha <= 0.002) return;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: alpha * 0.55),
          color.withValues(alpha: alpha * 0.16),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.36, 0.68, 1.0],
      ).createShader(rect);
    canvas.drawCircle(center, radius, paint);
  }

  void _paintRibbon(
    Canvas canvas,
    Size size,
    double baseY,
    double amplitude,
    double thickness,
    double shift,
    Color from,
    Color to,
    double alpha,
  ) {
    final w = size.width;
    final h = size.height;
    final top = <Offset>[];
    final bottom = <Offset>[];
    const segments = 34;
    for (var i = 0; i <= segments; i++) {
      final u = i / segments;
      final x = u * w;
      final wave =
          math.sin(u * math.pi * 2.0 + shift) * amplitude * h +
          math.sin(u * math.pi * 3.4 - shift * 0.7) * amplitude * h * 0.32;
      final y = baseY * h + wave;
      final half =
          thickness * h * (0.32 + 0.68 * math.sin(math.pi * u).clamp(0.0, 1.0));
      top.add(Offset(x, y - half * 0.45));
      bottom.add(Offset(x, y + half * 0.55));
    }
    final path = Path()..moveTo(top.first.dx, top.first.dy);
    for (final p in top.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    for (final p in bottom.reversed) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    final rect = Rect.fromLTWH(
      0,
      baseY * h - amplitude * h - thickness * h,
      w,
      amplitude * h * 2 + thickness * h * 2,
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: [
            from.withValues(alpha: 0.0),
            from.withValues(alpha: alpha),
            to.withValues(alpha: alpha * 0.92),
            to.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.22, 0.78, 1.0],
        ).createShader(rect),
    );
    // A hairline of light along the crest makes the ribbon read as liquid glass.
    final crest = Path()..moveTo(top.first.dx, top.first.dy + 1.0);
    for (final p in top.skip(1)) {
      crest.lineTo(p.dx, p.dy + 1.0);
    }
    canvas.drawPath(
      crest,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..shader = LinearGradient(
          colors: [
            colors.glassSpecular.withValues(alpha: 0.0),
            colors.glassSpecular.withValues(alpha: alpha * 1.25),
            colors.glassSpecular.withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final e = energy.value.clamp(0.0, 1.0);
    final phase =
        (reduceMotion ? 0.14 : animation.value) *
        math.pi *
        2.0 *
        (1.0 + e * 1.15);
    final w = size.width;
    final h = size.height;
    final boost = night ? 1.0 : 0.86;

    _orb(
      canvas,
      size,
      Offset(
        w * (0.78 + 0.10 * math.sin(phase * 0.37)),
        h * (0.15 + 0.05 * math.cos(phase * 0.29)),
      ),
      w * (0.58 + 0.04 * math.sin(phase * 0.23)),
      colors.ambientA,
      (0.15 + e * 0.06) * boost,
    );
    _orb(
      canvas,
      size,
      Offset(
        w * (0.14 + 0.11 * math.sin(phase * 0.31 + 1.4)),
        h * (0.46 + 0.06 * math.cos(phase * 0.27 + 0.6)),
      ),
      w * (0.54 + 0.04 * math.cos(phase * 0.21)),
      colors.ambientB,
      (0.105 + e * 0.04) * boost,
    );
    _orb(
      canvas,
      size,
      Offset(
        w * (0.76 + 0.12 * math.cos(phase * 0.29 + 2.0)),
        h * (0.83 + 0.045 * math.sin(phase * 0.33 + 0.5)),
      ),
      w * (0.54 + 0.05 * math.sin(phase * 0.19 + 1.0)),
      colors.ambientC,
      (0.125 + e * 0.045) * boost,
    );

    // Two slow, translucent streams of colour drift behind the glass. Because
    // they are part of the backdrop, the refracted cards and dock bend them.
    final streamBoost = night ? 1.0 : 0.82;
    _paintRibbon(
      canvas,
      size,
      0.735,
      0.036 + e * 0.006,
      0.16,
      phase * 0.34 + 0.4,
      colors.ambientA,
      colors.ambientB,
      (0.105 + e * 0.035) * streamBoost,
    );
    _paintRibbon(
      canvas,
      size,
      0.865,
      0.027 + e * 0.005,
      0.125,
      -phase * 0.29 + 1.7,
      colors.ambientB,
      colors.ambientC,
      (0.085 + e * 0.03) * streamBoost,
    );

    // Soda bubbles: mostly transparent, a thin warm rim and a tiny highlight.
    final bubbleCount = 18;
    final rimPaint = Paint()..style = PaintingStyle.stroke;
    final fillPaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < bubbleCount; i++) {
      final seedA = _hash(i * 3 + 1);
      final seedB = _hash(i * 3 + 2);
      final seedC = _hash(i * 3 + 3);
      final radius = 2.0 + seedC * seedC * 8.0;
      final speed = 0.035 + seedB * 0.045 + e * 0.025;
      final travel = (phase / (math.pi * 2)) * speed + seedA;
      final wrapped = (travel + 0.15) % 1.15;
      final y = h * (1.08 - wrapped);
      final x = w * seedB + math.sin(travel * 13.0 + i) * (8.0 + seedA * 12.0);
      final center = Offset(x, y);
      final alpha = (night ? 0.20 : 0.24) + seedC * 0.20 + e * 0.08;
      final bubbleColor = night ? colors.glassSpecular : Colors.white;
      fillPaint.color = bubbleColor.withValues(alpha: alpha * 0.12);
      canvas.drawCircle(center, radius, fillPaint);
      rimPaint
        ..strokeWidth = radius > 6 ? 1.15 : 0.9
        ..color = bubbleColor.withValues(alpha: alpha * (night ? 0.68 : 0.82));
      canvas.drawCircle(center, radius, rimPaint);
      // Highlight crescent on the upper-left of each bubble.
      final hiRect = Rect.fromCircle(center: center, radius: radius);
      final hiPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, radius * 0.16)
        ..strokeCap = StrokeCap.round
        ..color = bubbleColor.withValues(alpha: alpha * (night ? 0.85 : 0.95));
      canvas.drawArc(
        hiRect.deflate(radius * 0.24),
        math.pi * 1.06,
        math.pi * 0.46,
        false,
        hiPaint,
      );
      if (radius > 5.2) {
        fillPaint.color = bubbleColor.withValues(alpha: alpha * 0.75);
        canvas.drawCircle(
          center + Offset(-radius * 0.30, -radius * 0.34),
          math.max(0.8, radius * 0.10),
          fillPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant AmbientPainter oldDelegate) {
    return oldDelegate.night != night ||
        oldDelegate.colors != colors ||
        oldDelegate.animation != animation ||
        oldDelegate.energy != energy ||
        oldDelegate.reduceMotion != reduceMotion;
  }
}
