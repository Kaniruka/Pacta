part of 'national_focus_tree_page.dart';

enum _ExceptionConfirmationAction { confirm, extinguish, close }

/// 逐项确认里的「国策规则 / 例外与判例」分区卡片：标题与正文用独立层级，
/// 让长判例在滚动前就能一眼分清规则和例外。
class _ExceptionRuleCard extends StatelessWidget {
  const _ExceptionRuleCard({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(PactaSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 14,
                height: 2,
                decoration: BoxDecoration(
                  color: colors.secondary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: PactaSpacing.xs + 2),
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.secondary,
                  fontWeight: PactaFonts.semibold,
                ),
              ),
            ],
          ),
          const SizedBox(height: PactaSpacing.sm),
          child,
        ],
      ),
    );
  }
}

/// 例外与判例正文：按行拆出编号条款，使用悬挂缩进与条款间距，避免整段
/// 文字黏成一面墙；非编号行按普通段落保留。
class _ExceptionNotesList extends StatelessWidget {
  const _ExceptionNotesList(this.notes);

  final String notes;

  static final RegExp _numbered = RegExp(r'^\s*(\d+)[.、)]\s*(.*)$');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bodyStyle =
        theme.textTheme.bodyMedium?.copyWith(height: 1.65) ??
        const TextStyle(height: 1.65);
    final numberStyle = bodyStyle.copyWith(
      color: theme.colorScheme.secondary,
      fontWeight: PactaFonts.semibold,
      fontFeatures: const [ui.FontFeature.tabularFigures()],
    );
    final blocks = <Widget>[];
    for (final rawLine in notes.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final match = _numbered.firstMatch(rawLine);
      if (match != null) {
        final content = match.group(2)!.trim();
        blocks.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 22,
                child: Text('${match.group(1)}.', style: numberStyle),
              ),
              Expanded(
                child: Text(content.isEmpty ? line : content, style: bodyStyle),
              ),
            ],
          ),
        );
      } else {
        blocks.add(Text(line, style: bodyStyle));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < blocks.length; index++) ...[
          if (index > 0) const SizedBox(height: PactaSpacing.sm),
          blocks[index],
        ],
      ],
    );
  }
}

/// 例外节点「今日确认」面板：底部抽屉固定标题与操作栏，正文按规则/判例
/// 分区并在可滚动时显示渐隐、滚动条与下滑提示；「熄灭」退到错误色描边按钮，
/// 与中性「关闭」及主操作「确认」分层。
class _ExceptionConfirmationDialog extends StatefulWidget {
  const _ExceptionConfirmationDialog({
    required this.card,
    required this.remaining,
  });

  final NationalFocusCard card;
  final int remaining;

  @override
  State<_ExceptionConfirmationDialog> createState() =>
      _ExceptionConfirmationDialogState();
}

class _ExceptionConfirmationDialogState
    extends State<_ExceptionConfirmationDialog> {
  final ScrollController _scrollController = ScrollController();
  bool _hasOverflow = false;
  bool _atEnd = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrollState);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollState());
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateScrollState);
    _scrollController.dispose();
    super.dispose();
  }

  void _updateScrollState() {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    final hasOverflow = position.maxScrollExtent > 0.5;
    final atEnd = position.pixels >= position.maxScrollExtent - 4;
    if (hasOverflow == _hasOverflow && atEnd == _atEnd) return;
    setState(() {
      _hasOverflow = hasOverflow;
      _atEnd = atEnd;
    });
  }

  void _close() =>
      Navigator.of(context).pop(_ExceptionConfirmationAction.close);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final card = widget.card;
    final remaining = widget.remaining;
    final sheetColor = PactaSurfaces.cardFor(theme.brightness);
    final bodyStyle =
        theme.textTheme.bodyMedium?.copyWith(height: 1.65) ??
        const TextStyle(height: 1.65);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '确认今日继续有效？',
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: PactaFonts.semibold,
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        _ExceptionRuleCard(
          label: '国策规则',
          child: Text(card.effectiveAction, style: bodyStyle),
        ),
        if (card.exceptionNotes != null) ...[
          const SizedBox(height: PactaSpacing.sm),
          _ExceptionRuleCard(
            label: '例外与判例',
            child: _ExceptionNotesList(card.exceptionNotes!),
          ),
        ],
      ],
    );
    return PactaModalSheet(
      sheetKey: const ValueKey('national-focus-exception-sheet'),
      title: card.name,
      subtitle: remaining > 1 ? '还有 $remaining 个例外节点待逐项确认' : '这是最后一个例外节点',
      onClose: _close,
      scrollable: false,
      contentPadding: EdgeInsets.zero,
      footerPadding: EdgeInsets.zero,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Divider(height: 1, thickness: 1, color: colors.outlineVariant),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PactaSpacing.modalSheetHorizontalPadding,
              PactaSpacing.sm,
              PactaSpacing.modalSheetHorizontalPadding,
              PactaSpacing.lg,
            ),
            child: Row(
              children: [
                OutlinedButton(
                  key: const ValueKey('national-focus-exception-extinguish'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.error,
                    side: BorderSide(
                      color: colors.error.withValues(alpha: 0.45),
                    ),
                  ),
                  onPressed: () =>
                      Navigator.of(context)
                          .pop(_ExceptionConfirmationAction.extinguish),
                  child: const Text('熄灭'),
                ),
                const Spacer(),
                TextButton(
                  key: const ValueKey('national-focus-exception-close'),
                  style: TextButton.styleFrom(
                    foregroundColor: colors.onSurfaceVariant,
                  ),
                  onPressed: _close,
                  child: const Text('关闭'),
                ),
                const SizedBox(width: PactaSpacing.xs),
                FilledButton(
                  key: const ValueKey('national-focus-exception-confirm'),
                  onPressed: () =>
                      Navigator.of(context)
                          .pop(_ExceptionConfirmationAction.confirm),
                  child: const Text('确认'),
                ),
              ],
            ),
          ),
        ],
      ),
      child: Stack(
        children: [
          Scrollbar(
            controller: _scrollController,
            thumbVisibility: _hasOverflow,
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(
                PactaSpacing.modalSheetHorizontalPadding,
                0,
                PactaSpacing.modalSheetHorizontalPadding,
                28,
              ),
              child: content,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _hasOverflow && !_atEnd ? 1 : 0,
                duration: const Duration(milliseconds: 120),
                child: Container(
                  height: 56,
                  alignment: Alignment.bottomCenter,
                  padding: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        sheetColor.withValues(alpha: 0),
                        sheetColor.withValues(alpha: 0.92),
                        sheetColor,
                      ],
                      stops: const [0, 0.52, 0.86],
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: sheetColor,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: colors.outlineVariant),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      '下滑查看完整判例',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExtinguishReasonDialog extends StatefulWidget {
  const _ExtinguishReasonDialog({
    required this.card,
    required this.descendantCount,
  });

  final NationalFocusCard card;
  final int descendantCount;

  @override
  State<_ExtinguishReasonDialog> createState() =>
      _ExtinguishReasonDialogState();
}

class _ExtinguishReasonDialogState extends State<_ExtinguishReasonDialog> {
  String _reason = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('熄灭这个节点？'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('「${widget.card.name}」会在下一检查点结算；此前重新点亮可保留当前连续记录。'),
        if (widget.card.exceptionNotes != null) ...[
          const SizedBox(height: 12),
          Text('例外与判例', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          Text(widget.card.exceptionNotes!),
        ],
        if (widget.descendantCount > 0) ...[
          const SizedBox(height: PactaSpacing.sm),
          Text(
            '此操作也会熄灭 ${widget.descendantCount} 个后代。父节点恢复后，后代仍需逐个点亮。',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 16),
        TextField(
          scrollPadding: PactaSpacing.inputScrollPadding,
          autofocus: true,
          maxLength: 300,
          minLines: 1,
          maxLines: 3,
          onChanged: (value) => _reason = value,
          decoration: pactaCardInputDecoration(
            context,
            labelText: '失败原因（可选）',
            hintText: '可以留空，之后再补充说明',
            alignLabelWithHint: true,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(''),
        child: const Text('暂不填写'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(_reason),
        child: const Text('保存原因并熄灭'),
      ),
    ],
  );
}

Set<String> _descendantsOf(
  String? cardId,
  Map<String, List<NationalFocusCard>> childrenByParent,
) {
  if (cardId == null) return {};
  final result = <String>{};
  final pending = [...?childrenByParent[cardId]?.map((card) => card.id)];
  while (pending.isNotEmpty) {
    final next = pending.removeLast();
    if (!result.add(next)) continue;
    pending.addAll(childrenByParent[next]?.map((card) => card.id) ?? const []);
  }
  return result;
}
