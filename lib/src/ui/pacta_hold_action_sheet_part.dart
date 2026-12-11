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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final media = MediaQuery.of(context);
    final safeHeight =
        media.size.height - media.padding.top - media.padding.bottom;
    // 拖拽把手叠放在内容上方且恒占 kMinInteractiveDimension，预留后
    // 「把手 + 内容」的总高不超过 [pactaActionSheetMaxHeightFactor]。
    final maxContentHeight = math.max(
      0.0,
      safeHeight * pactaActionSheetMaxHeightFactor - kMinInteractiveDimension,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxContentHeight),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: theme.textTheme.titleLarge),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              for (final action in actions)
                ListTile(
                  key: ValueKey('pacta-action-${action.id}'),
                  leading: action.icon == null
                      ? null
                      : Icon(
                          action.icon,
                          color: action.destructive ? colors.error : null,
                        ),
                  title: Text(
                    action.label,
                    style: action.destructive
                        ? TextStyle(color: colors.error)
                        : null,
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    action.onTap();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
