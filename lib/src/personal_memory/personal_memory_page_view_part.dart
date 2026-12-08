part of 'personal_memory_page.dart';

extension _PersonalMemoryPageView on _PersonalMemoryPageState {
  Widget buildPage(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final snapshot = _snapshot;
    return PactaSurfaces.wrapIfMissing(
      context,
      Scaffold(
        appBar: AppBar(
          title: const Text('个人记忆'),
          actions: [
            IconButton(
              key: const ValueKey('personal-memory-history-entry'),
              onPressed:
                  (_loading ||
                      _working ||
                      widget.repository == null ||
                      snapshot == null)
                  ? null
                  : _openHistory,
              tooltip: '历史版本',
              icon: const Icon(Icons.history, size: PactaIconSizes.md),
            ),
            IconButton(
              key: const ValueKey('personal-memory-refresh'),
              onPressed: (_loading || _working || widget.repository == null)
                  ? null
                  : _reload,
              tooltip: '刷新个人记忆',
              icon: const Icon(Icons.refresh, size: PactaIconSizes.md),
            ),
            Tooltip(
              key: _infoTooltipKey,
              message:
                  '个人记忆保存在你的 Pacta 云端账号，独立于业务快照与「重置所有记录」；'
                  '只有你在「开放能力」显式授权记忆权限的连接才能读取，'
                  '内容会按你的授权发送给你选择的第三方 AI 服务商。'
                  '记录什么、保留什么完全由你决定。',
              child: IconButton(
                onPressed: () =>
                    _infoTooltipKey.currentState?.ensureTooltipVisible(),
                icon: const Icon(Icons.info_outline, size: PactaIconSizes.md),
              ),
            ),
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              key: const ValueKey('personal-memory-page'),
              padding: PactaSpacing.pageInsets(context),
              children: [
                if (_loading)
                  _buildLoading(context)
                else if (_loadError != null)
                  _buildLoadError(context, colors)
                else if (snapshot != null) ...[
                  if (snapshot.memory.isEmpty)
                    _buildEmptyState(context, colors)
                  else
                    _buildPopulatedState(context, colors, snapshot),
                  if (!snapshot.memory.isEmpty) ...[
                    const SizedBox(height: PactaSpacing.xl),
                    _buildDangerZone(context, colors),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoading(BuildContext context) => Padding(
    padding: PactaSpacing.cardInsets,
    child: Row(
      children: [
        const SizedBox(
          width: PactaIconSizes.compact,
          height: PactaIconSizes.compact,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: PactaSpacing.md),
        Text('正在读取个人记忆…', style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  );

  Widget _buildLoadError(BuildContext context, ColorScheme colors) => Card(
    child: Padding(
      padding: PactaSpacing.cardInsets,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NationalFocusInlineError(_loadError!),
          const SizedBox(height: PactaSpacing.md),
          OutlinedButton.icon(
            onPressed: _reload,
            icon: const Icon(Icons.refresh, size: PactaIconSizes.sm),
            label: const Text('重试'),
          ),
        ],
      ),
    ),
  );

  Widget _buildEmptyState(BuildContext context, ColorScheme colors) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: PactaSpacing.cardInsets,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(PactaSpacing.sm),
                        child: Icon(
                          Icons.psychology_outlined,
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
                            '还没有个人记忆',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: PactaFonts.semibold,
                            ),
                          ),
                          const SizedBox(height: PactaSpacing.xxs),
                          Text(
                            '先从一段 AI 对话梳理长期背景，再逐条确认写入',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PactaSpacing.md),
                _buildEmptyReadinessBanner(context, colors),
                const SizedBox(height: PactaSpacing.md),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final copyButton = FilledButton.icon(
                      key: const ValueKey('personal-memory-copy-prompt'),
                      onPressed: _copyGrillPrompt,
                      icon: const Icon(
                        Icons.copy_outlined,
                        size: PactaIconSizes.sm,
                      ),
                      label: const Text('复制 AI 梳理引导语'),
                    );
                    final createButton = OutlinedButton.icon(
                      key: const ValueKey('personal-memory-manual-create'),
                      onPressed: _working ? null : () => _openEntryEditor(),
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: PactaIconSizes.sm,
                      ),
                      label: const Text('手动新建'),
                    );
                    if (constraints.maxWidth >= 420) {
                      return Row(
                        children: [
                          Expanded(child: copyButton),
                          const SizedBox(width: PactaSpacing.sm),
                          Expanded(child: createButton),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        copyButton,
                        const SizedBox(height: PactaSpacing.sm),
                        createButton,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        if (_actionMessage != null) ...[
          const SizedBox(height: PactaSpacing.md),
          NationalFocusInfoCallout(message: _actionMessage!),
        ],
      ],
    );
  }

  Widget _buildEmptyReadinessBanner(BuildContext context, ColorScheme colors) {
    final theme = Theme.of(context);
    final statusColors = PactaStatusColors.of(context);
    final writable = widget.writableMemoryGrantLabels;
    final (
      Color bg,
      Color fg,
      IconData icon,
      String message,
    ) = switch (writable) {
      final list? when list.isNotEmpty => (
        statusColors.successContainer,
        statusColors.onSuccessContainer,
        Icons.check_circle_outline,
        '${list.join('、')} 已开启「可读写记忆」，复制后直接粘贴对话即可开始梳理',
      ),
      final list? when list.isEmpty => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
        Icons.info_outline,
        '尚无连接开启「可读写记忆」，请先在「开放能力」中调整权限',
      ),
      _ => (
        colors.surfaceContainerHigh,
        colors.onSurfaceVariant,
        Icons.info_outline,
        '复制后粘贴给已开启「可读写记忆」权限的 AI 客户端即可开始梳理',
      ),
    };
    return DecoratedBox(
      key: const ValueKey('personal-memory-empty-readiness'),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: PactaIconSizes.sm, color: fg),
            const SizedBox(width: PactaSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPopulatedState(
    BuildContext context,
    ColorScheme colors,
    PersonalMemorySnapshot snapshot,
  ) {
    final theme = Theme.of(context);
    final memory = snapshot.memory;
    final atCapacity = memory.entries.length >= personalMemoryMaxEntries;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.isCached) ...[
          const _OfflineBadge(),
          const SizedBox(height: PactaSpacing.md),
        ],
        if (_actionMessage != null) ...[
          NationalFocusInfoCallout(message: _actionMessage!),
          const SizedBox(height: PactaSpacing.md),
        ],
        Card(
          child: InkWell(
            key: const ValueKey('personal-memory-core-summary'),
            borderRadius: BorderRadius.circular(PactaSpacing.cardRadius),
            onTap: _working ? null : _openCoreSummaryEditor,
            child: Padding(
              padding: PactaSpacing.cardInsets,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          '核心摘要',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: PactaFonts.medium,
                          ),
                        ),
                      ),
                      Text(
                        '${memory.coreSummary.trim().length} 字',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: PactaSpacing.xs),
                      Icon(
                        Icons.chevron_right,
                        size: PactaIconSizes.compact,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: PactaSpacing.sm),
                  Text(
                    memory.coreSummary.trim().isEmpty
                        ? '尚未填写核心摘要'
                        : memory.coreSummary,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
          ),
        ),
        PactaSectionHeader(
          title: '主题记忆',
          trailing: atCapacity
              ? Text(
                  '已达到 30 条上限',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                )
              : TextButton.icon(
                  key: const ValueKey('personal-memory-add-entry'),
                  onPressed: _working ? null : () => _openEntryEditor(),
                  icon: const Icon(Icons.add, size: PactaIconSizes.sm),
                  label: const Text('新建条目'),
                ),
        ),
        PactaGroupedList(
          children: [
            for (final entry in memory.entries)
              _buildEntryRow(context, colors, entry),
          ],
        ),
      ],
    );
  }

  /// 页面底部危险区：与《编辑资料》的「重置所有记录」同一视觉语义——错误色
  /// 标题 + 错误色图标，无箭头，整行可点。
  Widget _buildDangerZone(BuildContext context, ColorScheme colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PactaSectionHeader(title: '危险操作', titleColor: colors.error),
      PactaGroupedList(
        children: [
          PactaSettingsTile(
            tileKey: const ValueKey('personal-memory-clear-all'),
            leading: Icon(
              Icons.delete_forever_outlined,
              size: PactaIconSizes.md,
              color: colors.error,
            ),
            title: '清空全部个人记忆',
            subtitle: '清空后仍可在 15 版历史中恢复',
            subtitleMaxLines: 1,
            showChevron: false,
            enabled: !_working,
            onTap: _showClearAllFlow,
          ),
        ],
      ),
    ],
  );

  Widget _buildEntryRow(
    BuildContext context,
    ColorScheme colors,
    PersonalMemoryEntry entry,
  ) {
    final theme = Theme.of(context);
    final updated = entry.updatedAt;
    return InkWell(
      key: ValueKey('personal-memory-entry-row-${entry.id ?? entry.title}'),
      onTap: _working ? null : () => _openEntryEditor(entry: entry),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PactaSpacing.lg,
          vertical: PactaSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: PactaFonts.semibold,
                    ),
                  ),
                ),
                const SizedBox(width: PactaSpacing.sm),
                PactaStatusBadge(
                  label: entry.kind.label,
                  tone: PactaStatusBadgeTone.neutral,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              entry.whenToRead,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            if (updated != null) ...[
              const SizedBox(height: 6),
              Text(
                '更新于 ${formatPactaRelativePast(updated, timeZoneId: _displayTimeZoneId)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
