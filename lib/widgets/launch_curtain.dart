import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/daily_controller.dart';
import '../theme/daily_theme.dart';

/// A short editorial title sequence shown once when the app process starts.
///
/// The state lives above every page, so switching tabs or returning from the
/// background never replays it. A genuine cold start after the system has
/// reclaimed the process naturally shows it again.
class LaunchCurtain extends StatefulWidget {
  const LaunchCurtain({
    super.key,
    required this.controller,
    required this.child,
    this.enabled = false,
  });

  final DailyController controller;
  final Widget child;
  final bool enabled;

  @override
  State<LaunchCurtain> createState() => _LaunchCurtainState();
}

class _LaunchCurtainState extends State<LaunchCurtain>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal;
  bool _started = false;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _reveal =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1380),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted && _visible) {
            setState(() => _visible = false);
          }
        });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || !widget.enabled) return;
    _started = true;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _reveal.duration = reduceMotion
        ? const Duration(milliseconds: 320)
        : const Duration(milliseconds: 1380);
    _visible = true;
    _reveal.forward();
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    if (!_visible) return child;
    final colors = Theme.of(context).extension<DailyColors>()!;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned.fill(
          // The curtain is a sibling of the app's Scaffold, so it needs its own
          // transparent Material ancestor. Without it Flutter's fallback text
          // style adds the yellow debug underline to the wordmark.
          child: Material(
            color: Colors.transparent,
            child: AbsorbPointer(
              child: Semantics(
                label: '日尝正在开启',
                liveRegion: true,
                child: AnimatedBuilder(
                  key: const ValueKey('launch-splash'),
                  animation: _reveal,
                  builder: (context, _) {
                    final t = _reveal.value;
                    final exit = reduceMotion
                        ? Curves.easeOut.transform(
                            ((t - 0.55) / 0.45).clamp(0.0, 1.0),
                          )
                        : const Interval(
                            0.76,
                            1.0,
                            curve: Curves.easeInCubic,
                          ).transform(t);
                    final enter = reduceMotion
                        ? Curves.easeOut.transform((t / 0.5).clamp(0.0, 1.0))
                        : const Interval(
                            0.04,
                            0.60,
                            curve: Curves.easeOutCubic,
                          ).transform(t);
                    final glow = reduceMotion
                        ? (1 - exit)
                        : const Interval(
                            0.22,
                            0.78,
                            curve: Curves.easeInOutSine,
                          ).transform(t);
                    return Opacity(
                      opacity: (1 - exit).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 1 + exit * 0.045,
                        child: _SplashFace(
                          colors: colors,
                          enter: enter,
                          glow: glow,
                          progress: reduceMotion ? 1 : t,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SplashFace extends StatelessWidget {
  const _SplashFace({
    required this.colors,
    required this.enter,
    required this.glow,
    required this.progress,
  });

  final DailyColors colors;
  final double enter;
  final double glow;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final paper = Color.lerp(
      colors.scrimColor,
      colors.accent,
      0.055 + 0.035 * glow,
    )!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: paper,
        gradient: RadialGradient(
          center: const Alignment(-0.28, -0.34),
          radius: 1.15,
          colors: [
            Color.lerp(paper, Colors.white, 0.24)!,
            paper,
            Color.lerp(paper, colors.ink, 0.07)!,
          ],
          stops: const [0.0, 0.56, 1.0],
        ),
      ),
      child: Center(
        child: SizedBox(
          width: 248,
          height: 286,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _OpeningMarkPainter(
                    colors: colors,
                    progress: progress,
                    glow: glow,
                  ),
                ),
              ),
              // Deliberately a Stack rather than a Column: the real Noto
              // variable font has generous vertical metrics on device, and a
              // flex layout briefly showed a debug overflow stripe beneath
              // the wordmark. Explicit positions can never overflow.
              Positioned.fill(
                child: Align(
                  alignment: const Alignment(0, -0.08),
                  child: Transform.translate(
                    offset: Offset(0, (1 - enter) * 18),
                    child: Opacity(
                      opacity: enter.clamp(0.0, 1.0),
                      child: Text(
                        '日尝',
                        textAlign: TextAlign.center,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: 'NotoSerifSC',
                          fontSize: 58,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 5,
                          height: 1.08,
                          color: colors.ink,
                          shadows: [
                            Shadow(
                              color: colors.ink.withValues(alpha: 0.08 * glow),
                              blurRadius: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 181,
                left: 0,
                right: 0,
                child: Center(
                  child: Opacity(
                    opacity: enter.clamp(0.0, 1.0),
                    child: Container(
                      width: 28 + 20 * enter,
                      height: 1.5,
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.86),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An original minimalist opening mark: a single vermilion orbit drawn like a
/// brush circle around the serif wordmark, with a small counter-orbit hairline.
class _OpeningMarkPainter extends CustomPainter {
  _OpeningMarkPainter({
    required this.colors,
    required this.progress,
    required this.glow,
  });

  final DailyColors colors;
  final double progress;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final draw = Curves.easeOutCubic.transform(
      ((progress - 0.05) / 0.62).clamp(0.0, 1.0),
    );
    if (draw <= 0) return;
    final accent = colors.accent;
    final ink = colors.ink;
    final outerR = 107.0;
    final outerRect = Rect.fromCircle(center: c, radius: outerR);
    // A confident, slightly heavy accent arc; ends do not quite meet, like a
    // hand-drawn sun / plate rim.
    canvas.drawArc(
      outerRect,
      -math.pi * 0.62,
      math.pi * 1.84 * draw,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = accent.withValues(alpha: 0.92),
    );
    // Offset fine orbit, drawn in the opposite direction.
    final fine = Curves.easeOutCubic.transform(
      ((progress - 0.14) / 0.58).clamp(0.0, 1.0),
    );
    if (fine > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c + const Offset(8, 0), radius: 119),
        math.pi * 0.22,
        -math.pi * 0.94 * fine,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round
          ..color = ink.withValues(alpha: 0.22),
      );
    }
    // Small solid satellite marks the moving tip, decelerating into place.
    final angle = -math.pi * 0.62 + math.pi * 1.84 * draw;
    final tip = c + Offset(math.cos(angle), math.sin(angle)) * outerR;
    final dotR = 4.2 + 1.0 * glow;
    canvas.drawCircle(
      tip,
      dotR + 7 * glow,
      Paint()..color = accent.withValues(alpha: 0.12 * glow),
    );
    canvas.drawCircle(
      tip,
      dotR,
      Paint()..color = accent.withValues(alpha: draw),
    );
    // Quiet registration ticks, sparse and editorial.
    final tickPaint = Paint()
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = ink.withValues(alpha: 0.30 * fine);
    canvas.drawLine(Offset(c.dx, 10), Offset(c.dx, 10 + 6 * fine), tickPaint);
    canvas.drawLine(
      Offset(c.dx, size.height - 10),
      Offset(c.dx, size.height - 10 - 6 * fine),
      tickPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _OpeningMarkPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.glow != glow ||
      oldDelegate.colors != colors;
}
