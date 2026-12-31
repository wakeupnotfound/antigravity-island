import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/appearance_settings.dart';
import '../models/island_event.dart';
import '../theme/island_theme.dart';
import 'amber_diamond_badge.dart';

/// Frosted detail sheet matching the Vitra silver-glass dark/light palette.
class QuestionReplySheet extends StatefulWidget {
  const QuestionReplySheet({
    super.key,
    required this.event,
    required this.onDismiss,
    this.tokens = IslandTokens.dark,
    this.logoStyle = AntigravityLogoStyle.fullColor,
  });

  final IslandEvent event;
  final VoidCallback onDismiss;
  final IslandTokens tokens;
  final AntigravityLogoStyle logoStyle;

  @override
  State<QuestionReplySheet> createState() => _QuestionReplySheetState();
}

class _QuestionReplySheetState extends State<QuestionReplySheet> {
  final Map<int, Set<int>> _selected = {};
  bool _copied = false;

  void _toggleOption(int qIndex, int oIndex, bool isMulti) {
    setState(() {
      final current = _selected.putIfAbsent(qIndex, () => <int>{});
      if (isMulti) {
        if (!current.remove(oIndex)) current.add(oIndex);
      } else {
        current
          ..clear()
          ..add(oIndex);
      }
      _copied = false;
    });
  }

  String _composeDraftReply() {
    final buffer = StringBuffer();
    for (var i = 0; i < widget.event.questions.length; i++) {
      final q = widget.event.questions[i];
      final chosen = _selected[i];
      if (chosen == null || chosen.isEmpty) continue;
      final answers = chosen.map((idx) => q.options[idx]).join('、');
      buffer.writeln('Q${i + 1}: ${q.question}\nA: $answers');
    }
    return buffer.toString().trim();
  }

  Future<void> _copyReply() async {
    final draft = _composeDraftReply();
    final text = draft.isNotEmpty ? draft : widget.event.headline;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(draft.isNotEmpty ? '已复制答复草稿，切回 Antigravity 粘贴即可' : '已复制问题标题'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    final event = widget.event;
    final hasQuestions = event.questions.isNotEmpty;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.82,
          ),
          decoration: BoxDecoration(
            color: t.sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(
              top: BorderSide(color: t.rimOuter, width: 1),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: t.inkMuted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 14, 14),
                  child: Row(
                    children: [
                      AntigravityIconTile(
                        kind: event.kind,
                        tokens: t,
                        logoStyle: widget.logoStyle,
                        size: 38,
                        radius: 10,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: t.inkMuted),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              event.project,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                color: t.inkPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.close, color: t.inkMuted, size: 20),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [t.dividerStart, t.dividerEnd],
                    ),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (hasQuestions)
                          ...List.generate(event.questions.length, (qIndex) {
                            final q = event.questions[qIndex];
                            final selectedSet = _selected[qIndex] ?? const <int>{};
                            return Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: t.optionBg,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: t.panelBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        '第 ${qIndex + 1} / ${event.questions.length} 题',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: t.inkMuted,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                      if (q.isMultiSelect) ...[
                                        const SizedBox(width: 8),
                                        StatusPillBadge(
                                          kind: IslandEventKind.canceled,
                                          label: '多选',
                                          tokens: t,
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    q.question,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: t.inkPrimary,
                                      height: 1.38,
                                    ),
                                  ),
                                  if (q.options.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    ...List.generate(q.options.length, (oIndex) {
                                      final option = q.options[oIndex];
                                      final active = selectedSet.contains(oIndex);
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(12),
                                          onTap: () => _toggleOption(
                                            qIndex,
                                            oIndex,
                                            q.isMultiSelect,
                                          ),
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 160),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 11,
                                            ),
                                            decoration: BoxDecoration(
                                              color: active
                                                  ? t.optionSelectedBg
                                                  : Colors.transparent,
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: active
                                                    ? t.inkPrimary.withValues(alpha: 0.65)
                                                    : t.panelBorder,
                                                width: active ? 1.1 : 1.0,
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  q.isMultiSelect
                                                      ? (active
                                                          ? Icons.check_box
                                                          : Icons.check_box_outline_blank)
                                                      : (active
                                                          ? Icons.radio_button_checked
                                                          : Icons.radio_button_off),
                                                  size: 17,
                                                  color: active ? t.inkPrimary : t.inkMuted,
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Text(
                                                    option,
                                                    style: TextStyle(
                                                      fontSize: 13.5,
                                                      color: active
                                                          ? t.inkPrimary
                                                          : t.inkSecondary,
                                                      height: 1.35,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                ],
                              ),
                            );
                          })
                        else
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: t.optionBg,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: t.panelBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  event.headline,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    color: t.inkPrimary,
                                    height: 1.4,
                                  ),
                                ),
                                if (event.error.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  Text(
                                    event.error,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: t.dotError,
                                      fontFamilyFallback: IslandTheme.monoFontFallback,
                                    ),
                                  ),
                                ],
                                if (event.terminationReason.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    '终止原因：${event.terminationReason}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: t.inkMuted,
                                      fontFamilyFallback: IslandTheme.monoFontFallback,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        if (event.replyHint.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: t.statusPillBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: t.panelBorder),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.info_outline, size: 15, color: t.inkMuted),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    event.replyHint,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: t.inkMuted,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Row(
                    children: [
                      OutlinedButton(
                        onPressed: () {
                          widget.onDismiss();
                          Navigator.of(context).pop();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: t.inkSecondary,
                          side: BorderSide(color: t.secondaryCtaBorder),
                          padding: const EdgeInsets.symmetric(
                            vertical: 13,
                            horizontal: 18,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: const Text('标为已处理'),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _copyReply,
                          icon: Icon(
                            _copied ? Icons.check : Icons.arrow_forward_rounded,
                            size: 16,
                          ),
                          iconAlignment: IconAlignment.end,
                          label: Text(
                            _copied
                                ? '已复制草稿'
                                : (hasQuestions ? '复制答复草稿' : '复制详情'),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: t.primaryCtaBg,
                            foregroundColor: t.primaryCtaInk,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ],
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
