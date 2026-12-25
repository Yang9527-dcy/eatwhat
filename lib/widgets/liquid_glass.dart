import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../logic/frame_throttle.dart';
import '../theme/daily_theme.dart';

/// Makes the compiled lens shader available to every glass surface.
class GlassProgramScope extends InheritedWidget {
  const GlassProgramScope({
    super.key,
    required this.program,
    required super.child,
  });

  final ui.FragmentProgram? program;

  static ui.FragmentProgram? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<GlassProgramScope>()
        ?.program;
  }

  @override
  bool updateShouldNotify(GlassProgramScope oldWidget) =>
      program != oldWidget.program;
}

/// Optical presets, not physical glass constants. Clear buttons bend and split
/// the live backdrop strongly; frosted cards favour calm, readable type.
@immutable
class GlassSpec {
  const GlassSpec({
    required this.radius,
    required this.thickness,
    required this.ior,
    required this.dispersion,
    required this.intensity,
    required this.magnification,
    required this.blur,
    required this.saturation,
    required this.tintAlpha,
    this.gloss = 0.16,
    this.shadowStrength = 1.0,
    this.refractive = true,
  });

  final double radius;
  final double thickness;
  final double ior;
  final double dispersion;
  final double intensity;
  final double magnification;
  final double blur;
  final double saturation;
  final double tintAlpha;
  final double gloss;
  final double shadowStrength;

  /// Whether the surface samples the live backdrop through a BackdropFilter.
  /// Satin surfaces keep the same tint, sheen and polished rim without the
  /// expensive full-area blur, so long scrolling text and repeated list cards
  /// stay inside the 120 Hz frame budget.
  final bool refractive;

  static const GlassSpec clear = GlassSpec(
    radius: 24,
    thickness: 15,
    ior: 1.47,
    dispersion: 0.06,
    intensity: 0.26,
    magnification: 1.075,
    blur: 2.4,
    saturation: 1.24,
    tintAlpha: 0.22,
    gloss: 0.25,
    shadowStrength: 0.72,
  );

  static const GlassSpec pill = GlassSpec(
    radius: 27,
    thickness: 16,
    ior: 1.43,
    dispersion: 0.0,
    intensity: 0.20,
    magnification: 1.045,
    blur: 4.2,
    saturation: 1.16,
    tintAlpha: 0.50,
    gloss: 0.20,
    shadowStrength: 0.62,
  );

  static const GlassSpec frosted = GlassSpec(
    radius: 30,
    thickness: 24,
    ior: 1.36,
    dispersion: 0.0,
    intensity: 0.115,
    magnification: 1.035,
    blur: 10.0,
    saturation: 1.12,
    tintAlpha: 0.68,
    gloss: 0.18,
    shadowStrength: 0.82,
  );

  static const GlassSpec satin = GlassSpec(
    radius: 30,
    thickness: 24,
    ior: 1.36,
    dispersion: 0.0,
    intensity: 0.115,
    magnification: 1.035,
    blur: 10.0,
    saturation: 1.12,
    tintAlpha: 0.84,
    gloss: 0.18,
    shadowStrength: 0.82,
    refractive: false,
  );

  static const GlassSpec nav = GlassSpec(
    radius: 34,
    thickness: 17,
    ior: 1.43,
    dispersion: 0.0,
    intensity: 0.19,
    magnification: 1.025,
    blur: 9.0,
    saturation: 1.14,
    tintAlpha: 0.62,
    gloss: 0.22,
    shadowStrength: 1.0,
  );
}

/// A real, live refraction surface. On Impeller the backdrop behind this widget
/// is bent per pixel by [ImageFilter.shader]; elsewhere it degrades gracefully
/// to a frosted blur with the same tint, rim light and shadow.
class LiquidGlass extends StatefulWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.spec = GlassSpec.frosted,
    this.radius,
    this.tintColor,
    this.gloss,
    this.shadowStrength,
    this.padding,
    this.width,
    this.height,
    this.sheen,
  });

  final Widget child;
  final GlassSpec spec;
  final double? radius;
  final Color? tintColor;
  final double? gloss;
  final double? shadowStrength;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final bool? sheen;

  @override
  State<LiquidGlass> createState() => _LiquidGlassState();
}

class _LiquidGlassState extends State<LiquidGlass>
    with SingleTickerProviderStateMixin {
  static int _phaseSeed = 0;
  late final AnimationController _sheen;
  late final FrameThrottle _sheenThrottle;
  late final double _phaseOffset;
  ui.FragmentShader? _shader;
  ui.ImageFilter? _filter;
  String _signature = '';

  @override
  void initState() {
    super.initState();
    _phaseSeed++;
    _phaseOffset = (_phaseSeed * 0.173) % 1.0;
    _sheen = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 7600),
    )..repeat();
    _sheenThrottle = FrameThrottle(_sheen);
  }

  void _ensureFilter(
    ui.FragmentProgram program,
    DailyColors colors,
    double radius,
    double gloss,
    double shadow,
  ) {
    final spec = widget.spec;
    final tint = widget.tintColor ?? colors.glassTintColor;
    final signature = <Object>[
      identityHashCode(program),
      radius,
      spec.thickness,
      spec.ior,
      spec.dispersion,
      spec.intensity,
      spec.magnification,
      spec.blur,
      spec.saturation,
      spec.tintAlpha,
      tint.toARGB32(),
    ].join('|');
    if (signature == _signature && _filter != null) return;
    _shader?.dispose();
    final shader = program.fragmentShader();
    // Indices 0 and 1 are uSize; ImageFilter.shader fills them with the live
    // backdrop texture size automatically.
    shader.setFloat(2, radius);
    shader.setFloat(3, spec.thickness);
    shader.setFloat(4, spec.ior);
    shader.setFloat(5, spec.dispersion);
    shader.setFloat(6, spec.intensity);
    shader.setFloat(7, spec.magnification);
    shader.setFloat(8, spec.blur);
    shader.setFloat(9, spec.saturation);
    shader.setFloat(10, tint.r);
    shader.setFloat(11, tint.g);
    shader.setFloat(12, tint.b);
    shader.setFloat(13, spec.tintAlpha);
    _shader = shader;
    _filter = ui.ImageFilter.shader(
      shader,
      filterQuality: ui.FilterQuality.low,
    );
    _signature = signature;
  }

  @override
  void dispose() {
    _sheenThrottle.dispose();
    _sheen.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final night = Theme.of(context).brightness == Brightness.dark;
    final spec = widget.spec;
    final radius = widget.radius ?? spec.radius;
    final gloss = widget.gloss ?? spec.gloss;
    final shadow = widget.shadowStrength ?? spec.shadowStrength;
    final tint = widget.tintColor ?? colors.glassTintColor;
    final program = GlassProgramScope.maybeOf(context);
    final bool useShader =
        program != null && ui.ImageFilter.isShaderFilterSupported;
    final bool refractsBackdrop = useShader && spec.refractive;
    final bool isSatin = !spec.refractive;
    final borderRadius = BorderRadius.circular(radius);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // Only the clear refractive hero cards carry the moving sheen. Satin
    // surfaces are the large, repeatedly painted reading surfaces; skipping
    // their extra full-card gradient pass keeps scrolling and transitions at
    // 120 Hz on the Xiaomi 13 GPU.
    final showSheen =
        widget.sheen ?? (spec.refractive && spec.tintAlpha >= 0.66);

    ui.ImageFilter? filter;
    if (refractsBackdrop) {
      _ensureFilter(program, colors, radius, gloss, shadow);
      filter = _filter!;
    } else if (!isSatin) {
      final sigma = (spec.blur * 1.25 + (spec.tintAlpha > 0.5 ? 4.0 : 0.0))
          .clamp(2.0, 24.0);
      filter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma);
    }

    Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        color: refractsBackdrop || isSatin
            ? null
            : tint.withValues(alpha: spec.tintAlpha.clamp(0.0, 1.0)),
        // Satin uses a slightly stronger translucent tint plus a soft wash
        // of the theme's glass colour; it stays readable over bold artwork
        // without sampling or blurring millions of backdrop pixels.
        gradient: isSatin
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(
                    colors.glassSpecular.withValues(alpha: gloss),
                    tint.withValues(alpha: 0.80),
                  ),
                  tint.withValues(alpha: 0.86),
                  Color.alphaBlend(
                    colors.glassWarmRim.withValues(alpha: gloss * 0.40),
                    tint.withValues(alpha: 0.82),
                  ),
                  tint.withValues(alpha: 0.88),
                ],
                stops: const [0.0, 0.38, 0.74, 1.0],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.glassSpecular.withValues(alpha: gloss),
                  colors.glassSpecular.withValues(alpha: gloss * 0.10),
                  colors.glassWarmRim.withValues(alpha: gloss * 0.22),
                  colors.glassWarmRim.withValues(alpha: gloss * 0.42),
                ],
                stops: const [0.0, 0.38, 0.74, 1.0],
              ),
      ),
      child: CustomPaint(
        foregroundPainter: GlassFinishPainter(
          radius: radius,
          specular: colors.glassSpecular,
          warmRim: colors.glassWarmRim,
          shadow: colors.glassShadow,
          night: night,
        ),
        child: Stack(
          children: [
            Padding(
              padding: widget.padding ?? EdgeInsets.zero,
              child: widget.child,
            ),
            if (showSheen)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _GlassSheenPainter(
                      animation: reduceMotion
                          ? kAlwaysCompleteAnimation
                          : _sheenThrottle,
                      phaseOffset: _phaseOffset,
                      color: colors.glassSpecular,
                      active: !reduceMotion,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (filter != null) {
      surface = BackdropFilter(filter: filter, child: surface);
    }
    surface = ClipRRect(borderRadius: borderRadius, child: surface);
    if (shadow > 0) {
      surface = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(
              color: colors.glassShadow.withValues(
                alpha: (night ? 0.32 : 0.16) * shadow,
              ),
              blurRadius: 28 * shadow + 6,
              spreadRadius: -7,
              offset: Offset(0, 12 * shadow + 2),
            ),
            BoxShadow(
              color: colors.glassShadow.withValues(
                alpha: (night ? 0.16 : 0.08) * shadow,
              ),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: surface,
      );
    }
    if (widget.width != null || widget.height != null) {
      surface = SizedBox(
        width: widget.width,
        height: widget.height,
        child: surface,
      );
    }
    if (isSatin) {
      // Satin cards do not depend on where the wallpaper is sampled, so their
      // tint, rim light and shadows can live in the raster cache. Scrolling a
      // long diary or moving between tabs then composites cached layers instead
      // of re-shading every large translucent gradient on each 120 Hz frame.
      surface = RepaintBoundary(child: surface);
    }
    return surface;
  }
}

/// Directional rim light painted above the refracted pixels. The bright
/// crescent sits top-left (where our warm daylight falls) with a peach counter
/// rim at bottom-right, plus a hairline dark bevel for glass thickness.
class GlassFinishPainter extends CustomPainter {
  const GlassFinishPainter({
    required this.radius,
    required this.specular,
    required this.warmRim,
    required this.shadow,
    required this.night,
  });

  final double radius;
  final Color specular;
  final Color warmRim;
  final Color shadow;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 2 || size.height < 2) return;
    final rect = Offset.zero & size;
    final r = radius.clamp(0.0, size.shortestSide / 2);
    final borderRect = rect.deflate(0.65);
    final rrect = RRect.fromRectAndRadius(
      borderRect,
      Radius.circular((r - 0.65).clamp(0.0, double.infinity)),
    );
    // Soft dark bevel just inside the rim gives the sheet visible thickness.
    final bevelPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4)
      ..color = shadow.withValues(alpha: night ? 0.22 : 0.10);
    canvas.drawRRect(rrect.deflate(1.3), bevelPaint);

    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          specular.withValues(alpha: night ? 0.86 : 0.94),
          specular.withValues(alpha: 0.28),
          warmRim.withValues(alpha: 0.32),
          specular.withValues(alpha: 0.30),
          warmRim.withValues(alpha: night ? 0.64 : 0.58),
        ],
        stops: const [0.0, 0.26, 0.55, 0.80, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, borderPaint);

    // A short, extra-bright crescent along the upper edge.
    final crescentRect = Rect.fromLTWH(
      r + 2,
      0.6,
      (size.width - 2 * r - 4).clamp(0.0, size.width),
      3.0,
    );
    if (crescentRect.width > 6) {
      final crescentPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [
            specular.withValues(alpha: 0.0),
            specular.withValues(alpha: night ? 0.52 : 0.86),
            specular.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.44, 1.0],
        ).createShader(crescentRect);
      final path = Path()
        ..moveTo(crescentRect.left, 1.8)
        ..quadraticBezierTo(size.width / 2, 0.2, crescentRect.right, 1.8);
      canvas.drawPath(path, crescentPaint);
    }
  }

  @override
  bool shouldRepaint(covariant GlassFinishPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.specular != specular ||
        oldDelegate.warmRim != warmRim ||
        oldDelegate.shadow != shadow ||
        oldDelegate.night != night;
  }
}

/// A slow, diagonal highlight that drifts across frosted cards and the dock,
/// like light moving over a real glass pane. It paints only inside the already
/// clipped surface and never intercepts touches.
class _GlassSheenPainter extends CustomPainter {
  _GlassSheenPainter({
    required this.animation,
    required this.phaseOffset,
    required this.color,
    required this.active,
  }) : super(repaint: animation);

  final ValueListenable<double> animation;
  final double phaseOffset;
  final Color color;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    if (!active || size.isEmpty) return;
    final cycle = (animation.value + phaseOffset) % 1.0;
    // Glide for ~58% of the cycle, then rest so the shimmer stays a surprise.
    if (cycle > 0.58) return;
    final t = Curves.easeInOutCubic.transform(cycle / 0.58);
    final reach = size.longestSide * 1.25;
    final x = -reach * 0.62 + reach * 1.24 * t;
    final band = size.width * 0.23 + 30;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.36);
    final extent = size.longestSide * 1.35;
    final rect = Rect.fromCenter(
      center: Offset(x, 0),
      width: band,
      height: extent,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            color.withValues(alpha: 0.0),
            color.withValues(alpha: 0.09),
            color.withValues(alpha: 0.20),
            color.withValues(alpha: 0.06),
            color.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.28, 0.50, 0.72, 1.0],
        ).createShader(rect),
    );
    final thin = Rect.fromCenter(
      center: Offset(x + band * 0.72, 0),
      width: band * 0.20,
      height: extent,
    );
    canvas.drawRect(
      thin,
      Paint()
        ..shader = LinearGradient(
          colors: [
            color.withValues(alpha: 0.0),
            color.withValues(alpha: 0.15),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(thin),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlassSheenPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.phaseOffset != phaseOffset ||
        oldDelegate.color != color ||
        oldDelegate.active != active;
  }
}

/// A tactile press wrapper: quick scale-down on touch, springy return, and
/// light native haptics. Layout bounds never move while pressed.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.enabled = true,
    this.scaleDown = 0.955,
    this.haptic = HapticKind.light,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final bool enabled;
  final double scaleDown;
  final HapticKind haptic;
  final HitTestBehavior behavior;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

enum HapticKind { none, selection, light, medium, heavy }

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  void _fireHaptic() {
    switch (widget.haptic) {
      case HapticKind.none:
        return;
      case HapticKind.selection:
        HapticFeedback.selectionClick();
        return;
      case HapticKind.light:
        HapticFeedback.lightImpact();
        return;
      case HapticKind.medium:
        HapticFeedback.mediumImpact();
        return;
      case HapticKind.heavy:
        HapticFeedback.heavyImpact();
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final active = widget.enabled && widget.onTap != null;
    return Semantics(
      button: true,
      enabled: active,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: widget.behavior,
        onTapDown: active ? (_) => _setPressed(true) : null,
        onTapUp: active ? (_) => _setPressed(false) : null,
        onTapCancel: active ? () => _setPressed(false) : null,
        onTap: active
            ? () {
                _fireHaptic();
                widget.onTap!();
              }
            : null,
        onLongPress: active && widget.onLongPress != null
            ? () {
                HapticFeedback.mediumImpact();
                widget.onLongPress!();
              }
            : null,
        child: AnimatedScale(
          scale: _pressed && active && !reduceMotion ? widget.scaleDown : 1.0,
          duration: Duration(milliseconds: _pressed ? 90 : 190),
          curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
          child: widget.child,
        ),
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.size = 48,
    this.iconSize = 22,
    this.iconColor,
    this.spec = GlassSpec.clear,
    this.haptic = HapticKind.light,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final GlassSpec spec;
  final HapticKind haptic;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    return PressableScale(
      onTap: onTap,
      semanticLabel: semanticLabel,
      haptic: haptic,
      scaleDown: 0.92,
      child: LiquidGlass(
        spec: spec,
        radius: size / 2,
        width: size,
        height: size,
        child: Center(
          child: Icon(icon, size: iconSize, color: iconColor ?? colors.ink),
        ),
      ),
    );
  }
}

class PrimaryButton extends StatefulWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.height = 54,
    this.expand = false,
    this.semanticLabel,
    this.haptic = HapticKind.medium,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;
  final bool expand;
  final String? semanticLabel;
  final HapticKind haptic;
  final bool enabled;

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath;
  late final FrameThrottle _breathThrottle;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..repeat(reverse: true);
    _breathThrottle = FrameThrottle(_breath);
  }

  @override
  void dispose() {
    _breathThrottle.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedBuilder(
      animation: reduceMotion ? kAlwaysCompleteAnimation : _breathThrottle,
      builder: (context, child) {
        final active = widget.enabled && widget.onTap != null;
        final radius = widget.height / 2;
        final pulse = reduceMotion
            ? 0.72
            : Curves.easeInOut.transform(_breath.value);
        final button = Opacity(
          opacity: active ? 1.0 : 0.52,
          child: PressableScale(
            onTap: active ? widget.onTap : null,
            semanticLabel: widget.semanticLabel ?? widget.label,
            haptic: widget.haptic,
            scaleDown: 0.965,
            child: Container(
              height: widget.height,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.primaryStart, colors.primaryEnd],
                ),
                border: Border.all(
                  color: colors.glassSpecular.withValues(alpha: 0.46),
                  width: 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: colors.primaryGlow.withValues(
                      alpha: colors.primaryGlow.a * (0.72 + 0.50 * pulse),
                    ),
                    blurRadius: 18 + 9 * pulse,
                    offset: Offset(0, 8 + 2 * pulse),
                    spreadRadius: -4,
                  ),
                  BoxShadow(
                    color: colors.glassShadow.withValues(alpha: 0.14),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: widget.expand
                    ? MainAxisSize.max
                    : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(
                      widget.icon,
                      size: 20,
                      color: colors.primaryForeground,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        height: 1.1,
                        color: colors.primaryForeground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        return widget.expand
            ? SizedBox(width: double.infinity, child: button)
            : button;
      },
    );
  }
}

class GlassPillButton extends StatelessWidget {
  const GlassPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.height = 54,
    this.expand = false,
    this.semanticLabel,
    this.foreground,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;
  final bool expand;
  final String? semanticLabel;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final fg = foreground ?? colors.ink;
    final button = PressableScale(
      onTap: onTap,
      semanticLabel: semanticLabel ?? label,
      haptic: HapticKind.light,
      scaleDown: 0.965,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(height / 2),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(
                colors.navTintColor,
                colors.glassSpecular,
                0.24,
              )!.withValues(alpha: 0.74),
              colors.navTintColor.withValues(alpha: 0.58),
              Color.lerp(
                colors.navTintColor,
                colors.glassWarmRim,
                0.10,
              )!.withValues(alpha: 0.62),
            ],
            stops: const [0.0, 0.55, 1.0],
          ),
          border: Border.all(
            color: colors.glassSpecular.withValues(alpha: 0.68),
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.glassShadow.withValues(alpha: 0.14),
              blurRadius: 14,
              offset: const Offset(0, 6),
              spreadRadius: -4,
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 19, color: fg),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.15,
                    height: 1.1,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
