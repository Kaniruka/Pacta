part of 'pacta_hold_action_reorder.dart';

/// 操作面板内容：先卡住内容高度上限，再让超出的操作项在弹层内滚动。
///
/// 内容较短时按实际高度收缩，布局与未设上限时一致。
class _PactaActionSheetContent extends StatelessWidget {
  const _PactaActionSheetContent({
    required this.title,
    required this.subtitle,
    required this.actions,
  });

  final String title;
  final String? subtitle;
  final List<PactaActionItem> actions;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PactaModalSheet(
      title: title,
      subtitle: subtitle,
      maxHeightFactor: pactaActionSheetMaxHeightFactor,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final action in actions)
            PactaSheetOptionTile(
              tileKey: ValueKey('pacta-action-${action.id}'),
              leading: action.icon == null
                  ? null
                  : Icon(
                      action.icon,
                      size: PactaIconSizes.md,
                      color: action.destructive ? colors.error : null,
                    ),
              title: action.label,
              destructive: action.destructive,
              onTap: () {
                Navigator.of(context).pop();
                action.onTap();
              },
            ),
        ],
      ),
    );
  }
}
