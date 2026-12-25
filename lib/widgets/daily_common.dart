import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/daily_theme.dart';

/// Gentle staggered entrance for page sections. Respects the system's
/// "remove animations" accessibility preference.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offsetY = 16,
    this.duration = const Duration(milliseconds: 520),
  });

  final Widget child;
  final Duration delay;
  final double offsetY;
  final Duration duration;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _timer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce || widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    return AnimatedBuilder(
      animation: curved,
      child: widget.child,
      builder: (context, child) {
        final t = curved.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * widget.offsetY),
            child: child,
          ),
        );
      },
    );
  }
}

class DailySnack {
  const DailySnack._();

  static void show(
    BuildContext context,
    String message, {
    IconData icon = Icons.check_circle_rounded,
    double bottom = 100,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    final theme = Theme.of(context);
    final fg = theme.snackBarTheme.contentTextStyle?.color ?? Colors.white;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 2200),
        margin: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          bottom + MediaQuery.paddingOf(context).bottom,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: fg),
            const SizedBox(width: 9),
            Flexible(child: Text(message)),
          ],
        ),
      ),
    );
  }
}

class MoodChip extends StatelessWidget {
  const MoodChip({
    super.key,
    required this.mood,
    required this.night,
    this.dense = false,
  });

  final MoodStyle mood;
  final bool night;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final fg = mood.foreground(night: night);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 4.5 : 6,
      ),
      decoration: BoxDecoration(
        color: mood.fill.withValues(alpha: night ? 0.16 : 0.42),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: mood.fill.withValues(alpha: night ? 0.26 : 0.55),
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(mood.icon, size: dense ? 13 : 15, color: fg),
          SizedBox(width: dense ? 4 : 5),
          Text(
            mood.label,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: dense ? 11.5 : 12.5,
              fontWeight: FontWeight.w700,
              height: 1.1,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class SoftSwitch extends StatelessWidget {
  const SoftSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
  });

  final bool value;
  final VoidCallback onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    return Semantics(
      toggled: value,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged();
        },
        child: SizedBox(
          width: 54,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              width: 46,
              height: 28,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: value ? colors.secondary : colors.switchOff,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: value
                      ? colors.secondary.withValues(alpha: 0.75)
                      : colors.ink.withValues(alpha: 0.08),
                  width: 1,
                ),
                boxShadow: value
                    ? [
                        BoxShadow(
                          color: colors.secondary.withValues(alpha: 0.24),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                          spreadRadius: -2,
                        ),
                      ]
                    : null,
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: value
                        ? colors.secondaryOn
                        : colors.ink.withValues(alpha: 0.68),
                    boxShadow: [
                      BoxShadow(
                        color: colors.glassShadow.withValues(alpha: 0.22),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small floating badge used for counts and status labels.
class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: colors.accent.withValues(alpha: 0.24),
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: colors.accentText),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              height: 1.1,
              color: colors.accentText,
            ),
          ),
        ],
      ),
    );
  }
}
