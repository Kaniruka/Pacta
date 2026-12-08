part of 'national_focus_tree_page.dart';

class _NodeActionsSheet extends StatelessWidget {
  const _NodeActionsSheet({
    required this.card,
    required this.ancestorBlockReason,
    required this.onAction,
    this.group,
  });
  final NationalFocusCard card;
  final NationalFocusAncestorBlockReason? ancestorBlockReason;
  final ValueChanged<_NodeAction> onAction;

  /// 卡片所属的国策组；非空时这张卡是单层原子成员。
  final NationalFocusGroup? group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final memberGroup = group;
    final isMember = memberGroup != null;
    final blockReason = card.state == NationalFocusCardState.lit
        ? null
        : ancestorBlockReason;
    Widget action(_NodeAction kind, IconData icon, String title) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        icon,
        size: PactaIconSizes.md,
        color: colors.onSurfaceVariant,
      ),
      title: Text(title),
      onTap: () => onAction(kind),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 名称与连续点亮胶囊同排：短名称时胶囊紧跟右侧，长名称自动换行。
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(card.name, style: theme.textTheme.headlineSmall),
              NationalFocusStreakTags(
                currentConsecutiveDays: card.currentConsecutiveDays,
                bestConsecutiveDays: card.bestConsecutiveDays,
              ),
            ],
          ),
          if (isMember) ...[
            const SizedBox(height: PactaSpacing.sm),
            Wrap(
              spacing: PactaSpacing.xs,
              runSpacing: PactaSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PactaStatusBadge(
                  key: const ValueKey('national-focus-member-group-chip'),
                  label: '国策组成员',
                  icon: Icons.workspaces_outline,
                  tone: PactaStatusBadgeTone.primary,
                ),
                Text(
                  '属于「${memberGroup.name}」',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Text(card.effectiveAction, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('national-focus-primary-state-action'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: blockReason == null
                      ? () => onAction(
                          card.state == NationalFocusCardState.lit
                              ? _NodeAction.extinguish
                              : _NodeAction.light,
                        )
                      : null,
                  icon: Icon(
                    card.state == NationalFocusCardState.lit
                        ? Icons.lightbulb_outline
                        : Icons.lightbulb,
                    size: PactaIconSizes.sm,
                  ),
                  label: Text(switch (blockReason) {
                    NationalFocusAncestorBlockReason.extinguished => '请先点亮父节点',
                    NationalFocusAncestorBlockReason.pendingTodayConfirmation =>
                      '请先确认父节点今日有效',
                    null => switch (card.state) {
                      NationalFocusCardState.lit => '熄灭',
                      NationalFocusCardState.pendingTodayConfirmation => '确认',
                      NationalFocusCardState.extinguished => '点亮',
                    },
                  }),
                ),
              ),
              if (card.state ==
                  NationalFocusCardState.pendingTodayConfirmation) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey(
                      'national-focus-secondary-state-action',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => onAction(_NodeAction.extinguish),
                    icon: const Icon(
                      Icons.lightbulb_outline,
                      size: PactaIconSizes.sm,
                    ),
                    label: const Text('熄灭'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          action(_NodeAction.details, Icons.article_outlined, '查看详情'),
          if (isMember) ...[
            action(_NodeAction.openGroup, Icons.workspaces_outline, '查看所属国策组'),
            action(_NodeAction.leaveGroup, Icons.logout_outlined, '移出当前国策组'),
          ] else ...[
            action(_NodeAction.addChild, Icons.add_circle_outline, '添加子节点'),
            action(
              _NodeAction.relocate,
              Icons.drive_file_move_outline,
              '调整树中位置',
            ),
            action(
              _NodeAction.upgradeToGroup,
              Icons.workspaces_outline,
              '升级为国策组',
            ),
          ],
          action(_NodeAction.library, LucideIcons.archive, '移入卡片库'),
        ],
      ),
    );
  }
}

class _NationalFocusTreeNode extends StatelessWidget {
  const _NationalFocusTreeNode({
    required this.card,
    required this.path,
    required this.detailed,
    this.compactInGroup = false,
    required this.selecting,
    required this.blocked,
    required this.onSelect,
    required this.onOpen,
  });
  final NationalFocusCard card;
  final String path;
  final bool detailed;
  final bool compactInGroup;
  final bool selecting;
  final bool blocked;
  final VoidCallback? onSelect;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final status = card.state.label;
    final onTap = selecting ? onSelect : onOpen;
    return Semantics(
      button: true,
      enabled: selecting ? !blocked : true,
      label:
          '节点 $path，${card.name}，$status'
          '${card.isTopLevel ? '，根节点' : ''}'
          '${card.activeStrengtheningLevel == null ? '，基础要求' : '，强化等级 ${card.activeStrengtheningLevel}'}'
          '${card.isInternalized ? '，已内化' : ''}'
          '${selecting
              ? blocked
                    ? '，不能选作父节点：此节点当前无效'
                    : '，选择为父节点'
              : '，打开操作'}',
      child: detailed
          ? _NationalFocusNodeCard(
              card: card,
              selecting: selecting,
              blocked: blocked,
              onTap: onTap,
            )
          // 简洁视图严格只留圆形状态图标 + 名称：没有卡片底色、外框和投影。
          : Material(
              type: MaterialType.transparency,
              child: _NationalFocusSimpleNode(
                card: card,
                compactInGroup: compactInGroup,
                onTap: onTap,
              ),
            ),
    );
  }
}

/// 简洁视图节点：圆形状态图标 + 名称，不占卡片底色、外框与投影。
class _NationalFocusSimpleNode extends StatelessWidget {
  const _NationalFocusSimpleNode({
    required this.card,
    this.compactInGroup = false,
    required this.onTap,
  });

  final NationalFocusCard card;
  final bool compactInGroup;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PactaStatusColors.of(context);
    final wellDiameter = compactInGroup
        ? PactaIconSizes.lg
        : PactaIconSizes.hero;
    final iconData = switch (card.state) {
      NationalFocusCardState.pendingTodayConfirmation => Icons.hourglass_top,
      _ => nationalFocusIconData(card.iconKey),
    };
    final iconColor = switch (card.state) {
      NationalFocusCardState.lit => status.onSuccessContainer,
      NationalFocusCardState.pendingTodayConfirmation =>
        colors.onTertiaryContainer,
      NationalFocusCardState.extinguished => colors.onSurfaceVariant,
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(_nodeCardRadius),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compactInGroup ? PactaSpacing.xs : PactaSpacing.sm,
          vertical: compactInGroup ? PactaSpacing.xxs : PactaSpacing.xs,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: wellDiameter,
              height: wellDiameter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: switch (card.state) {
                  NationalFocusCardState.lit => status.successContainer,
                  NationalFocusCardState.pendingTodayConfirmation =>
                    colors.tertiaryContainer,
                  NationalFocusCardState.extinguished =>
                    colors.surfaceContainerHighest,
                },
                border: Border.all(color: colors.outlineVariant),
              ),
              child: compactInGroup
                  ? Icon(iconData, size: PactaIconSizes.sm, color: iconColor)
                  : Icon(iconData, size: PactaIconSizes.md, color: iconColor),
            ),
            SizedBox(height: compactInGroup ? PactaSpacing.xxs : 3),
            Text(
              card.name,
              textAlign: TextAlign.center,
              style: compactInGroup
                  ? theme.textTheme.bodySmall?.copyWith(
                      fontWeight: PactaFonts.medium,
                    )
                  : theme.textTheme.titleSmall,
              maxLines: compactInGroup ? 1 : 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
