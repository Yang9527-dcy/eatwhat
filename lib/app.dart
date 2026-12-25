import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;

import 'logic/daily_controller.dart';
import 'pages/appearance_page.dart';
import 'pages/today_page.dart';
import 'pages/wheel_page.dart';
import 'theme/daily_theme.dart';
import 'widgets/liquid_glass.dart';
import 'widgets/launch_curtain.dart';
import 'widgets/live_backdrop.dart';

class DailyApp extends StatelessWidget {
  const DailyApp({
    super.key,
    required this.controller,
    this.program,
    this.showLaunchSplash = false,
  });

  final DailyController controller;
  final ui.FragmentProgram? program;
  final bool showLaunchSplash;

  @override
  Widget build(BuildContext context) {
    return GlassProgramScope(
      program: program,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, child) {
          final night = controller.isNight;
          return MaterialApp(
            title: '日尝',
            debugShowCheckedModeBanner: false,
            theme: buildDailyTheme(night: false, tone: controller.activeTone),
            darkTheme: buildDailyTheme(
              night: true,
              tone: controller.activeTone,
            ),
            themeMode: night ? ThemeMode.dark : ThemeMode.light,
            themeAnimationDuration: const Duration(milliseconds: 520),
            themeAnimationCurve: Curves.easeOutCubic,
            locale: const Locale('zh', 'CN'),
            supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) {
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final overlay = SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: isDark
                    ? Brightness.light
                    : Brightness.dark,
                statusBarBrightness: isDark
                    ? Brightness.dark
                    : Brightness.light,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarDividerColor: Colors.transparent,
                systemNavigationBarIconBrightness: isDark
                    ? Brightness.light
                    : Brightness.dark,
                systemNavigationBarContrastEnforced: false,
                systemStatusBarContrastEnforced: false,
              );
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: overlay,
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: LaunchCurtain(
              controller: controller,
              enabled: showLaunchSplash,
              child: DailyShell(controller: controller),
            ),
          );
        },
      ),
    );
  }
}

class DailyShell extends StatefulWidget {
  const DailyShell({super.key, required this.controller});

  final DailyController controller;

  @override
  State<DailyShell> createState() => _DailyShellState();
}

class _DailyShellState extends State<DailyShell> with TickerProviderStateMixin {
  int _index = 0;
  late final AnimationController _ripple;
  late final AnimationController _bloom;
  Offset _rippleOrigin = Offset.zero;
  Offset _bloomOrigin = Offset.zero;
  Size _screenSize = Size.zero;
  double _bottomInset = 0;
  double _topInset = 0;

  @override
  void initState() {
    super.initState();
    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
    _bloom = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 820),
    );
  }

  @override
  void dispose() {
    _ripple.dispose();
    _bloom.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _index) return;
    HapticFeedback.selectionClick();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!reduce && _screenSize.width > 0) {
      final navWidth = _screenSize.width - 40;
      final itemWidth = navWidth / 3;
      final x = 20 + itemWidth * (index + 0.5);
      final navTop = _screenSize.height - _bottomInset - 10 - 68;
      _rippleOrigin = Offset(x, navTop + 34);
      _ripple.forward(from: 0);
    }
    setState(() => _index = index);
  }

  Widget _pageForIndex(int index) {
    switch (index) {
      case 0:
        return TodayPage(controller: widget.controller);
      case 1:
        return WheelPage(controller: widget.controller);
      default:
        return AppearancePage(controller: widget.controller);
    }
  }

  void _toggleThemeWithBloom() {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!reduce && _screenSize.width > 0) {
      _bloomOrigin = Offset(_screenSize.width - 43, _topInset + 27);
      _bloom.forward(from: 0);
    }
    widget.controller.toggleTheme();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _index != 0) _selectTab(0);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          _screenSize = constraints.biggest;
          _bottomInset = MediaQuery.paddingOf(context).bottom;
          _topInset = MediaQuery.paddingOf(context).top;
          return Scaffold(
            backgroundColor: Colors.transparent,
            resizeToAvoidBottomInset: false,
            body: Stack(
              fit: StackFit.expand,
              children: [
                LiveBackdrop(controller: widget.controller),
                SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      _DailyTopBar(
                        controller: widget.controller,
                        onToggleTheme: _toggleThemeWithBloom,
                      ),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 420),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          layoutBuilder: (current, previous) => Stack(
                            fit: StackFit.expand,
                            children: [...previous, ?current],
                          ),
                          transitionBuilder: (child, animation) {
                            final curved = CurvedAnimation(
                              parent: animation,
                              curve: Curves.easeOutCubic,
                              reverseCurve: Curves.easeInCubic,
                            );
                            return FadeTransition(
                              opacity: curved,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 0.032),
                                  end: Offset.zero,
                                ).animate(curved),
                                child: ScaleTransition(
                                  scale: Tween<double>(
                                    begin: 0.985,
                                    end: 1,
                                  ).animate(curved),
                                  child: child,
                                ),
                              ),
                            );
                          },
                          child: KeyedSubtree(
                            key: ValueKey<int>(_index),
                            child: _pageForIndex(_index),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_ripple, _bloom]),
                      builder: (context, child) => CustomPaint(
                        painter: _ShellEffectsPainter(
                          rippleProgress: _ripple.value,
                          rippleOrigin: _rippleOrigin,
                          bloomProgress: _bloom.value,
                          bloomOrigin: _bloomOrigin,
                          colors: colors,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: _bottomInset + 10,
                  child: _GlassNavBar(index: _index, onTap: _selectTab),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DailyTopBar extends StatelessWidget {
  const _DailyTopBar({required this.controller, required this.onToggleTheme});

  final DailyController controller;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final night = controller.isNight;
    return SizedBox(
      height: 54,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 20, 2),
        child: Row(
          children: [
            Text(
              '日尝',
              style: TextStyle(
                fontFamily: 'NotoSerifSC',
                fontSize: 29,
                fontWeight: FontWeight.w800,
                height: 1.15,
                letterSpacing: 0.6,
                color: colors.ink,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              width: 6.5,
              height: 6.5,
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent,
                boxShadow: [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: 0.45),
                    blurRadius: 7,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
            const Spacer(),
            _ThemeToggleButton(night: night, onTap: onToggleTheme),
          ],
        ),
      ),
    );
  }
}

class _ThemeToggleButton extends StatelessWidget {
  const _ThemeToggleButton({required this.night, required this.onTap});

  final bool night;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return PressableScale(
      key: const ValueKey('theme-toggle'),
      onTap: onTap,
      semanticLabel: night ? '切换到日间模式' : '切换到夜间模式',
      haptic: HapticKind.medium,
      scaleDown: 0.9,
      child: LiquidGlass(
        spec: GlassSpec.clear,
        radius: 23,
        width: 46,
        height: 46,
        child: Center(
          child: AnimatedSwitcher(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 360),
            switchInCurve: Curves.easeOutBack,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              final curved = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
                reverseCurve: Curves.easeInCubic,
              );
              return FadeTransition(
                opacity: curved,
                child: RotationTransition(
                  turns: Tween<double>(begin: -0.28, end: 0).animate(curved),
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.55, end: 1).animate(curved),
                    child: child,
                  ),
                ),
              );
            },
            child: Icon(
              night ? Icons.wb_sunny_rounded : Icons.dark_mode_rounded,
              key: ValueKey<bool>(night),
              size: 21.5,
              color: colors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassNavBar extends StatelessWidget {
  const _GlassNavBar({required this.index, required this.onTap});

  final int index;
  final ValueChanged<int> onTap;

  static const _labels = ['手记', '转盘', '装扮'];
  static const _icons = [
    Icons.auto_stories_rounded,
    Icons.donut_large_rounded,
    Icons.palette_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return LiquidGlass(
      spec: GlassSpec.nav,
      radius: 34,
      tintColor: colors.navTintColor,
      height: 68,
      child: SizedBox(
        height: 68,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = constraints.maxWidth / 3;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 430),
                  curve: Curves.easeOutBack,
                  left: index * itemWidth + 6,
                  top: 6,
                  bottom: 6,
                  width: itemWidth - 12,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.lerp(
                            colors.navSelected,
                            colors.glassSpecular,
                            0.14,
                          )!,
                          colors.navSelected,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: colors.navSelected.withValues(alpha: 0.26),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                          spreadRadius: -4,
                        ),
                        BoxShadow(
                          color: colors.glassSpecular.withValues(alpha: 0.18),
                          blurRadius: 0,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Expanded(
                        child: PressableScale(
                          onTap: () => onTap(i),
                          semanticLabel: _labels[i],
                          haptic: HapticKind.none,
                          scaleDown: 0.94,
                          child: SizedBox(
                            height: 68,
                            child: _NavItem(
                              label: _labels[i],
                              icon: _icons[i],
                              selected: i == index,
                              selectedColor: colors.navSelectedForeground,
                              unselectedColor: colors.navUnselected,
                              reduceMotion: reduceMotion,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.selectedColor,
    required this.unselectedColor,
    required this.reduceMotion,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color selectedColor;
  final Color unselectedColor;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final target = selected ? selectedColor : unselectedColor;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: target),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (context, color, child) =>
              Icon(icon, size: 23, color: color ?? target),
        ),
        const SizedBox(height: 2.5),
        AnimatedDefaultTextStyle(
          duration: duration,
          curve: Curves.easeOutCubic,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 11.3,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            letterSpacing: 0.45,
            height: 1.15,
            color: target,
          ),
          child: Text(label),
        ),
      ],
    );
  }
}

/// Two lightweight, GPU-friendly transition flourishes painted above the pages:
/// a chromatic aroma ring from the selected dock item, and a warm sunrise wash
/// that blooms from the theme button when day and night trade places.
class _ShellEffectsPainter extends CustomPainter {
  _ShellEffectsPainter({
    required this.rippleProgress,
    required this.rippleOrigin,
    required this.bloomProgress,
    required this.bloomOrigin,
    required this.colors,
  });

  final double rippleProgress;
  final Offset rippleOrigin;
  final double bloomProgress;
  final Offset bloomOrigin;
  final DailyColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (rippleProgress > 0 && rippleProgress < 1) {
      _paintAroma(canvas, size);
    }
    if (bloomProgress > 0 && bloomProgress < 1) {
      _paintBloom(canvas, size);
    }
  }

  void _paintAroma(Canvas canvas, Size size) {
    final eased = Curves.easeOutCubic.transform(rippleProgress);
    final fade = (1 - rippleProgress).clamp(0.0, 1.0);
    final maxRadius = size.longestSide * 0.92;
    final radius = 20 + eased * maxRadius;
    canvas.drawCircle(
      rippleOrigin,
      radius * 0.72,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                colors.ambientA.withValues(alpha: 0.18 * fade),
                colors.ambientB.withValues(alpha: 0.08 * fade),
                Colors.transparent,
              ],
              stops: const [0.0, 0.52, 1.0],
            ).createShader(
              Rect.fromCircle(center: rippleOrigin, radius: radius * 0.72),
            ),
    );
    final echoes = <({double offset, Color color, double width})>[
      (offset: -2.4, color: colors.ambientA, width: 2.2),
      (offset: 0.0, color: colors.glassSpecular, width: 1.5),
      (offset: 2.4, color: colors.ambientB, width: 2.2),
    ];
    for (final echo in echoes) {
      final r = radius + echo.offset;
      if (r <= 0) continue;
      canvas.drawCircle(
        rippleOrigin,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = echo.width
          ..color = echo.color.withValues(
            alpha: (echo.offset == 0 ? 0.38 : 0.27) * fade,
          ),
      );
    }
  }

  void _paintBloom(Canvas canvas, Size size) {
    final eased = Curves.easeOutCubic.transform(bloomProgress);
    final fade = (1 - bloomProgress).clamp(0.0, 1.0);
    final reach = size.longestSide * 1.08;
    final radius = 28 + eased * reach;
    // Soft coloured wash riding the wavefront.
    final washRadius = radius + 56;
    canvas.drawCircle(
      bloomOrigin,
      washRadius,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                Colors.transparent,
                colors.primaryStart.withValues(alpha: 0.0),
                colors.primaryStart.withValues(alpha: 0.20 * fade),
                colors.accent.withValues(alpha: 0.16 * fade),
                colors.secondary.withValues(alpha: 0.08 * fade),
                Colors.transparent,
              ],
              stops: const [0.0, 0.62, 0.80, 0.90, 0.97, 1.0],
            ).createShader(
              Rect.fromCircle(center: bloomOrigin, radius: washRadius),
            ),
    );
    // A wide translucent front and two thin chromatic echoes.
    canvas.drawCircle(
      bloomOrigin,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26 * fade + 4
        ..color = colors.primaryStart.withValues(alpha: 0.16 * fade),
    );
    canvas.drawCircle(
      bloomOrigin,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = colors.glassSpecular.withValues(alpha: 0.62 * fade),
    );
    canvas.drawCircle(
      bloomOrigin,
      radius + 4.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = colors.accent.withValues(alpha: 0.28 * fade),
    );
    canvas.drawCircle(
      bloomOrigin,
      radius - 4.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = colors.secondary.withValues(alpha: 0.22 * fade),
    );
  }

  @override
  bool shouldRepaint(covariant _ShellEffectsPainter oldDelegate) {
    return oldDelegate.rippleProgress != rippleProgress ||
        oldDelegate.rippleOrigin != rippleOrigin ||
        oldDelegate.bloomProgress != bloomProgress ||
        oldDelegate.bloomOrigin != bloomOrigin ||
        oldDelegate.colors != colors;
  }
}
