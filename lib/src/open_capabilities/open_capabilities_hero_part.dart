part of 'open_capabilities_page.dart';

extension _NationalFocusAiHero on _NationalFocusAiAnalysisPageState {
  Widget buildAnalysis(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final now = DateTime.now().toUtc();
    final activeGrants = _grants.where((g) => g.isActiveAt(now)).toList();
    final expiredGrants = _grants.where((g) => !g.isActiveAt(now)).toList();
    final canManage = widget.mcpUrl != null && widget.repository != null;

    return PactaSurfaces.wrapIfMissing(
      context,
      Scaffold(
        appBar: AppBar(
          leading: const PactaBackButton(),
          title: const Text('开放能力'),
          actionsPadding: PactaSpacing.appBarActionsPadding(context),
          actions: [
            Tooltip(
              key: _infoTooltipKey,
              message:
                  'AI 读取最近一次上传的云端快照，已内置 better-national-focus 技能。'
                  '读写连接可新建或编辑卡片、管理强化与树挂载，每次写入自动保留历史备份，'
                  '绝不修改点亮状态、连胜与失败记录。',
              child: IconButton(
                onPressed: () =>
                    _infoTooltipKey.currentState?.ensureTooltipVisible(),
                icon: const Icon(Icons.info_outline, size: PactaIconSizes.md),
              ),
            ),
          ],
        ),
        body: PactaRefreshableScrollView(
          listKey: const ValueKey('national-focus-ai-analysis-page'),
          onRefresh: () => _loadData(silent: !_loading && _loadError == null),
          children: [
            _buildHeroCard(
              context,
              activeCount: activeGrants.length,
              canManage: canManage,
            ),
            if (_actionMessage != null) ...[
              const SizedBox(height: PactaSpacing.md),
              PactaInfoCallout(message: _actionMessage!),
            ],
            PactaSectionHeader(
              title: '已授权连接',
              trailing: activeGrants.length > 1
                  ? PactaSectionAction(
                      label: '全部撤销',
                      buttonKey: const ValueKey('national-focus-ai-revoke-all'),
                      onPressed: _working ? null : _revokeAllGrants,
                    )
                  : null,
            ),
            _buildGrantsSection(
              context,
              now,
              colors,
              activeGrants: activeGrants,
              expiredGrants: expiredGrants,
            ),
            const PactaSectionHeader(title: '最近记录'),
            _buildAuditSection(context, colors),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCard(
    BuildContext context, {
    required int activeCount,
    required bool canManage,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusText = widget.mcpUrl == null || widget.repository == null
        ? '连接服务未配置'
        : activeCount == 0
        ? '支持 Antigravity、Claude Code、Codex、DSH、Cursor 等客户端'
        : '已有 $activeCount 个连接生效，支持只读分析与受限编辑';

    return Card(
      child: Padding(
        padding: PactaSpacing.cardInsets,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final header = Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(
                          PactaSpacing.menuItemRadius,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(PactaSpacing.sm),
                        child: Icon(
                          Icons.hub_outlined,
                          size: PactaIconSizes.md,
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: PactaSpacing.md),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '外部工具接入',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: PactaFonts.semibold,
                            ),
                          ),
                          const SizedBox(height: PactaSpacing.xxs),
                          Text(
                            statusText,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
                final builtinButton = OutlinedButton(
                  key: const ValueKey('national-focus-ai-builtin-skills'),
                  onPressed: () => _showBuiltInSkillsDialog(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.primary,
                    side: BorderSide(color: colors.outlineVariant),
                    padding: const EdgeInsets.symmetric(
                      horizontal: PactaSpacing.sm,
                      vertical: PactaSpacing.xs,
                    ),
                    minimumSize: const Size(48, 34),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    visualDensity: VisualDensity.compact,
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_outlined,
                        size: PactaIconSizes.micro,
                        color: colors.primary,
                      ),
                      const SizedBox(width: PactaSpacing.xs),
                      Text(
                        '内置技能',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: PactaFonts.medium,
                        ),
                      ),
                      const SizedBox(width: PactaSpacing.xxs),
                      Icon(
                        Icons.chevron_right,
                        size: PactaIconSizes.micro,
                        color: colors.primary,
                      ),
                    ],
                  ),
                );
                final stackHeader =
                    constraints.maxWidth < 320 ||
                    MediaQuery.textScalerOf(context).scale(16) > 24;
                if (stackHeader) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      const SizedBox(height: PactaSpacing.sm),
                      Align(
                        alignment: Alignment.centerRight,
                        child: builtinButton,
                      ),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: header),
                    const SizedBox(width: PactaSpacing.sm),
                    builtinButton,
                  ],
                );
              },
            ),
            if (!canManage) ...[
              const SizedBox(height: PactaSpacing.md),
              const PactaInfoCallout(message: '服务地址或登录会话尚未配置，请联系应用维护者。'),
            ],
            const SizedBox(height: PactaSpacing.lg),
            LayoutBuilder(
              builder: (context, constraints) {
                final createButton = FilledButton.icon(
                  key: const ValueKey('national-focus-ai-create'),
                  onPressed: canManage && !_working ? _openCreateSheet : null,
                  icon: const Icon(Icons.add_link, size: PactaIconSizes.sm),
                  label: const Text('创建连接'),
                );
                final syncFlow = _ensureSyncFlow();
                final syncBusy = syncFlow?.busy ?? false;
                final syncButton = widget.cloudSyncRepository == null
                    ? null
                    : OutlinedButton.icon(
                        key: const ValueKey('national-focus-ai-open-sync'),
                        // 策略刷新 / 弹层打开期间禁用，弱网下也不会重复开层。
                        onPressed: syncBusy ? null : _openCloudSync,
                        icon: const Icon(
                          Icons.sync_outlined,
                          size: PactaIconSizes.sm,
                        ),
                        label: const Text('数据同步'),
                      );
                if (syncButton == null) return createButton;
                if (constraints.maxWidth >= 420) {
                  return Row(
                    children: [
                      Expanded(child: createButton),
                      const SizedBox(width: PactaSpacing.sm),
                      Expanded(child: syncButton),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    createButton,
                    const SizedBox(height: PactaSpacing.sm),
                    syncButton,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
