import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme/daily_theme.dart';
import 'liquid_glass.dart';

/// Opens a keyboard-aware, transparent modal sheet. Its surface is frosted
/// glass with a warm paper tint so forms remain calm and readable.
Future<T?> showDailyModalSheet<T>(BuildContext context, WidgetBuilder builder) {
  final theme = Theme.of(context);
  final night = theme.brightness == Brightness.dark;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: night ? 0.56 : 0.30),
    elevation: 0,
    builder: (sheetContext) {
      final media = MediaQuery.of(sheetContext);
      final maxHeight =
          (media.size.height - media.viewInsets.bottom - media.padding.top - 12)
              .clamp(280.0, media.size.height * 0.92);
      return AnimatedPadding(
        duration: const Duration(milliseconds: 190),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: _SheetSurface(child: Builder(builder: builder)),
        ),
      );
    },
  );
}

class _SheetSurface extends StatelessWidget {
  const _SheetSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final night = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 26, sigmaY: 26),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.sheetBackground.withValues(
                alpha: night ? 0.94 : 0.95,
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.sheetBackground.withValues(alpha: night ? 0.96 : 0.97),
                  colors.sheetBackground.withValues(alpha: night ? 0.92 : 0.93),
                  Color.lerp(
                    colors.sheetBackground,
                    colors.accent,
                    night ? 0.05 : 0.04,
                  )!.withValues(alpha: 0.95),
                ],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(32),
              ),
              border: Border(
                top: BorderSide(color: colors.sheetBorder, width: 1.2),
              ),
            ),
            child: SafeArea(top: false, child: child),
          ),
        ),
      ),
    );
  }
}

class DailySheetFrame extends StatelessWidget {
  const DailySheetFrame({
    super.key,
    required this.title,
    required this.onClose,
    required this.child,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4.5,
              decoration: BoxDecoration(
                color: colors.ink.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontSize: 25),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13,
                          height: 1.45,
                          color: colors.inkSoft,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              GlassIconButton(
                icon: Icons.close_rounded,
                semanticLabel: '关闭',
                size: 44,
                iconSize: 20,
                onTap: onClose,
                haptic: HapticKind.light,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Flexible(child: child),
        ],
      ),
    );
  }
}

/// Shared rounded text field used by sheets and the journal editor.
class DailyTextField extends StatelessWidget {
  const DailyTextField({
    super.key,
    required this.controller,
    required this.hintText,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.style,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: 16,
      vertical: 15,
    ),
    this.prefixIcon,
    this.expand = false,
    this.keyboardType,
    this.focusNode,
  });

  final TextEditingController controller;
  final String hintText;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final TextStyle? style;
  final EdgeInsetsGeometry contentPadding;
  final Widget? prefixIcon;
  final bool expand;
  final TextInputType? keyboardType;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final baseStyle =
        style ??
        TextStyle(
          fontFamily: 'Manrope',
          fontSize: 16,
          fontWeight: FontWeight.w600,
          height: 1.5,
          color: colors.ink,
        );
    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      maxLines: maxLines,
      minLines: minLines,
      maxLength: maxLength,
      autofocus: autofocus,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      keyboardType: keyboardType,
      style: baseStyle,
      cursorColor: colors.accent,
      decoration: InputDecoration(
        counterText: '',
        hintText: hintText,
        hintStyle: baseStyle.copyWith(
          color: colors.inkFaint,
          fontWeight: FontWeight.w400,
        ),
        filled: true,
        fillColor: colors.fieldFill,
        prefixIcon: prefixIcon,
        prefixIconColor: colors.accentText,
        contentPadding: contentPadding,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(
            color: colors.ink.withValues(alpha: 0.10),
            width: 1.0,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(
            color: colors.accent.withValues(alpha: 0.72),
            width: 1.5,
          ),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
    return expand ? SizedBox.expand(child: field) : field;
  }
}

/// A small animated segmented chip used for meal periods and day/night choices.
class ChoiceChipPill extends StatelessWidget {
  const ChoiceChipPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.height = 38,
    this.fontSize = 13,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final fg = selected ? colors.scrimColor : colors.inkSoft;
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      haptic: HapticKind.selection,
      scaleDown: 0.94,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: selected ? colors.ink : colors.fieldFill,
          borderRadius: BorderRadius.circular(height / 2),
          border: Border.all(
            color: selected ? colors.ink : colors.ink.withValues(alpha: 0.10),
            width: 1.0,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: colors.glassShadow.withValues(alpha: 0.18),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                    spreadRadius: -3,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: fontSize + 3, color: fg),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: fontSize,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                height: 1.1,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
