import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../models/daily_models.dart';
import '../theme/daily_theme.dart';
import 'liquid_glass.dart';

/// Rasterises the wheel once into a physical-resolution texture. Rotating a
/// single textured quad is dramatically cheaper than re-recording 128 wedges,
/// rim ticks, gradients and labels on every vsync — especially on a 120 Hz
/// panel. The texture is rebuilt only when dishes, palette, theme or size
/// change.
class WheelTexture extends StatefulWidget {
  const WheelTexture({
    super.key,
    required this.dishes,
    required this.night,
    required this.specular,
    required this.warmRim,
    required this.ink,
    required this.logicalSize,
    required this.pixelRatio,
  });

  final List<Dish> dishes;
  final bool night;
  final Color specular;
  final Color warmRim;
  final Color ink;
  final double logicalSize;
  final double pixelRatio;

  @override
  State<WheelTexture> createState() => _WheelTextureState();
}

class _WheelTextureState extends State<WheelTexture> {
  ui.Image? _image;
  String _signature = '';

  @override
  void initState() {
    super.initState();
    _syncTexture();
  }

  @override
  void didUpdateWidget(covariant WheelTexture oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTexture();
  }

  void _syncTexture() {
    final signature = [
      widget.logicalSize,
      widget.pixelRatio,
      widget.night,
      widget.specular.toARGB32(),
      widget.warmRim.toARGB32(),
      widget.ink.toARGB32(),
      ...widget.dishes.map((d) => '${d.id}:${d.name}:${d.colorIndex}'),
    ].join('|');
    if (signature == _signature && _image != null) return;
    final pixels = math.max(
      1,
      (widget.logicalSize * widget.pixelRatio).round(),
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(pixels / widget.logicalSize);
    WheelPainter(
      dishes: widget.dishes,
      night: widget.night,
      specular: widget.specular,
      warmRim: widget.warmRim,
      ink: widget.ink,
    ).paint(canvas, Size.square(widget.logicalSize));
    final picture = recorder.endRecording();
    final image = picture.toImageSync(pixels, pixels);
    picture.dispose();
    final old = _image;
    _image = image;
    _signature = signature;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) return SizedBox.square(dimension: widget.logicalSize);
    return RawImage(
      image: image,
      width: widget.logicalSize,
      height: widget.logicalSize,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    );
  }
}

/// Paints the stained-glass fruit wheel itself. It is always drawn upright in
/// its own coordinate space; the page rotates the whole widget with a single
/// GPU transform so the 60 fps spin stays cheap.
class WheelPainter extends CustomPainter {
  WheelPainter({
    required this.dishes,
    required this.night,
    required this.specular,
    required this.warmRim,
    required this.ink,
  });

  final List<Dish> dishes;
  final bool night;
  final Color specular;
  final Color warmRim;
  final Color ink;

  static const double hubRadius = 40.0;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final outerR = radius - 2.0;
    final sliceR = radius - 16.0;
    final n = dishes.length;
    if (n < 2) return;
    final sweep = math.pi * 2 / n;
    // With many dishes the palette becomes a fine stained-glass mosaic:
    // thin gaps, flat luminous wedges and no tiny unreadable labels.
    final gap = math.min(0.014, sweep * 0.07);
    final dense = n > 24;
    final labeled = n <= 20;

    // Circular halo baked inside the wheel texture. The old canvas.drawShadow
    // and blurred halo spilled past the square texture bounds and were clipped
    // into a visible rectangular edge once the wheel became a cached image.
    // This radial ring reaches zero alpha exactly at the bounds, so no square
    // can ever show, and it rotates with the wheel as a soft ambient rim.
    final haloRect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.transparent,
            Colors.transparent,
            (night ? Colors.black : const Color(0xFF6B4A3A)).withValues(
              alpha: night ? 0.26 : 0.12,
            ),
            warmRim.withValues(alpha: night ? 0.14 : 0.16),
            Colors.transparent,
          ],
          stops: const [0.0, 0.865, 0.922, 0.957, 1.0],
        ).createShader(haloRect),
    );

    // Thick clear glass rim behind the coloured slices.
    final rimRect = Rect.fromCircle(center: center, radius: outerR);
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(
              specular,
              warmRim,
              night ? 0.16 : 0.10,
            )!.withValues(alpha: night ? 0.34 : 0.52),
            specular.withValues(alpha: night ? 0.16 : 0.24),
            warmRim.withValues(alpha: night ? 0.18 : 0.28),
          ],
          stops: const [0.0, 0.46, 1.0],
        ).createShader(rimRect),
    );

    final clip = Path()
      ..addOval(Rect.fromCircle(center: center, radius: sliceR));
    canvas.save();
    canvas.clipPath(clip);
    for (var i = 0; i < n; i++) {
      final base = dishColor(dishes[i].colorIndex);
      final start = -math.pi / 2 + i * sweep + gap;
      final end = -math.pi / 2 + (i + 1) * sweep - gap;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..arcTo(
          Rect.fromCircle(center: center, radius: sliceR + 2),
          start,
          end - start,
          false,
        )
        ..close();
      if (dense) {
        final tone = i.isEven ? Color.lerp(base, Colors.white, 0.12)! : base;
        canvas.drawPath(path, Paint()..color = tone);
      } else {
        final lighter = Color.lerp(base, Colors.white, 0.30)!;
        final deeper = Color.lerp(base, const Color(0xFF8D4225), 0.14)!;
        final paint = Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.22, -0.28),
            radius: 1.02,
            colors: [lighter, base, deeper],
            stops: const [0.0, 0.56, 1.0],
          ).createShader(Rect.fromCircle(center: center, radius: sliceR));
        canvas.drawPath(path, paint);
        // A faint glassy light streak in alternating wedges adds depth.
        if (i.isEven) {
          final streak = Path()
            ..moveTo(center.dx, center.dy)
            ..arcTo(
              Rect.fromCircle(center: center, radius: sliceR + 2),
              start + (end - start) * 0.16,
              (end - start) * 0.22,
              false,
            )
            ..close();
          canvas.drawPath(
            streak,
            Paint()
              ..color = Colors.white.withValues(alpha: night ? 0.085 : 0.12),
          );
        }
        // Tiny pearl near the outer edge of each wedge.
        final mid = -math.pi / 2 + (i + 0.5) * sweep;
        final pearl =
            center + Offset(math.cos(mid), math.sin(mid)) * (sliceR - 7.0);
        canvas.drawCircle(
          pearl,
          2.0,
          Paint()..color = Colors.white.withValues(alpha: 0.52),
        );
      }
    }
    // Broad top-left gloss over the whole slice disc.
    canvas.drawCircle(
      center,
      sliceR,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.white.withValues(alpha: 0.24),
            Colors.white.withValues(alpha: 0.04),
            Colors.white.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.34, 0.72],
        ).createShader(Rect.fromCircle(center: center, radius: sliceR)),
    );
    // Fine inner rim.
    canvas.drawCircle(
      center,
      sliceR - 0.8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.34),
    );
    canvas.restore();

    // Labels, laid out radially. Left-hand labels flip to stay upright.
    // Above 20 dishes the wheel becomes a wordless colour mosaic; the result
    // card carries the name. This keeps dense wheels legible and fast.
    for (var i = 0; i < (labeled ? n : 0); i++) {
      final mid = -math.pi / 2 + (i + 0.5) * sweep;
      final flip = math.cos(mid) < 0;
      final baseSize = n <= 6
          ? 16.0
          : (n <= 8
                ? 14.5
                : (n <= 10 ? 13.2 : (n <= 14 ? 11.6 : (n <= 24 ? 10.4 : 9.0))));
      final maxWidth = sliceR - hubRadius - 25.0;
      final labelRadius = hubRadius + (sliceR - hubRadius) * 0.52 + 1.5;
      final tp = _layoutLabel(
        dishes[i].name,
        baseSize,
        maxWidth,
        n <= 10 ? 10.2 : 8.6,
      );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(flip ? mid + math.pi : mid);
      final dx = (flip ? -labelRadius : labelRadius) - tp.width / 2;
      tp.paint(canvas, Offset(dx, -tp.height / 2));
      canvas.restore();
    }

    // Minute ticks and the polished outer bevel.
    for (var i = 0; i < 60; i++) {
      final angle = i * math.pi * 2 / 60 - math.pi / 2;
      final major = i % 5 == 0;
      final r0 = outerR - (major ? 10.5 : 8.0);
      final r1 = outerR - 4.0;
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + dir * r0,
        center + dir * r1,
        Paint()
          ..color = (major ? specular : ink).withValues(
            alpha: major ? (night ? 0.72 : 0.86) : (night ? 0.30 : 0.22),
          )
          ..strokeWidth = major ? 1.6 : 1.0
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(
      center,
      outerR - 0.7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            specular.withValues(alpha: night ? 0.82 : 0.96),
            specular.withValues(alpha: 0.22),
            warmRim.withValues(alpha: night ? 0.58 : 0.64),
          ],
        ).createShader(rimRect),
    );
  }

  TextPainter _layoutLabel(
    String text,
    double startSize,
    double maxWidth,
    double floorSize,
  ) {
    var fontSize = startSize;
    late TextPainter painter;
    for (var attempt = 0; attempt < 12; attempt++) {
      painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.25,
            height: 1.08,
            color: kDishInk,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);
      if (painter.width < maxWidth - 0.5 || fontSize <= floorSize) break;
      fontSize -= 0.45;
    }
    return painter;
  }

  @override
  bool shouldRepaint(covariant WheelPainter oldDelegate) {
    if (oldDelegate.night != night ||
        oldDelegate.specular != specular ||
        oldDelegate.warmRim != warmRim ||
        oldDelegate.ink != ink ||
        oldDelegate.dishes.length != dishes.length) {
      return true;
    }
    for (var i = 0; i < dishes.length; i++) {
      final a = oldDelegate.dishes[i];
      final b = dishes[i];
      if (a.id != b.id || a.name != b.name || a.colorIndex != b.colorIndex) {
        return true;
      }
    }
    return false;
  }
}

/// Soft, breathing light behind the wheel. It uses the wallpaper-derived
/// palette, so the halo changes colour together with the glass.
class WheelGlowPainter extends CustomPainter {
  WheelGlowPainter({required this.animation, required this.colors})
    : super(repaint: animation);

  final ValueListenable<double> animation;
  final DailyColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final t = animation.value * math.pi * 2;
    final pulse = 0.5 + 0.5 * math.sin(t);
    final glowRadius = radius * (1.22 + 0.025 * pulse);
    final rect = Rect.fromCircle(center: center, radius: glowRadius);
    canvas.drawCircle(
      center,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            colors.ambientA.withValues(alpha: 0.26 + 0.07 * pulse),
            colors.ambientB.withValues(alpha: 0.12 + 0.04 * pulse),
            colors.ambientC.withValues(alpha: 0.06),
            colors.ambientC.withValues(alpha: 0.0),
          ],
          stops: const [0.48, 0.68, 0.84, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant WheelGlowPainter oldDelegate) =>
      oldDelegate.animation != animation || oldDelegate.colors != colors;
}

/// Two slender specular arcs orbiting the glass rim. This gives the idle wheel
/// a gentle liquid shimmer without adding any text or visual clutter.
class WheelOrbitPainter extends CustomPainter {
  WheelOrbitPainter({required this.animation, required this.colors})
    : super(repaint: animation);

  final ValueListenable<double> animation;
  final DailyColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final t = animation.value * math.pi * 2;
    final rect = Rect.fromCircle(center: center, radius: radius - 6.4);
    final breath = 0.78 + 0.22 * math.sin(t * 2.0);
    final paintA = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.2
      ..color = colors.accent.withValues(alpha: 0.72 * breath);
    final paintB = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8
      ..color = colors.secondary.withValues(alpha: 0.62 * breath);
    final startA = t * 0.55 - math.pi * 0.55;
    final startB = -t * 0.42 + math.pi * 0.45;
    canvas.drawArc(rect, startA, 0.82, false, paintA);
    canvas.drawArc(rect, startB, 0.64, false, paintB);
    for (final item in [
      (startA + 0.82, colors.accent),
      (startB + 0.64, colors.secondary),
    ]) {
      final angle = item.$1;
      final color = item.$2;
      final p =
          center + Offset(math.cos(angle), math.sin(angle)) * (radius - 6.4);
      canvas.drawCircle(
        p,
        7.0,
        Paint()..color = color.withValues(alpha: 0.18 * breath),
      );
      canvas.drawCircle(
        p,
        2.4,
        Paint()..color = colors.glassSpecular.withValues(alpha: 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant WheelOrbitPainter oldDelegate) =>
      oldDelegate.animation != animation || oldDelegate.colors != colors;
}

/// The fixed, clickable centre of the wheel. It stays upright while the wheel
/// turns and doubles as the primary "spin" button.
class WheelHub extends StatelessWidget {
  const WheelHub({
    super.key,
    required this.spinning,
    required this.onTap,
    this.size = 82,
  });

  final bool spinning;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    return PressableScale(
      onTap: spinning ? null : onTap,
      semanticLabel: spinning ? '转盘正在转动' : '开始转动美食转盘',
      haptic: HapticKind.medium,
      scaleDown: 0.92,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.primaryStart, colors.primaryEnd],
          ),
          border: Border.all(
            color: colors.glassSpecular.withValues(alpha: 0.78),
            width: 2.2,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.primaryGlow,
              blurRadius: 22,
              offset: const Offset(0, 8),
              spreadRadius: -2,
            ),
            BoxShadow(
              color: colors.glassShadow.withValues(alpha: 0.28),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
            const BoxShadow(
              color: Color(0x55FFFFFF),
              blurRadius: 0,
              spreadRadius: 0,
              offset: Offset(-2, -2),
            ),
          ],
        ),
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.7, end: 1).animate(animation),
                child: child,
              ),
            ),
            child: spinning
                ? Icon(
                    Icons.more_horiz_rounded,
                    key: const ValueKey('spin-dots'),
                    size: 32,
                    color: colors.primaryForeground,
                  )
                : Text(
                    '转',
                    key: const ValueKey('spin-glyph'),
                    style: TextStyle(
                      fontFamily: 'NotoSerifSC',
                      fontSize: 31,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                      color: colors.primaryForeground,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// A glossy tomato-coral drop pointing at the winning wedge.
class WheelPointer extends StatelessWidget {
  const WheelPointer({super.key, required this.kick, required this.colors});

  final double kick;
  final DailyColors colors;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(46, 58),
      painter: _PointerPainter(kick: kick, colors: colors),
    );
  }
}

class _PointerPainter extends CustomPainter {
  _PointerPainter({required this.kick, required this.colors});

  final double kick;
  final DailyColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(23, 55)
      ..cubicTo(17.5, 47, 5.5, 35, 5.5, 22)
      ..cubicTo(5.5, 12.5, 13, 5.5, 23, 5.5)
      ..cubicTo(33, 5.5, 40.5, 12.5, 40.5, 22)
      ..cubicTo(40.5, 35, 28.5, 47, 23, 55)
      ..close();
    canvas.save();
    canvas.translate(23, 17);
    canvas.rotate(kick);
    canvas.translate(-23, -17);
    canvas.drawShadow(path, const Color(0xFF5B1D13), 7, false);
    final bounds = const Rect.fromLTWH(5, 5, 36, 50);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.primaryStart, colors.accent, colors.accentDeep],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(bounds),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.94),
            Colors.white.withValues(alpha: 0.25),
            colors.warm.withValues(alpha: 0.8),
          ],
        ).createShader(bounds),
    );
    // Soft specular glint and a tiny glassy inner dot.
    canvas.save();
    canvas.clipPath(path);
    canvas.drawOval(
      const Rect.fromLTWH(11, 9, 13, 8),
      Paint()..color = Colors.white.withValues(alpha: 0.48),
    );
    canvas.drawCircle(
      const Offset(23, 24),
      4.0,
      Paint()..color = colors.glassSpecular.withValues(alpha: 0.82),
    );
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PointerPainter oldDelegate) {
    return oldDelegate.kick != kick || oldDelegate.colors != colors;
  }
}

/// A short-lived splash of fruit-coloured droplets and thin echo rings when
/// the wheel chooses a dish. Driven by a 0..1 controller from the page.
class CelebrationBurst extends StatelessWidget {
  const CelebrationBurst({
    super.key,
    required this.progress,
    required this.colors,
  });

  final Animation<double> progress;
  final DailyColors colors;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: progress,
        builder: (context, child) => CustomPaint(
          painter: _BurstPainter(progress: progress.value, colors: colors),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.progress, required this.colors});

  final double progress;
  final DailyColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = size.center(Offset.zero);
    final shortest = size.shortestSide;
    final eased = Curves.easeOutCubic.transform(progress);
    final fade = (1 - progress).clamp(0.0, 1.0);
    // Two soft echo rings.
    for (var ring = 0; ring < 2; ring++) {
      final local = ((progress - ring * 0.10) / (1 - ring * 0.10)).clamp(
        0.0,
        1.0,
      );
      if (local <= 0) continue;
      final r = shortest * (0.30 + 0.20 * Curves.easeOutCubic.transform(local));
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (1 - local) * 2.6 + 0.4
          ..color = (ring == 0 ? colors.accent : colors.secondary).withValues(
            alpha: fade * 0.48,
          ),
      );
    }
    final palette = <Color>[
      colors.primaryStart,
      colors.accent,
      colors.warm,
      colors.secondary,
      colors.ambientB,
      colors.glassSpecular,
    ];
    const count = 26;
    for (var i = 0; i < count; i++) {
      final seed = math.sin(i * 73.13 + 4.2) * 43758.5453;
      final rnd = seed - seed.floorToDouble();
      final angle = i * 2.399963 + rnd * 0.8;
      final distance = shortest * (0.20 + 0.29 * eased * (0.62 + rnd * 0.46));
      final gravity = progress * progress * shortest * 0.11;
      final p =
          center +
          Offset(
            math.cos(angle) * distance,
            math.sin(angle) * distance + gravity,
          );
      final radius = (2.2 + rnd * 4.2) * (0.55 + 0.45 * fade);
      final color = palette[i % palette.length];
      final paint = Paint()
        ..color = color.withValues(
          alpha: (fade * (0.62 + rnd * 0.34)).clamp(0.0, 1.0),
        );
      if (i % 4 == 0) {
        // Little glossy ribbon confetti.
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(angle + progress * 6.5);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: radius * 2.6,
              height: radius * 1.05,
            ),
            Radius.circular(radius),
          ),
          paint,
        );
        canvas.restore();
      } else {
        canvas.drawCircle(p, radius, paint);
        if (i % 3 == 0) {
          canvas.drawCircle(
            p + Offset(-radius * 0.28, -radius * 0.3),
            radius * 0.27,
            Paint()..color = Colors.white.withValues(alpha: fade * 0.65),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.colors != colors;
  }
}
