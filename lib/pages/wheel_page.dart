import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/daily_controller.dart';
import '../logic/date_helpers.dart';
import '../logic/frame_throttle.dart';
import '../logic/wheel_math.dart';
import '../models/daily_models.dart';
import '../theme/daily_theme.dart';
import '../widgets/daily_common.dart';
import '../widgets/dish_sheet.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/meal_history_sheet.dart';
import '../widgets/sheet_frame.dart';
import '../widgets/wheel_view.dart';

class WheelPage extends StatefulWidget {
  const WheelPage({super.key, required this.controller});

  final DailyController controller;

  @override
  State<WheelPage> createState() => _WheelPageState();
}

class _WheelPageState extends State<WheelPage> with TickerProviderStateMixin {
  late final AnimationController _spin;
  late final AnimationController _kick;
  late final AnimationController _burst;
  late final AnimationController _aura;
  late final FrameThrottle _auraThrottle;
  late final AnimationController _morph;
  late final ValueNotifier<double> _rotation;
  final math.Random _random = math.Random();

  double _startRotation = 0;
  double _targetRotation = 0;
  bool _spinning = false;
  int _round = 0;
  int _lastTickSlice = -1;
  DateTime _lastTickAt = DateTime.fromMillisecondsSinceEpoch(0);
  String? _resultDishId;
  MealPeriod _resultPeriod = MealPeriod.lunch;
  bool _justRecorded = false;

  @override
  void initState() {
    super.initState();
    // Start on a wedge boundary so the pointer never hides an idle label.
    _rotation = ValueNotifier<double>(0);
    _spin =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 5200),
          )
          ..addListener(_onSpinTick)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) _completeSpin();
          });
    _kick = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 170),
    );
    _burst = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _aura = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
    _auraThrottle = FrameThrottle(_aura);
    _morph = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
  }

  @override
  void dispose() {
    _spin.dispose();
    _kick.dispose();
    _burst.dispose();
    _auraThrottle.dispose();
    _aura.dispose();
    _morph.dispose();
    _rotation.dispose();
    widget.controller.spinEnergy.value = 0;
    super.dispose();
  }

  void _spinWheel() {
    if (_spinning) return;
    final dishes = widget.controller.wheelDishes;
    if (dishes.length < kMinDishesPerKind) {
      DailySnack.show(context, '先准备至少两道菜吧。', icon: Icons.info_outline_rounded);
      return;
    }
    final index = _random.nextInt(dishes.length);
    final plan = planSpin(
      currentRotation: _rotation.value,
      count: dishes.length,
      index: index,
      jitterFraction: (_random.nextDouble() * 2 - 1) * 0.28,
      turns: 6 + _random.nextInt(2),
    );
    _lastTickSlice = sliceAtPointer(_rotation.value, dishes.length);
    _lastTickAt = DateTime.fromMillisecondsSinceEpoch(0);
    setState(() {
      _spinning = true;
      _round++;
      _startRotation = _rotation.value;
      _targetRotation = plan.targetRotation;
      _resultDishId = null;
      _justRecorded = false;
    });
    _kick.reset();
    _burst.reset();
    _spin.duration = Duration(milliseconds: 5000 + _random.nextInt(420));
    _spin.forward(from: 0);
  }

  void _onSpinTick() {
    if (!_spinning) return;
    final raw = _spin.value;
    final eased = Curves.easeOutCubic.transform(raw);
    final rotation =
        _startRotation + (_targetRotation - _startRotation) * eased;
    final dishes = widget.controller.wheelDishes;
    if (dishes.length >= 2) {
      final slice = sliceAtPointer(rotation, dishes.length);
      final now = DateTime.now();
      if (slice != _lastTickSlice &&
          raw < 0.985 &&
          now.difference(_lastTickAt).inMilliseconds >= 44) {
        _lastTickSlice = slice;
        _lastTickAt = now;
        HapticFeedback.selectionClick();
        _kick.forward(from: 0);
      }
    }
    widget.controller.spinEnergy.value = raw >= 1.0
        ? 0.0
        : math.sin(math.pi * raw) * 0.92;
    // Only the wheel's rotation layer listens to this notifier. The rest of the
    // page stays untouched during the spin, keeping UI work minimal at 120 Hz.
    _rotation.value = rotation;
  }

  void _completeSpin() {
    if (!_spinning) return;
    final dishes = widget.controller.wheelDishes;
    if (dishes.isEmpty) {
      setState(() {
        _spinning = false;
        _rotation.value = _targetRotation;
      });
      widget.controller.spinEnergy.value = 0;
      return;
    }
    final actual = sliceAtPointer(_targetRotation, dishes.length);
    final dish = dishes[actual % dishes.length];
    HapticFeedback.mediumImpact();
    widget.controller.spinEnergy.value = 0;
    _rotation.value = _targetRotation;
    setState(() {
      _spinning = false;
      _resultDishId = dish.id;
      _resultPeriod = periodForHour(widget.controller.now.hour);
      _justRecorded = false;
    });
    _burst.forward(from: 0);
  }

  void _changeMode(WheelMode mode) {
    if (_spinning || widget.controller.wheelMode == mode) return;
    HapticFeedback.selectionClick();
    widget.controller.setWheelMode(mode);
    _rotation.value = 0;
    _burst.reset();
    setState(() {
      _resultDishId = null;
      _justRecorded = false;
    });
    _morph.forward(from: 0);
  }

  Future<void> _manageDishes() async {
    final before = widget.controller.wheelDishes
        .map((d) => '${d.id}:${d.name}:${d.colorIndex}')
        .join('|');
    await showDishSheet(context, widget.controller);
    if (!mounted) return;
    final after = widget.controller.wheelDishes
        .map((d) => '${d.id}:${d.name}:${d.colorIndex}')
        .join('|');
    if (before != after) {
      _rotation.value = 0;
      _morph.forward(from: 0);
      setState(() {});
    }
  }

  Future<void> _openHistory() async {
    await showMealHistorySheet(context, widget.controller);
  }

  void _recordResult(Dish dish) {
    if (_justRecorded || _spinning) return;
    try {
      final record = widget.controller.recordMeal(
        dishName: dish.name,
        period: _resultPeriod,
        colorIndex: dish.colorIndex,
        kind: dish.kind,
        source: 'wheel',
      );
      HapticFeedback.heavyImpact();
      setState(() => _justRecorded = true);
      DailySnack.show(
        context,
        '已记入今日食单 · ${record.dishName}',
        icon: Icons.restaurant_rounded,
      );
    } on DailyException catch (error) {
      DailySnack.show(context, error.message, icon: Icons.info_outline_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final colors = Theme.of(context).extension<DailyColors>()!;
    final night = Theme.of(context).brightness == Brightness.dark;
    final dishes = controller.wheelDishes;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final wheelSize = math.min(screenWidth - 40.0, 326.0);
    Dish? result;
    if (_resultDishId != null) {
      for (final dish in controller.dishes) {
        if (dish.id == _resultDishId) {
          result = dish;
          break;
        }
      }
    }
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.only(bottom: 112 + bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 2, 20, 0),
            child: Reveal(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '今天吃什么？',
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                      ),
                      GlassIconButton(
                        icon: Icons.history_rounded,
                        semanticLabel: '食记',
                        size: 44,
                        iconSize: 21,
                        onTap: _openHistory,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _WheelModeSelector(
                    mode: controller.wheelMode,
                    enabled: !_spinning,
                    onChanged: _changeMode,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Reveal(
              delay: const Duration(milliseconds: 65),
              offsetY: 18,
              child: AnimatedBuilder(
                animation: _morph,
                child: SizedBox(
                  width: wheelSize,
                  height: wheelSize,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: WheelGlowPainter(
                              animation: reduceMotion
                                  ? kAlwaysCompleteAnimation
                                  : _auraThrottle,
                              colors: colors,
                            ),
                          ),
                        ),
                      ),
                      ValueListenableBuilder<double>(
                        valueListenable: _rotation,
                        builder: (context, angle, child) => AnimatedBuilder(
                          animation: reduceMotion
                              ? kAlwaysCompleteAnimation
                              : _auraThrottle,
                          child: child,
                          builder: (context, child) {
                            // A barely perceptible idle sway keeps the wheel
                            // alive and warms its rotation layer before a spin.
                            final sway = _spinning || reduceMotion
                                ? 0.0
                                : math.sin(_auraThrottle.value * math.pi * 2) *
                                      0.014;
                            return Transform.rotate(
                              angle: angle + sway,
                              child: child,
                            );
                          },
                        ),
                        child: WheelTexture(
                          dishes: dishes,
                          night: night,
                          specular: colors.glassSpecular,
                          warmRim: colors.glassWarmRim,
                          ink: colors.ink,
                          logicalSize: wheelSize,
                          pixelRatio: MediaQuery.devicePixelRatioOf(context),
                        ),
                      ),
                      Positioned.fill(
                        child: CelebrationBurst(
                          progress: _burst,
                          colors: colors,
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: WheelOrbitPainter(
                              animation: reduceMotion
                                  ? kAlwaysCompleteAnimation
                                  : _auraThrottle,
                              colors: colors,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: -2,
                        child: AnimatedBuilder(
                          animation: _kick,
                          builder: (context, child) => WheelPointer(
                            kick: pointerKick(_kick.value),
                            colors: colors,
                          ),
                        ),
                      ),
                      WheelHub(
                        spinning: _spinning,
                        onTap: _spinWheel,
                        size: 80,
                      ),
                    ],
                  ),
                ),
                builder: (context, child) {
                  final t = Curves.easeOutCubic.transform(_morph.value);
                  final wave = math.sin(math.pi * t);
                  return Transform.rotate(
                    angle: wave * 0.26,
                    child: Transform.scale(
                      scale: 1.0 - 0.065 * wave,
                      child: child,
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AnimatedSwitcher(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 380),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final curved = CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                );
                return FadeTransition(
                  opacity: curved,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.07),
                      end: Offset.zero,
                    ).animate(curved),
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.975,
                        end: 1,
                      ).animate(curved),
                      child: child,
                    ),
                  ),
                );
              },
              child: _spinning
                  ? _SpinHint(key: const ValueKey('spin-hint'), colors: colors)
                  : result != null
                  ? _ResultCard(
                      key: ValueKey('result-$_round-${result.id}'),
                      dish: result,
                      period: _resultPeriod,
                      justRecorded: _justRecorded,
                      colors: colors,
                      night: night,
                      onPeriod: (period) =>
                          setState(() => _resultPeriod = period),
                      onRecord: () => _recordResult(result!),
                      onSpinAgain: _spinWheel,
                    )
                  : _IdleControls(
                      key: const ValueKey('idle-controls'),
                      onSpin: _spinWheel,
                      onManage: _manageDishes,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WheelModeSelector extends StatelessWidget {
  const _WheelModeSelector({
    required this.mode,
    required this.enabled,
    required this.onChanged,
  });

  final WheelMode mode;
  final bool enabled;
  final ValueChanged<WheelMode> onChanged;

  static const _icons = [
    Icons.ramen_dining_rounded,
    Icons.icecream_rounded,
    Icons.auto_awesome_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Opacity(
      opacity: enabled ? 1.0 : 0.62,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(23),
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
        child: SizedBox(
          height: 46,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = constraints.maxWidth / WheelMode.values.length;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 330),
                    curve: Curves.easeOutCubic,
                    left: mode.index * itemWidth + 4,
                    top: 4,
                    bottom: 4,
                    width: itemWidth - 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.ink,
                        borderRadius: BorderRadius.circular(19),
                        boxShadow: [
                          BoxShadow(
                            color: colors.glassShadow.withValues(alpha: 0.20),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                            spreadRadius: -3,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (final item in WheelMode.values)
                        Expanded(
                          child: PressableScale(
                            onTap: enabled ? () => onChanged(item) : null,
                            semanticLabel: '${item.label}转盘',
                            haptic: HapticKind.none,
                            scaleDown: 0.94,
                            child: SizedBox(
                              height: 46,
                              child: Center(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _icons[item.index],
                                      size: 16,
                                      color: item == mode
                                          ? colors.scrimColor
                                          : colors.inkSoft,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      item.label,
                                      style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 13.2,
                                        fontWeight: item == mode
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        height: 1.15,
                                        color: item == mode
                                            ? colors.scrimColor
                                            : colors.inkSoft,
                                      ),
                                    ),
                                  ],
                                ),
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
      ),
    );
  }
}

class _SpinHint extends StatelessWidget {
  const _SpinHint({super.key, required this.colors});

  final DailyColors colors;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 110,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              size: 19,
              color: colors.accentText,
            ),
            const SizedBox(width: 7),
            Text(
              '正在挑选…',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                height: 1.3,
                color: colors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IdleControls extends StatelessWidget {
  const _IdleControls({
    super.key,
    required this.onSpin,
    required this.onManage,
  });

  final VoidCallback onSpin;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: PrimaryButton(
              label: '开转',
              icon: Icons.autorenew_rounded,
              expand: true,
              onTap: onSpin,
              semanticLabel: '开始转动美食转盘',
            ),
          ),
          const SizedBox(width: 10),
          GlassPillButton(
            label: '菜品',
            icon: Icons.tune_rounded,
            height: 54,
            onTap: onManage,
            semanticLabel: '管理菜品',
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    super.key,
    required this.dish,
    required this.period,
    required this.justRecorded,
    required this.colors,
    required this.night,
    required this.onPeriod,
    required this.onRecord,
    required this.onSpinAgain,
  });

  final Dish dish;
  final MealPeriod period;
  final bool justRecorded;
  final DailyColors colors;
  final bool night;
  final ValueChanged<MealPeriod> onPeriod;
  final VoidCallback onRecord;
  final VoidCallback onSpinAgain;

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      spec: GlassSpec.frosted,
      padding: const EdgeInsets.fromLTRB(17, 14, 17, 15),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dish.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontSize: 27, height: 1.25),
          ),
          const SizedBox(height: 10),
          IgnorePointer(
            ignoring: justRecorded,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: justRecorded ? 0.58 : 1.0,
              child: Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [
                  for (final p in MealPeriod.values)
                    ChoiceChipPill(
                      label: p.label,
                      selected: period == p,
                      onTap: () => onPeriod(p),
                      height: 31,
                      fontSize: 11.6,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: justRecorded
                    ? Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: colors.secondary.withValues(
                            alpha: night ? 0.16 : 0.14,
                          ),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: colors.secondary.withValues(
                              alpha: night ? 0.40 : 0.34,
                            ),
                            width: 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 19,
                              color: colors.success,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              '已记下',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 14.3,
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                                color: colors.success,
                              ),
                            ),
                          ],
                        ),
                      )
                    : PrimaryButton(
                        label: '记下',
                        icon: Icons.restaurant_rounded,
                        expand: true,
                        height: 48,
                        onTap: onRecord,
                        semanticLabel: '把${dish.name}记入今日食单',
                      ),
              ),
              const SizedBox(width: 8),
              GlassPillButton(
                label: '再转',
                icon: Icons.refresh_rounded,
                height: 48,
                onTap: onSpinAgain,
                semanticLabel: '再转一次',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
