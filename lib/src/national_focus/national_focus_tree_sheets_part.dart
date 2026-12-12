part of 'national_focus_tree_page.dart';

/// 一次渲染用的树快照：卡片流与组流合并后的结果。
class _NationalFocusTreeSnapshot {
  _NationalFocusTreeSnapshot({
    required this.cards,
    required this.groups,
    required this.structure,
  });

  final List<NationalFocusCard> cards;
  final List<NationalFocusGroup> groups;
  final NationalFocusTreeStructure structure;
}

/// 组操作弹层：派生指标摘要 + 编辑 / 管理成员入口 / 解散 / 整支移库。
class _GroupActionsSheet extends StatelessWidget {
  const _GroupActionsSheet({
    required this.group,
    required this.metrics,
    required this.memberCount,
    required this.busy,
    required this.onEdit,
    required this.onManageMembers,
    required this.onDisband,
    required this.onMoveBranchToLibrary,
  });

  final NationalFocusGroup group;
  final NationalFocusGroupDerivedMetrics metrics;
  final int memberCount;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onManageMembers;
  final VoidCallback onDisband;
  final VoidCallback onMoveBranchToLibrary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              NationalFocusGroupHeaderIcon(iconKey: group.iconKey),
              const SizedBox(width: PactaSpacing.sm),
              Expanded(
                child: Text(
                  group.name,
                  style: theme.textTheme.headlineSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: PactaSpacing.md),
          NationalFocusGroupMetricPills(metrics: metrics, showPending: true),
          const SizedBox(height: PactaSpacing.md),
          _GroupSheetAction(
            key: const ValueKey('national-focus-group-edit-action'),
            icon: Icons.edit_outlined,
            title: '编辑国策组',
            enabled: !busy,
            onTap: onEdit,
          ),
          _GroupSheetAction(
            key: const ValueKey('national-focus-group-manage-members-action'),
            icon: Icons.group_outlined,
            title: '管理成员',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PactaStatusBadge(
                  label: '$memberCount 名成员',
                  tone: PactaStatusBadgeTone.neutral,
                ),
                const SizedBox(width: PactaSpacing.xs),
                Icon(
                  Icons.chevron_right,
                  size: PactaIconSizes.compact,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
            enabled: !busy,
            onTap: onManageMembers,
          ),
          _GroupSheetAction(
            key: const ValueKey('national-focus-group-disband-action'),
            icon: Icons.delete_outline,
            title: '解散国策组',
            enabled: !busy,
            destructive: true,
            onTap: onDisband,
          ),
          _GroupSheetAction(
            key: const ValueKey('national-focus-group-move-branch-action'),
            icon: LucideIcons.archive,
            title: '整支移入卡片库',
            enabled: !busy,
            onTap: onMoveBranchToLibrary,
          ),
        ],
      ),
    );
  }
}

class _GroupSheetAction extends StatelessWidget {
  const _GroupSheetAction({
    super.key,
    required this.icon,
    required this.title,
    required this.enabled,
    required this.onTap,
    this.trailing,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;
  final bool enabled;
  final VoidCallback onTap;

  /// 破坏性操作：图标与标题同时取 [ColorScheme.error]。
  ///
  /// 非破坏性项显式给 [ColorScheme.onSurfaceVariant]，避免深色模式下依赖
  /// 隐式主题回退或外包字形导致对比度异常。
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final iconColor = destructive && enabled
        ? colors.error
        : (enabled ? colors.onSurfaceVariant : null);
    final titleColor = destructive && enabled ? colors.error : null;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: PactaIconSizes.md, color: iconColor),
      title: Text(
        title,
        style: titleColor == null ? null : TextStyle(color: titleColor),
      ),
      trailing: trailing,
      enabled: enabled,
      onTap: enabled ? onTap : null,
    );
  }
}

enum _NodeAction {
  light,
  details,
  addChild,
  relocate,
  extinguish,
  library,
  upgradeToGroup,
  leaveGroup,
  openGroup,
}
