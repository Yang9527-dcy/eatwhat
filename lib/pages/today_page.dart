import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/date_helpers.dart';
import '../logic/daily_controller.dart';
import '../models/daily_models.dart';
import '../theme/daily_theme.dart';
import '../widgets/daily_common.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/meal_history_sheet.dart';
import '../widgets/meal_sheet.dart';
import 'journal_editor_page.dart';

class TodayPage extends StatelessWidget {
  const TodayPage({super.key, required this.controller});

  final DailyController controller;

  Future<void> _openEditor(BuildContext context, [DiaryEntry? entry]) async {
    final result = await Navigator.of(context).push<String>(
      PageRouteBuilder<String>(
        opaque: false,
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) =>
            JournalEditorPage(controller: controller, entry: entry),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.035),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    if (!context.mounted) return;
    if (result == 'saved') {
      DailySnack.show(
        context,
        entry == null ? '已收进手记' : '手记已更新',
        icon: Icons.auto_stories_rounded,
      );
    } else if (result == 'deleted') {
      DailySnack.show(context, '手记已删除', icon: Icons.delete_outline_rounded);
    }
  }

  Future<void> _addMeal(BuildContext context) async {
    final record = await showMealSheet(context, controller);
    if (!context.mounted || record == null) return;
    DailySnack.show(
      context,
      '已记入今日食单 · ${record.dishName}',
      icon: Icons.restaurant_rounded,
    );
  }

  Future<void> _openHistory(BuildContext context) =>
      showMealHistorySheet(context, controller);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final now = controller.now;
    final meals = controller.todayMeals;
    final entries = controller.entries;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.only(bottom: 116 + bottomInset),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: Reveal(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${monthDay(now)} · ${weekdayCN(now)}',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    height: 1.2,
                    color: colors.accentText,
                  ),
                ),
                const SizedBox(height: 11),
                Text(
                  '把今天，\n尝一口。',
                  style: Theme.of(context).textTheme.displayLarge,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 19),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Reveal(
            delay: const Duration(milliseconds: 60),
            child: _TodayMealsCard(
              meals: meals,
              onAdd: () => _addMeal(context),
              onHistory: () => _openHistory(context),
              onDelete: (meal) {
                controller.deleteMeal(meal.id);
                DailySnack.show(
                  context,
                  '已移除 · ${meal.dishName}',
                  icon: Icons.delete_outline_rounded,
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Reveal(
            delay: const Duration(milliseconds: 110),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '手记',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontSize: 23),
                  ),
                ),
                if (entries.isNotEmpty)
                  PrimaryButton(
                    label: '写一篇',
                    icon: Icons.edit_rounded,
                    height: 48,
                    onTap: () => _openEditor(context),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Reveal(
              delay: const Duration(milliseconds: 160),
              child: _EmptyJournalCard(onTap: () => _openEditor(context)),
            ),
          )
        else
          for (var i = 0; i < entries.length; i++)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Reveal(
                delay: Duration(milliseconds: 150 + math.min(i, 5) * 46),
                child: _JournalCard(
                  entry: entries[i],
                  now: now,
                  onTap: () => _openEditor(context, entries[i]),
                ),
              ),
            ),
      ],
    );
  }
}

class _TodayMealsCard extends StatelessWidget {
  const _TodayMealsCard({
    required this.meals,
    required this.onAdd,
    required this.onHistory,
    required this.onDelete,
  });

  final List<MealRecord> meals;
  final VoidCallback onAdd;
  final VoidCallback onHistory;
  final ValueChanged<MealRecord> onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final night = Theme.of(context).brightness == Brightness.dark;
    return LiquidGlass(
      spec: GlassSpec.frosted,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '今日食单',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontSize: 22),
                ),
              ),
              PressableScale(
                onTap: onHistory,
                semanticLabel: '查看食记',
                haptic: HapticKind.light,
                scaleDown: 0.94,
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(21),
                    border: Border.all(
                      color: colors.accent.withValues(alpha: 0.24),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 17,
                        color: colors.accentText,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '食记',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                          color: colors.accentText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: meals.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Row(
                      children: [
                        _BowlDoodle(size: 50, colors: colors),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '还没开动',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                              color: colors.ink,
                            ),
                          ),
                        ),
                        _SoftActionButton(
                          label: '记一餐',
                          icon: Icons.add_rounded,
                          onTap: onAdd,
                        ),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final meal in meals)
                          _MealRow(
                            key: ValueKey(meal.id),
                            meal: meal,
                            night: night,
                            colors: colors,
                            onDelete: () => onDelete(meal),
                          ),
                        const SizedBox(height: 5),
                        _SoftActionButton(
                          label: '记一餐',
                          icon: Icons.add_rounded,
                          onTap: onAdd,
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  const _MealRow({
    super.key,
    required this.meal,
    required this.night,
    required this.colors,
    required this.onDelete,
  });

  final MealRecord meal;
  final bool night;
  final DailyColors colors;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: MediaQuery.maybeDisableAnimationsOf(context) ?? false
          ? Duration.zero
          : const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 8),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    meal.dishName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 15.2,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${meal.period.label} · ${clockLabel(meal.createdAt)}',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 11.6,
                      fontWeight: FontWeight.w500,
                      height: 1.25,
                      color: colors.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
            PressableScale(
              onTap: onDelete,
              semanticLabel: '从今日食单移除${meal.dishName}',
              haptic: HapticKind.selection,
              scaleDown: 0.86,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: colors.inkSoft,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyJournalCard extends StatelessWidget {
  const _EmptyJournalCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    return PressableScale(
      onTap: onTap,
      semanticLabel: '写下第一篇',
      haptic: HapticKind.light,
      scaleDown: 0.978,
      child: LiquidGlass(
        spec: GlassSpec.frosted,
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
        child: Row(
          children: [
            _NotebookDoodle(size: 66, colors: colors),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '写下第一篇',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontSize: 21),
              ),
            ),
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.primaryStart, colors.primaryEnd],
                ),
                border: Border.all(
                  color: colors.glassSpecular.withValues(alpha: 0.45),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: colors.primaryGlow,
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                    spreadRadius: -3,
                  ),
                ],
              ),
              child: Icon(
                Icons.edit_rounded,
                size: 19,
                color: colors.primaryForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JournalCard extends StatelessWidget {
  const _JournalCard({
    required this.entry,
    required this.now,
    required this.onTap,
  });

  final DiaryEntry entry;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final night = Theme.of(context).brightness == Brightness.dark;
    final mood = moodStyleFor(entry.mood);
    return PressableScale(
      onTap: onTap,
      semanticLabel: '打开手记：${entry.title}',
      haptic: HapticKind.selection,
      scaleDown: 0.978,
      child: LiquidGlass(
        spec: GlassSpec.frosted,
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                MoodChip(mood: mood, night: night, dense: true),
                const Spacer(),
                Text(
                  '${entryDayLabel(entry.createdAt, now)} · ${clockLabel(entry.createdAt)}',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                    color: colors.inkSoft,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              entry.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontSize: 21.5, height: 1.36),
            ),
            if (entry.content.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                entry.content,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 14.2,
                  fontWeight: FontWeight.w400,
                  height: 1.72,
                  color: colors.inkSoft,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SoftActionButton extends StatelessWidget {
  const _SoftActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      haptic: HapticKind.light,
      scaleDown: 0.94,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: colors.accent.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(21),
          border: Border.all(
            color: colors.accent.withValues(alpha: 0.24),
            width: 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: colors.accentText),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 13,
                fontWeight: FontWeight.w800,
                height: 1.1,
                color: colors.accentText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BowlDoodle extends StatelessWidget {
  const _BowlDoodle({required this.size, required this.colors});

  final double size;
  final DailyColors colors;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _BowlPainter(colors));
}

class _BowlPainter extends CustomPainter {
  _BowlPainter(this.colors);
  final DailyColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.04
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawCircle(
      Offset(s * 0.54, s * 0.49),
      s * 0.40,
      Paint()..color = colors.warm.withValues(alpha: 0.30),
    );
    final steam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.038
      ..strokeCap = StrokeCap.round
      ..color = colors.accent.withValues(alpha: 0.72);
    for (final dx in [0.38, 0.52, 0.66]) {
      final path = Path()
        ..moveTo(s * dx, s * 0.39)
        ..cubicTo(
          s * (dx - 0.07),
          s * 0.31,
          s * (dx + 0.07),
          s * 0.25,
          s * dx,
          s * 0.17,
        );
      canvas.drawPath(path, steam);
    }
    final bowl = Path()
      ..moveTo(s * 0.17, s * 0.50)
      ..lineTo(s * 0.83, s * 0.50)
      ..cubicTo(s * 0.81, s * 0.70, s * 0.69, s * 0.81, s * 0.50, s * 0.81)
      ..cubicTo(s * 0.31, s * 0.81, s * 0.19, s * 0.70, s * 0.17, s * 0.50)
      ..close();
    canvas.drawPath(
      bowl,
      Paint()..color = colors.accent.withValues(alpha: 0.88),
    );
    canvas.drawPath(bowl, stroke..color = colors.ink.withValues(alpha: 0.74));
    canvas.drawLine(
      Offset(s * 0.13, s * 0.50),
      Offset(s * 0.87, s * 0.50),
      stroke
        ..strokeWidth = s * 0.05
        ..color = colors.ink.withValues(alpha: 0.80),
    );
    canvas.drawLine(
      Offset(s * 0.40, s * 0.86),
      Offset(s * 0.60, s * 0.86),
      stroke
        ..strokeWidth = s * 0.048
        ..color = colors.ink.withValues(alpha: 0.80),
    );
    final leaf = Path()
      ..moveTo(s * 0.62, s * 0.47)
      ..quadraticBezierTo(s * 0.70, s * 0.33, s * 0.83, s * 0.36)
      ..quadraticBezierTo(s * 0.76, s * 0.49, s * 0.62, s * 0.47)
      ..close();
    canvas.drawPath(
      leaf,
      Paint()..color = colors.secondary.withValues(alpha: 0.88),
    );
  }

  @override
  bool shouldRepaint(covariant _BowlPainter oldDelegate) =>
      oldDelegate.colors != colors;
}

class _NotebookDoodle extends StatelessWidget {
  const _NotebookDoodle({required this.size, required this.colors});

  final double size;
  final DailyColors colors;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _NotebookPainter(colors));
}

class _NotebookPainter extends CustomPainter {
  _NotebookPainter(this.colors);
  final DailyColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.032
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = colors.ink.withValues(alpha: 0.72);
    canvas.drawCircle(
      Offset(s * 0.50, s * 0.54),
      s * 0.43,
      Paint()..color = colors.warm.withValues(alpha: 0.32),
    );
    final left = Path()
      ..moveTo(s * 0.48, s * 0.29)
      ..cubicTo(s * 0.38, s * 0.22, s * 0.25, s * 0.22, s * 0.16, s * 0.26)
      ..lineTo(s * 0.16, s * 0.73)
      ..cubicTo(s * 0.27, s * 0.69, s * 0.39, s * 0.71, s * 0.48, s * 0.78)
      ..close();
    final right = Path()
      ..moveTo(s * 0.48, s * 0.29)
      ..cubicTo(s * 0.58, s * 0.22, s * 0.73, s * 0.22, s * 0.84, s * 0.26)
      ..lineTo(s * 0.84, s * 0.73)
      ..cubicTo(s * 0.72, s * 0.69, s * 0.59, s * 0.71, s * 0.48, s * 0.78)
      ..close();
    canvas.drawPath(
      left,
      Paint()..color = colors.glassTintColor.withValues(alpha: 0.88),
    );
    canvas.drawPath(
      right,
      Paint()..color = colors.glassTintColor.withValues(alpha: 0.78),
    );
    canvas.drawPath(left, line);
    canvas.drawPath(right, line);
    final faint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.022
      ..strokeCap = StrokeCap.round
      ..color = colors.ink.withValues(alpha: 0.36);
    for (var i = 0; i < 3; i++) {
      final y = s * (0.40 + i * 0.095);
      canvas.drawLine(
        Offset(s * 0.24, y),
        Offset(s * 0.39, y + s * 0.012),
        faint,
      );
      canvas.drawLine(
        Offset(s * 0.57, y + s * 0.012),
        Offset(s * (0.75 - i * 0.035), y),
        faint,
      );
    }
    final ribbon = Path()
      ..moveTo(s * 0.69, s * 0.235)
      ..lineTo(s * 0.76, s * 0.245)
      ..lineTo(s * 0.74, s * 0.43)
      ..lineTo(s * 0.70, s * 0.39)
      ..lineTo(s * 0.67, s * 0.415)
      ..close();
    canvas.drawPath(ribbon, Paint()..color = colors.accent);
    final spark = Paint()
      ..color = colors.accent
      ..strokeWidth = s * 0.028
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(s * 0.80, s * 0.11),
      Offset(s * 0.80, s * 0.19),
      spark,
    );
    canvas.drawLine(
      Offset(s * 0.76, s * 0.15),
      Offset(s * 0.84, s * 0.15),
      spark,
    );
  }

  @override
  bool shouldRepaint(covariant _NotebookPainter oldDelegate) =>
      oldDelegate.colors != colors;
}
