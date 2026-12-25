import 'package:material_ui/material_ui.dart';

import '../logic/date_helpers.dart';
import '../logic/daily_controller.dart';
import '../models/daily_models.dart';
import '../theme/daily_theme.dart';
import 'liquid_glass.dart';
import 'sheet_frame.dart';

Future<MealRecord?> showMealSheet(
  BuildContext context,
  DailyController controller,
) {
  return showDailyModalSheet<MealRecord>(
    context,
    (sheetContext) => _MealSheet(controller: controller),
  );
}

class _MealSheet extends StatefulWidget {
  const _MealSheet({required this.controller});

  final DailyController controller;

  @override
  State<_MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends State<_MealSheet> {
  late final TextEditingController _name;
  late MealPeriod _period;
  late DishKind _kind;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _period = periodForHour(widget.controller.now.hour);
    _kind = _period == MealPeriod.tea ? DishKind.dessert : DishKind.meal;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _chooseDish(Dish dish) {
    _name.value = TextEditingValue(
      text: dish.name,
      selection: TextSelection.collapsed(offset: dish.name.length),
    );
    setState(() {
      _kind = dish.kind;
      _error = null;
    });
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '先告诉我吃了什么吧。');
      return;
    }
    try {
      final record = widget.controller.recordMeal(
        dishName: name,
        period: _period,
        kind: _kind,
        source: 'manual',
      );
      Navigator.of(context).pop(record);
    } on DailyException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final controller = widget.controller;
    return DailySheetFrame(
      title: '记一餐',
      onClose: () => Navigator.of(context).pop(),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final period in MealPeriod.values)
                  ChoiceChipPill(
                    label: period.label,
                    selected: _period == period,
                    onTap: () => setState(() => _period = period),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ChoiceChipPill(
                  label: DishKind.meal.label,
                  icon: Icons.ramen_dining_rounded,
                  selected: _kind == DishKind.meal,
                  onTap: () => setState(() => _kind = DishKind.meal),
                  height: 34,
                  fontSize: 12.5,
                ),
                const SizedBox(width: 7),
                ChoiceChipPill(
                  label: DishKind.dessert.label,
                  icon: Icons.icecream_rounded,
                  selected: _kind == DishKind.dessert,
                  onTap: () => setState(() => _kind = DishKind.dessert),
                  height: 34,
                  fontSize: 12.5,
                ),
              ],
            ),
            const SizedBox(height: 12),
            DailyTextField(
              controller: _name,
              hintText: '吃了什么？',
              maxLength: 20,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 15,
                    color: colors.danger,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (controller.dishes.isNotEmpty) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: controller.dishes.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 7),
                  itemBuilder: (context, index) {
                    final dish = controller.dishes[index];
                    return _QuickPick(
                      dish: dish,
                      selected: _name.text.trim() == dish.name,
                      onTap: () => _chooseDish(dish),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 18),
            PrimaryButton(
              label: '记下',
              icon: Icons.check_rounded,
              expand: true,
              onTap: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickPick extends StatelessWidget {
  const _QuickPick({
    required this.dish,
    required this.selected,
    required this.onTap,
  });

  final Dish dish;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    return PressableScale(
      onTap: onTap,
      semanticLabel: '选择${dish.name}',
      haptic: HapticKind.selection,
      scaleDown: 0.95,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(7, 6, 11, 6),
        decoration: BoxDecoration(
          color: selected
              ? colors.accent.withValues(alpha: 0.18)
              : colors.ink.withValues(alpha: 0.045),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? colors.accent.withValues(alpha: 0.5)
                : colors.ink.withValues(alpha: 0.09),
            width: 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: dishColor(dish.colorIndex),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.65),
                  width: 0.9,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              dish.name,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.2,
                color: colors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
