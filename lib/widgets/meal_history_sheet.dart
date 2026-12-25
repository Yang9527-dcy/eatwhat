import 'package:material_ui/material_ui.dart';

import '../logic/date_helpers.dart';
import '../logic/daily_controller.dart';
import '../models/daily_models.dart';
import '../theme/daily_theme.dart';
import 'liquid_glass.dart';
import 'sheet_frame.dart';

/// One tap from today's plate or the wheel: every meal ever recorded, grouped
/// by day, newest first. Kept deliberately quiet: a date, a dish, a time.
Future<void> showMealHistorySheet(
  BuildContext context,
  DailyController controller,
) {
  return showDailyModalSheet<void>(
    context,
    (sheetContext) => _MealHistorySheet(controller: controller),
  );
}

class _MealHistorySheet extends StatelessWidget {
  const _MealHistorySheet({required this.controller});

  final DailyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, child) {
        final meals = controller.meals;
        final groups = <String, List<MealRecord>>{};
        for (final meal in meals) {
          groups.putIfAbsent(meal.dateKey, () => <MealRecord>[]).add(meal);
        }
        final keys = groups.keys.toList()..sort((a, b) => b.compareTo(a));
        for (final list in groups.values) {
          list.sort((a, b) {
            final p = a.period.index.compareTo(b.period.index);
            return p != 0 ? p : a.createdAt.compareTo(b.createdAt);
          });
        }
        final now = controller.now;
        return DailySheetFrame(
          title: '食记',
          onClose: () => Navigator.of(context).pop(),
          child: meals.isEmpty
              ? SizedBox(
                  height: 200,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 34,
                          color: colors.inkFaint,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '还没有食记',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: colors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 14),
                  itemCount: keys.length,
                  itemBuilder: (context, groupIndex) {
                    final key = keys[groupIndex];
                    final date = DateTime.tryParse(key) ?? now;
                    final dayMeals = groups[key]!;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(
                            top: groupIndex == 0 ? 0 : 15,
                            bottom: 6,
                            left: 4,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: colors.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                entryDayLabel(date, now),
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.25,
                                  color: colors.accentText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final meal in dayMeals)
                          _HistoryRow(
                            key: ValueKey(meal.id),
                            meal: meal,
                            colors: colors,
                            onDelete: () => controller.deleteMeal(meal.id),
                          ),
                      ],
                    );
                  },
                ),
        );
      },
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    super.key,
    required this.meal,
    required this.colors,
    required this.onDelete,
  });

  final MealRecord meal;
  final DailyColors colors;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: MediaQuery.maybeDisableAnimationsOf(context) ?? false
          ? Duration.zero
          : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 7),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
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
                    '${meal.kind.label} · ${meal.period.label} ${clockLabel(meal.createdAt)}',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 11.8,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                      color: colors.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
            PressableScale(
              onTap: onDelete,
              semanticLabel: '删除食记${meal.dishName}',
              haptic: HapticKind.light,
              scaleDown: 0.86,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: colors.inkFaint,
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
