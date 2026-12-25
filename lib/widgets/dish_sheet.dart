import 'package:material_ui/material_ui.dart';

import '../logic/daily_controller.dart';
import '../models/daily_models.dart';
import '../theme/daily_theme.dart';
import 'daily_common.dart';
import 'liquid_glass.dart';
import 'sheet_frame.dart';

Future<void> showDishSheet(BuildContext context, DailyController controller) {
  return showDailyModalSheet<void>(
    context,
    (sheetContext) => _DishSheet(controller: controller),
  );
}

class _DishSheet extends StatefulWidget {
  const _DishSheet({required this.controller});

  final DailyController controller;

  @override
  State<_DishSheet> createState() => _DishSheetState();
}

class _DishSheetState extends State<_DishSheet> {
  late final TextEditingController _name;
  final FocusNode _nameFocus = FocusNode();
  DishKind _kind = DishKind.meal;
  late int _selectedColor;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _selectedColor = _leastUsedColor();
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  int _leastUsedColor() {
    final counts = List<int>.filled(kDishColorCount, 0);
    for (final dish in widget.controller.dishes) {
      counts[dish.colorIndex % kDishColorCount]++;
    }
    var best = 0;
    for (var i = 1; i < counts.length; i++) {
      if (counts[i] < counts[best]) best = i;
    }
    return best;
  }

  void _add() {
    FocusScope.of(context).unfocus();
    try {
      widget.controller.addDish(
        _name.text,
        colorIndex: _selectedColor,
        kind: _kind,
      );
      _name.clear();
      setState(() {
        _error = null;
        _selectedColor = _leastUsedColor();
      });
    } on DailyException catch (error) {
      setState(() => _error = error.message);
    }
  }

  void _toggle(Dish dish) {
    try {
      widget.controller.toggleDish(dish.id);
      if (_error != null) setState(() => _error = null);
    } on DailyException catch (error) {
      setState(() => _error = error.message);
    }
  }

  void _remove(Dish dish) {
    try {
      widget.controller.deleteDish(dish.id);
      if (_error != null) setState(() => _error = null);
    } on DailyException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, child) {
        final dishes = controller.dishes;
        return DailySheetFrame(
          title: '菜品',
          subtitle: '已上转盘 ${controller.enabledDishCount} / $kMaxWheelDishes',
          onClose: () => Navigator.of(context).pop(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DailyTextField(
                      controller: _name,
                      focusNode: _nameFocus,
                      hintText: '添加新菜',
                      maxLength: kMaxDishNameRunes,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _add(),
                      onChanged: (_) => setState(() => _error = null),
                    ),
                  ),
                  const SizedBox(width: 10),
                  PressableScale(
                    onTap: _add,
                    semanticLabel: '添加菜品',
                    haptic: HapticKind.light,
                    scaleDown: 0.9,
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [colors.primaryStart, colors.primaryEnd],
                        ),
                        border: Border.all(
                          color: colors.glassSpecular.withValues(alpha: 0.5),
                          width: 1.1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: colors.primaryGlow,
                            blurRadius: 18,
                            offset: const Offset(0, 7),
                            spreadRadius: -4,
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.add_rounded,
                        size: 28,
                        color: colors.primaryForeground,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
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
              const SizedBox(height: 7),
              Wrap(
                spacing: 1,
                runSpacing: 0,
                children: [
                  for (var i = 0; i < kDishColorCount; i++)
                    PressableScale(
                      onTap: () => setState(() => _selectedColor = i),
                      semanticLabel: '第 ${i + 1} 种颜色',
                      haptic: HapticKind.selection,
                      scaleDown: 0.88,
                      child: SizedBox(
                        width: 42,
                        height: 38,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutCubic,
                            width: _selectedColor == i ? 30 : 26,
                            height: _selectedColor == i ? 30 : 26,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: dishColor(i),
                              border: Border.all(
                                color: _selectedColor == i
                                    ? colors.ink
                                    : Colors.white.withValues(alpha: 0.55),
                                width: _selectedColor == i ? 2.1 : 1.2,
                              ),
                              boxShadow: _selectedColor == i
                                  ? [
                                      BoxShadow(
                                        color: dishColor(i)
                                            .withValues(alpha: 0.5),
                                        blurRadius: 9,
                                        offset: const Offset(0, 3),
                                        spreadRadius: -1,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: _selectedColor == i
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 17,
                                    color: kDishInk,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 7),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.danger.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: colors.danger.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: colors.danger,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 12.3,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                            color: colors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 7),
              Divider(color: colors.divider),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(top: 4, bottom: 6),
                  itemCount: dishes.length,
                  separatorBuilder: (context, index) =>
                      Divider(color: colors.divider.withValues(alpha: 0.7)),
                  itemBuilder: (context, index) {
                    final dish = dishes[index];
                    return _DishRow(
                      key: ValueKey(dish.id),
                      dish: dish,
                      colors: colors,
                      onToggle: () => _toggle(dish),
                      onRemove: dish.isDefault ? null : () => _remove(dish),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DishRow extends StatelessWidget {
  const _DishRow({
    super.key,
    required this.dish,
    required this.colors,
    required this.onToggle,
    this.onRemove,
  });

  final Dish dish;
  final DailyColors colors;
  final VoidCallback onToggle;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  dish.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: dish.enabled ? colors.ink : colors.inkSoft,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  dish.enabled ? dish.kind.label : '${dish.kind.label} · 已隐藏',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 10.8,
                    fontWeight: FontWeight.w500,
                    height: 1.25,
                    color: colors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          if (onRemove != null)
            PressableScale(
              onTap: onRemove,
              semanticLabel: '删除菜品${dish.name}',
              haptic: HapticKind.light,
              scaleDown: 0.86,
              child: SizedBox(
                width: 42,
                height: 46,
                child: Center(
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: colors.inkSoft.withValues(alpha: 0.82),
                  ),
                ),
              ),
            )
          else
            const SizedBox(width: 8),
          SoftSwitch(
            value: dish.enabled,
            onChanged: onToggle,
            semanticLabel: '${dish.name}上转盘开关',
          ),
        ],
      ),
    );
  }
}
