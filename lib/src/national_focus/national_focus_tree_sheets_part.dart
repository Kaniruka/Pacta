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

class _TreePageHeader extends StatelessWidget {
  const _TreePageHeader({
    required this.detailed,
    required this.onViewSelected,
    required this.pendingCount,
    required this.confirming,
    required this.onConfirm,
    required this.onLibrary,
    required this.onOpenFailureRecords,
    required this.onOpenAiAnalysis,
    required this.checkpointSummary,
    this.onCreateCard,
    this.onCreateGroup,
  });
  final bool detailed;
  final ValueChanged<bool>? onViewSelected;
  final int pendingCount;
  final bool confirming;
  final VoidCallback? onConfirm;
  final VoidCallback? onLibrary;
  final VoidCallback onOpenFailureRecords;
  final VoidCallback? onOpenAiAnalysis;

  /// 新建卡片：卡片库编辑器是唯一真源，工具栏只做导航入口。
  final VoidCallback? onCreateCard;

  /// 新建国策组；放置模式下关闭（此时不接受结构改动）。
  final VoidCallback? onCreateGroup;

  /// 每日结算摘要：与工具栏同排，超长时整段折到工具栏下方并齐左。
  final String checkpointSummary;

  @override
  Widget build(BuildContext context) {
    final gutter = PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        gutter,
        PactaSpacing.lg,
        gutter,
        PactaSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PactaPageHeader(
            title: '国策树',
            trailing: TextButton.icon(
              onPressed: pendingCount == 0 || confirming ? null : onConfirm,
              icon: const Icon(Icons.done_all, size: PactaIconSizes.sm),
              label: Text('全部确认（$pendingCount）'),
            ),
          ),
          // 工具栏与「每日结算」同排：收紧动作按钮间距让常规手机宽度下
          // 全组入口和结算时间落在同一行，超长跨时区说明或大字号才齐左折行。
          LayoutBuilder(
            builder: (context, constraints) {
              final compactSummary =
                  constraints.maxWidth < 344 &&
                      checkpointSummary.startsWith('每日结算：') &&
                      !checkpointSummary.contains('（')
                  ? '结算 ${checkpointSummary.substring('每日结算：'.length)}'
                  : checkpointSummary;
              return Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: PactaSpacing.xs,
                runSpacing: PactaSpacing.xs,
                children: [
                  Wrap(
                    spacing: 0,
                    runSpacing: PactaSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PactaPopupMenuButton<bool>(
                        enabled: onViewSelected != null,
                        onSelected: onViewSelected,
                        label: detailed ? '详细视图' : '简洁视图',
                        // 轻 tonal 胶囊 + 尾部下拉箭头：视图切换器与同排
                        // 「卡片库」等带图标入口视觉权重对齐，窄屏下仍由
                        // Wrap 把「每日结算」摘要自然齐左折行。
                        showDropdownIcon: true,
                        items: const [
                          PactaMenuItem(value: false, label: '简洁视图'),
                          PactaMenuItem(value: true, label: '详细视图'),
                        ],
                      ),
                      // 4dp 只保最小可辨间距：工具栏与「每日结算」摘要由
                      // Wrap 共享一行，空间不足时摘要整段折到下一行并齐左。
                      const SizedBox(width: PactaSpacing.xs),
                      // 文字已由按钮自己展示，不再另挂同文 Tooltip。
                      TextButton(
                        key: const ValueKey('national-focus-library-entry'),
                        style: TextButton.styleFrom(
                          foregroundColor: colors.onSurface,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(48, 48),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: onLibrary,
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.library_books_outlined,
                              size: PactaIconSizes.sm,
                            ),
                            SizedBox(width: PactaSpacing.xs),
                            Text('卡片库'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 2),
                      // 新建入口收成一个「+」：工具栏四个动作统一用 onSurface，
                      // 把主色视觉重心留给第一行「全部确认」。
                      PactaPopupMenuButton<String>(
                        key: const ValueKey('national-focus-create-menu'),
                        enabled: onCreateCard != null || onCreateGroup != null,
                        tooltip: '新建',
                        dense: true,
                        icon: Icon(
                          Icons.add,
                          size: PactaIconSizes.md,
                          color: colors.onSurface,
                        ),
                        onSelected: (value) {
                          if (value == 'card') {
                            onCreateCard?.call();
                          } else if (value == 'group') {
                            onCreateGroup?.call();
                          }
                        },
                        items: [
                          PactaMenuItem(
                            key: const ValueKey(
                              'national-focus-create-card-option',
                            ),
                            value: 'card',
                            label: '新建卡片',
                            enabled: onCreateCard != null,
                          ),
                          PactaMenuItem(
                            key: const ValueKey(
                              'national-focus-create-group-option',
                            ),
                            value: 'group',
                            label: '新建国策组',
                            enabled: onCreateGroup != null,
                          ),
                        ],
                      ),
                      PactaPopupMenuButton<String>(
                        key: const ValueKey('national-focus-more-menu'),
                        tooltip: '更多',
                        dense: true,
                        icon: Icon(
                          Icons.more_vert,
                          size: PactaIconSizes.md,
                          color: colors.onSurface,
                        ),
                        onSelected: (value) {
                          if (value == 'ai') {
                            onOpenAiAnalysis?.call();
                          } else if (value == 'records') {
                            onOpenFailureRecords();
                          }
                        },
                        items: [
                          const PactaMenuItem(value: 'records', label: '失败记录'),
                          if (onOpenAiAnalysis != null)
                            const PactaMenuItem(value: 'ai', label: '开放能力'),
                        ],
                      ),
                    ],
                  ),
                  // 窄屏摘要被压缩成「结算 04:00」时才需要 tooltip 补全；
                  // 完整文案已可见，不再重复同文气泡。
                  if (compactSummary == checkpointSummary)
                    Text(
                      compactSummary,
                      key: const ValueKey('national-focus-checkpoint-summary'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  else
                    Tooltip(
                      message: checkpointSummary,
                      child: Text(
                        compactSummary,
                        key: const ValueKey(
                          'national-focus-checkpoint-summary',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
