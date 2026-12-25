import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/daily_controller.dart';
import '../models/daily_models.dart';
import '../theme/daily_theme.dart';
import '../widgets/daily_common.dart';
import '../widgets/liquid_glass.dart';

class AppearancePage extends StatefulWidget {
  const AppearancePage({super.key, required this.controller});

  final DailyController controller;

  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  bool _picking = false;

  Future<void> _pickPhoto() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final applied = await widget.controller.chooseCustomBackground();
      if (!mounted) return;
      if (applied) {
        HapticFeedback.mediumImpact();
        DailySnack.show(context, '底图已换好', icon: Icons.wallpaper_rounded);
      }
    } on DailyException catch (error) {
      if (mounted) {
        DailySnack.show(
          context,
          error.message,
          icon: Icons.info_outline_rounded,
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _removePhoto() async {
    if (_picking) return;
    await widget.controller.removeCustomBackground();
    if (!mounted) return;
    DailySnack.show(context, '已移除自定义底图', icon: Icons.delete_outline_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final colors = Theme.of(context).extension<DailyColors>()!;
    final night = controller.isNight;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final customPath = controller.customBackgroundPath;
    final customActive = controller.backgroundId == kCustomBackgroundId;

    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(20, 4, 20, 122 + bottomInset),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Reveal(
            child: Text(
              '我的日尝',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Reveal(
          delay: const Duration(milliseconds: 55),
          child: LiquidGlass(
            spec: GlassSpec.frosted,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: _ThemeOption(
                    key: const ValueKey('theme-day-option'),
                    label: '日间',
                    icon: Icons.wb_sunny_rounded,
                    selected: !night,
                    onTap: () {
                      if (night) {
                        HapticFeedback.mediumImpact();
                        controller.setNight(false);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ThemeOption(
                    key: const ValueKey('theme-night-option'),
                    label: '夜间',
                    icon: Icons.nightlight_round,
                    selected: night,
                    onTap: () {
                      if (!night) {
                        HapticFeedback.mediumImpact();
                        controller.setNight(true);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Reveal(
            delay: const Duration(milliseconds: 100),
            child: Text(
              '底图',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontSize: 21),
            ),
          ),
        ),
        const SizedBox(height: 11),
        Reveal(
          delay: const Duration(milliseconds: 140),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = ((constraints.maxWidth - 20) / 3 - 4)
                  .clamp(92.0, 124.0)
                  .toDouble();
              final tileHeight = tileWidth / 0.63;
              return SizedBox(
                height: tileHeight,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(right: 6),
                  itemCount: kBackgroundPresets.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final preset = kBackgroundPresets[index];
                    final selected =
                        !customActive && controller.backgroundId == preset.id;
                    return SizedBox(
                      width: tileWidth,
                      child: _WallpaperTile(
                        key: ValueKey('wallpaper-${preset.id}'),
                        preset: preset,
                        night: night,
                        selected: selected,
                        onTap: () {
                          if (customActive ||
                              controller.backgroundId != preset.id) {
                            HapticFeedback.selectionClick();
                            controller.selectBackground(preset.id);
                          }
                        },
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 15),
        Reveal(
          delay: const Duration(milliseconds: 180),
          child: LiquidGlass(
            spec: GlassSpec.frosted,
            padding: const EdgeInsets.all(14),
            child: customPath == null
                ? PressableScale(
                    onTap: _picking ? null : _pickPhoto,
                    semanticLabel: '自定义底图',
                    haptic: HapticKind.light,
                    scaleDown: 0.98,
                    child: Row(
                      children: [
                        _PhotoIcon(loading: _picking, colors: colors),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _picking ? '正在准备…' : '自定义底图',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 15.3,
                              fontWeight: FontWeight.w800,
                              height: 1.3,
                              color: colors.ink,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 23,
                          color: colors.inkSoft,
                        ),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              File(customPath),
                              width: 48,
                              height: 58,
                              fit: BoxFit.cover,
                              cacheWidth: 200,
                              errorBuilder: (context, error, stack) =>
                                  Container(
                                    width: 48,
                                    height: 58,
                                    color: colors.fieldFill,
                                    child: Icon(
                                      Icons.broken_image_rounded,
                                      color: colors.inkSoft,
                                    ),
                                  ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '我的照片',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontSize: 19),
                            ),
                          ),
                          if (customActive)
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: colors.secondary.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                size: 17,
                                color: colors.success,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 11),
                      Row(
                        children: customActive
                            ? [
                                Expanded(
                                  child: _MiniButton(
                                    label: _picking ? '更换中…' : '更换',
                                    icon: Icons.photo_library_rounded,
                                    primary: true,
                                    onTap: _picking ? null : _pickPhoto,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: _MiniButton(
                                    label: '换回预设',
                                    icon: Icons.auto_awesome_rounded,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      controller.selectBackground(
                                        kDefaultBackgroundId,
                                      );
                                    },
                                  ),
                                ),
                              ]
                            : [
                                Expanded(
                                  child: _MiniButton(
                                    label: '使用',
                                    icon: Icons.check_circle_outline_rounded,
                                    primary: true,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      controller.selectBackground(
                                        kCustomBackgroundId,
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: _MiniButton(
                                    label: '移除',
                                    icon: Icons.delete_outline_rounded,
                                    onTap: _removePhoto,
                                  ),
                                ),
                              ],
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_rounded, size: 12, color: colors.inkFaint),
              const SizedBox(width: 5),
              Text(
                '仅保存在本机',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 11.3,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                  color: colors.inkFaint,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final bool dayTile = icon == Icons.wb_sunny_rounded;
    final start = dayTile ? const Color(0xFFFFF8E8) : const Color(0xFF2E1A2C);
    final end = dayTile ? const Color(0xFFFFD3A0) : const Color(0xFF1C1022);
    final fg = dayTile ? const Color(0xFF3A2118) : const Color(0xFFFFF1E2);
    final iconBg = dayTile ? const Color(0xFFFFB55F) : const Color(0xFF8C426E);
    final iconFg = dayTile ? const Color(0xFF3A2118) : const Color(0xFFFFE0B4);
    return PressableScale(
      onTap: onTap,
      semanticLabel: '$label模式',
      haptic: HapticKind.none,
      scaleDown: 0.965,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        height: 82,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [start, end],
          ),
          border: Border.all(
            color: selected
                ? colors.accent
                : colors.glassSpecular.withValues(alpha: 0.46),
            width: selected ? 2.3 : 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.glassShadow.withValues(
                alpha: dayTile ? 0.12 : 0.24,
              ),
              blurRadius: 12,
              offset: const Offset(0, 6),
              spreadRadius: -3,
            ),
            if (selected)
              BoxShadow(
                color: colors.accent.withValues(alpha: 0.22),
                blurRadius: 16,
                offset: const Offset(0, 5),
                spreadRadius: -3,
              ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 39,
              height: 39,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconBg,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.42),
                  width: 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: iconBg.withValues(alpha: 0.38),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                    spreadRadius: -2,
                  ),
                ],
              ),
              child: Icon(icon, size: 20, color: iconFg),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'NotoSerifSC',
                  fontSize: 18.5,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  color: fg,
                ),
              ),
            ),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: selected ? 1.0 : 0.0,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: colors.accent,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.5),
                    width: 1,
                  ),
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: 15,
                  color: colors.accentOn,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WallpaperTile extends StatelessWidget {
  const _WallpaperTile({
    super.key,
    required this.preset,
    required this.night,
    required this.selected,
    required this.onTap,
  });

  final BackgroundPreset preset;
  final bool night;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    return PressableScale(
      onTap: onTap,
      semanticLabel: '选择底图：${preset.name}',
      haptic: HapticKind.none,
      scaleDown: 0.955,
      child: AspectRatio(
        aspectRatio: 0.63,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            border: Border.all(
              color: selected
                  ? colors.accent
                  : colors.glassSpecular.withValues(alpha: 0.60),
              width: selected ? 2.8 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: colors.glassShadow.withValues(alpha: 0.20),
                blurRadius: selected ? 20 : 12,
                offset: Offset(0, selected ? 9 : 6),
                spreadRadius: -4,
              ),
              if (selected)
                BoxShadow(
                  color: colors.accent.withValues(alpha: 0.24),
                  blurRadius: 18,
                  offset: const Offset(0, 4),
                  spreadRadius: -4,
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 420),
                  child: Image.asset(
                    preset.assetFor(night: night),
                    key: ValueKey('${preset.id}-$night'),
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.58),
                      ],
                      stops: const [0.0, 0.58, 1.0],
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 11,
                  child: Text(
                    preset.name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'NotoSerifSC',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                      color: Color(0xFFFFF8ED),
                      shadows: [
                        Shadow(
                          color: Color(0x88000000),
                          blurRadius: 5,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    scale: selected ? 1.0 : 0.0,
                    child: Container(
                      width: 25,
                      height: 25,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.78),
                          width: 1.3,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x44000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: colors.accentOn,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoIcon extends StatelessWidget {
  const _PhotoIcon({required this.loading, required this.colors});

  final bool loading;
  final DailyColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.accent.withValues(alpha: 0.14),
        border: Border.all(
          color: colors.accent.withValues(alpha: 0.24),
          width: 1,
        ),
      ),
      child: Center(
        child: loading
            ? SizedBox(
                width: 19,
                height: 19,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: colors.accentText,
                ),
              )
            : Icon(
                Icons.add_photo_alternate_rounded,
                size: 22,
                color: colors.accentText,
              ),
      ),
    );
  }
}

class _MiniButton extends StatelessWidget {
  const _MiniButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final fg = primary ? colors.accentText : colors.inkSoft;
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      haptic: HapticKind.light,
      scaleDown: 0.96,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: primary
              ? colors.accent.withValues(alpha: 0.14)
              : colors.ink.withValues(alpha: 0.065),
          borderRadius: BorderRadius.circular(21),
          border: Border.all(
            color: primary
                ? colors.accent.withValues(alpha: 0.27)
                : colors.ink.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: fg),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 12.8,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
