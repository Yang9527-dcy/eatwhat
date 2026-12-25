import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/date_helpers.dart';
import '../logic/daily_controller.dart';
import '../models/daily_models.dart';
import '../theme/daily_theme.dart';
import '../widgets/daily_common.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/live_backdrop.dart';

class JournalEditorPage extends StatefulWidget {
  const JournalEditorPage({super.key, required this.controller, this.entry});

  final DailyController controller;
  final DiaryEntry? entry;

  @override
  State<JournalEditorPage> createState() => _JournalEditorPageState();
}

class _JournalEditorPageState extends State<JournalEditorPage> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  final FocusNode _bodyFocus = FocusNode();
  late String _mood;
  late final String _initialTitle;
  late final String _initialBody;
  late final String _initialMood;
  String? _error;
  bool _allowPop = false;

  bool get _isEditing => widget.entry != null;

  bool get _dirty =>
      _title.text != _initialTitle ||
      _body.text != _initialBody ||
      _mood != _initialMood;

  @override
  void initState() {
    super.initState();
    _initialTitle = widget.entry?.title ?? '';
    _initialBody = widget.entry?.content ?? '';
    _initialMood = widget.entry?.mood ?? 'calm';
    _title = TextEditingController(text: _initialTitle);
    _body = TextEditingController(text: _initialBody);
    _mood = _initialMood;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  void _finish([String? result]) {
    _allowPop = true;
    Navigator.of(context).pop(result);
  }

  void _save() {
    if (_title.text.trim().isEmpty && _body.text.trim().isEmpty) {
      setState(() => _error = '写一句再保存吧。');
      DailySnack.show(
        context,
        '这一页还是空白的',
        icon: Icons.info_outline_rounded,
        bottom: 24,
      );
      return;
    }
    try {
      if (_isEditing) {
        widget.controller.updateEntry(
          widget.entry!.id,
          title: _title.text,
          content: _body.text,
          mood: _mood,
        );
      } else {
        widget.controller.addEntry(
          title: _title.text,
          content: _body.text,
          mood: _mood,
        );
      }
      _finish('saved');
    } on DailyException catch (error) {
      setState(() => _error = error.message);
      DailySnack.show(
        context,
        error.message,
        icon: Icons.info_outline_rounded,
        bottom: 24,
      );
    }
  }

  Future<bool> _confirm({
    required String title,
    required String action,
    required bool destructive,
  }) async {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.sheetBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: colors.sheetBorder, width: 1),
        ),
        title: Text(
          title,
          style: Theme.of(dialogContext).textTheme.titleLarge
              ?.copyWith(fontSize: 21),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              '取消',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w700,
                color: colors.inkSoft,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              action,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w800,
                color: destructive ? colors.danger : colors.accentText,
              ),
            ),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _requestClose() async {
    FocusScope.of(context).unfocus();
    if (!_dirty) {
      _finish();
      return;
    }
    final discard = await _confirm(
      title: '放下这一页？',
      action: '放下',
      destructive: true,
    );
    if (discard && mounted) _finish();
  }

  Future<void> _requestDelete() async {
    final confirmed = await _confirm(
      title: '删除这篇手记？',
      action: '删除',
      destructive: true,
    );
    if (confirmed && mounted) {
      widget.controller.deleteEntry(widget.entry!.id);
      _finish('deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final night = Theme.of(context).brightness == Brightness.dark;
    final stamp = widget.entry?.createdAt ?? widget.controller.now;
    final contentLength = _body.text.runes.length;
    return PopScope(
      canPop: _allowPop || !_dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _requestClose();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          LiveBackdrop(controller: widget.controller),
          Scaffold(
            backgroundColor: Colors.transparent,
            resizeToAvoidBottomInset: true,
            body: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                    child: Row(
                      children: [
                        GlassIconButton(
                          icon: Icons.close_rounded,
                          semanticLabel: '关闭编辑',
                          size: 46,
                          iconSize: 21,
                          onTap: _requestClose,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _isEditing ? '编辑手记' : '新的一篇',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'NotoSerifSC',
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                  color: colors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${monthDay(stamp)} · ${weekdayCN(stamp)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1.2,
                                  color: colors.inkSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        PrimaryButton(
                          label: '保存',
                          icon: Icons.check_rounded,
                          height: 48,
                          onTap: _save,
                          semanticLabel: '保存手记',
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Reveal(
                            offsetY: 12,
                            child: LiquidGlass(
                              spec: GlassSpec.frosted,
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                14,
                                12,
                              ),
                              child: Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: [
                                  for (final mood in kMoodStyles)
                                    _MoodPick(
                                      mood: mood,
                                      night: night,
                                      selected: _mood == mood.id,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _mood = mood.id);
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 13),
                          Reveal(
                            delay: const Duration(milliseconds: 60),
                            offsetY: 14,
                            child: LiquidGlass(
                              spec: GlassSpec.frosted,
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                17,
                                20,
                                14,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  TextField(
                                    controller: _title,
                                    maxLength: 36,
                                    buildCounter: (
                                      context, {
                                      required currentLength,
                                      required isFocused,
                                      required maxLength,
                                    }) => null,
                                    textInputAction: TextInputAction.next,
                                    onSubmitted: (_) =>
                                        _bodyFocus.requestFocus(),
                                    onChanged: (_) =>
                                        setState(() => _error = null),
                                    style: TextStyle(
                                      fontFamily: 'NotoSerifSC',
                                      fontSize: 27,
                                      fontWeight: FontWeight.w700,
                                      height: 1.35,
                                      color: colors.ink,
                                    ),
                                    cursorColor: colors.accent,
                                    decoration: InputDecoration.collapsed(
                                      hintText: '给今天起个名字',
                                      hintStyle: TextStyle(
                                        fontFamily: 'NotoSerifSC',
                                        fontSize: 27,
                                        fontWeight: FontWeight.w600,
                                        height: 1.35,
                                        color: colors.inkFaint.withValues(
                                          alpha: 0.78,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 26,
                                          height: 2.5,
                                          decoration: BoxDecoration(
                                            color: colors.accent,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Container(
                                            height: 1,
                                            color: colors.divider,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextField(
                                    controller: _body,
                                    focusNode: _bodyFocus,
                                    maxLength: 6000,
                                    buildCounter: (
                                      context, {
                                      required currentLength,
                                      required isFocused,
                                      required maxLength,
                                    }) => null,
                                    minLines: 10,
                                    maxLines: null,
                                    keyboardType: TextInputType.multiline,
                                    textInputAction: TextInputAction.newline,
                                    onChanged: (_) =>
                                        setState(() => _error = null),
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w400,
                                      height: 1.86,
                                      letterSpacing: 0.1,
                                      color: colors.ink,
                                    ),
                                    cursorColor: colors.accent,
                                    decoration: InputDecoration.collapsed(
                                      hintText: '写下此刻…',
                                      hintStyle: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w400,
                                        height: 1.86,
                                        letterSpacing: 0.1,
                                        color: colors.inkFaint.withValues(
                                          alpha: 0.78,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Text(
                                        '$contentLength 字',
                                        style: TextStyle(
                                          fontFamily: 'Manrope',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: colors.inkFaint,
                                        ),
                                      ),
                                      const Spacer(),
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: colors.accent.withValues(
                                            alpha: 0.72,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_error != null) ...[
                                    const SizedBox(height: 10),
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
                                ],
                              ),
                            ),
                          ),
                          if (_isEditing) ...[
                            const SizedBox(height: 12),
                            Center(
                              child: PressableScale(
                                onTap: _requestDelete,
                                semanticLabel: '删除这篇手记',
                                haptic: HapticKind.light,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: colors.danger,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '删除这篇手记',
                                        style: TextStyle(
                                          fontFamily: 'Manrope',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: colors.danger,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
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

class _MoodPick extends StatelessWidget {
  const _MoodPick({
    required this.mood,
    required this.night,
    required this.selected,
    required this.onTap,
  });

  final MoodStyle mood;
  final bool night;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<DailyColors>()!;
    final fg = mood.foreground(night: night);
    return PressableScale(
      onTap: onTap,
      semanticLabel: '心情：${mood.label}',
      haptic: HapticKind.none,
      scaleDown: 0.94,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? mood.fill.withValues(alpha: night ? 0.26 : 0.56)
              : colors.fieldFill,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? mood.fill.withValues(alpha: 0.86)
                : colors.ink.withValues(alpha: 0.08),
            width: selected ? 1.4 : 1.0,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: mood.fill.withValues(alpha: night ? 0.14 : 0.24),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                    spreadRadius: -4,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(mood.icon, size: 15, color: selected ? fg : colors.inkSoft),
            const SizedBox(width: 5),
            Text(
              mood.label,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                height: 1.15,
                color: selected ? fg : colors.inkSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
