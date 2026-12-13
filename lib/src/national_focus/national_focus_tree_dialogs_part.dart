part of 'national_focus_tree_page.dart';

enum _ExceptionConfirmationAction { confirm, extinguish, close }

class _ExceptionConfirmationDialog extends StatelessWidget {
  const _ExceptionConfirmationDialog({
    required this.card,
    required this.remaining,
  });

  final NationalFocusCard card;
  final int remaining;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(card.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('确认今日继续有效？', style: theme.textTheme.bodyLarge),
          const SizedBox(height: 4),
          Text(
            remaining > 1 ? '还有 $remaining 个例外节点待逐项确认' : '这是最后一个例外节点',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Text('国策规则', style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          Text(card.effectiveAction),
          if (card.exceptionNotes != null) ...[
            const SizedBox(height: 12),
            Text('例外与判例', style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(card.exceptionNotes!),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.of(context)
                  .pop(_ExceptionConfirmationAction.extinguish),
          child: const Text('熄灭'),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(_ExceptionConfirmationAction.close),
          child: const Text('关闭'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context).pop(_ExceptionConfirmationAction.confirm),
          child: const Text('确认'),
        ),
      ],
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
