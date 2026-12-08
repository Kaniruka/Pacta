part of 'national_focus_ai_analysis_page.dart';

extension _NationalFocusAiGrants on _NationalFocusAiAnalysisPageState {
  Widget _buildGrantsSection(
    BuildContext context,
    DateTime now,
    ColorScheme colors, {
    required List<NationalFocusAiGrant> activeGrants,
    required List<NationalFocusAiGrant> expiredGrants,
  }) {
    final theme = Theme.of(context);
    if (_loading) {
      return PactaGroupedList(
        children: [
          Padding(
            padding: PactaSpacing.cardInsets,
            child: Row(
              children: [
                const SizedBox(
                  width: PactaIconSizes.compact,
                  height: PactaIconSizes.compact,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: PactaSpacing.md),
                Text('正在读取连接状态…', style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      );
    }
    if (_loadError != null) {
      return Card(
        child: Padding(
          padding: PactaSpacing.cardInsets,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NationalFocusInlineError(_loadError!),
              const SizedBox(height: PactaSpacing.md),
              OutlinedButton.icon(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh, size: PactaIconSizes.sm),
                label: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }
    final activeList = activeGrants.isEmpty
        ? PactaGroupedList(
            children: [
              Padding(
                padding: PactaSpacing.cardInsets,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expiredGrants.isEmpty ? '尚未创建连接' : '当前无生效连接',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: PactaSpacing.xs),
                    Text(
                      '点击上方「创建连接」，选择只读或读写权限并生成一次性配置。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          )
        : PactaGroupedList(
            children: [
              for (final grant in activeGrants)
                _buildGrantRow(context, grant, now),
            ],
          );

    if (expiredGrants.isEmpty) return activeList;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        activeList,
        const SizedBox(height: PactaSpacing.md),
        PactaGroupedList(
          children: [
            PactaDisclosureSection(
              key: const ValueKey('national-focus-ai-expired-section'),
              initiallyExpanded: _expiredExpanded,
              onExpansionChanged: (expanded) => _expiredExpanded = expanded,
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 2,
              ),
              childrenPadding: const EdgeInsets.only(bottom: 8),
              title: Text('已过期连接（${expiredGrants.length}）'),
              subtitle: const Text('已自动失效，可按需清理'),
              children: [
                for (final grant in expiredGrants)
                  _buildGrantRow(context, grant, now),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      key: const ValueKey('national-focus-ai-clear-expired'),
                      onPressed: _working ? null : _clearExpiredGrants,
                      icon: const Icon(
                        Icons.cleaning_services_outlined,
                        size: PactaIconSizes.sm,
                      ),
                      label: const Text('清空已过期'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGrantRow(
    BuildContext context,
    NationalFocusAiGrant grant,
    DateTime now,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColors = PactaStatusColors.of(context);
    final surfaces = PactaSurfaces.of(context);
    final active = grant.isActiveAt(now);
    final expired = grant.revokedAt == null && grant.isExpiredAt(now);
    final inactiveLabel = expired ? '已过期' : '已撤销';
    final preset =
        NationalFocusAgentPreset.fromStorage(grant.agentPreset) ??
        (grant.allowQueryToken
            ? NationalFocusAgentPreset.urlToken
            : NationalFocusAgentPreset.genericHttp);
    final String timeMetaText;
    if (grant.revokedAt != null) {
      timeMetaText =
          '撤销于 ${formatPactaRelativePast(grant.revokedAt!, now: now, timeZoneId: _displayTimeZoneId)}';
    } else if (grant.expiresAt == null) {
      timeMetaText = '永不过期';
    } else if (expired) {
      timeMetaText =
          '已于 ${formatPactaRelativePast(grant.expiresAt!, now: now, timeZoneId: _displayTimeZoneId)}过期';
    } else {
      timeMetaText =
          '${formatPactaCompactRemaining(grant.expiresAt!.difference(now))}到期';
    }
    final lastUsedText = grant.lastUsedAt == null
        ? '尚未使用'
        : '最近调用 ${formatPactaRelativePast(grant.lastUsedAt!, now: now, timeZoneId: _displayTimeZoneId)}';
    final metaSegments = <String>['$timeMetaText，', lastUsedText];
    final metaText = metaSegments.join();
    final metaStyle = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final (
      Color memBg,
      Color memFg,
      String memShortLabel,
    ) = switch (grant.memoryAccess) {
      GrantMemoryAccess.none => (
        colors.surfaceContainerHighest,
        colors.onSurfaceVariant,
        '未开记忆',
      ),
      GrantMemoryAccess.read => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
        '记忆仅读',
      ),
      GrantMemoryAccess.readWrite => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
        '记忆读写',
      ),
    };
    final brand = nationalFocusClientBrandColors(context, preset);
    final Widget? memoryMenu = active
        ? PactaPopupMenuButton<GrantMemoryAccess>(
            key: ValueKey('national-focus-ai-memory-access-${grant.id}'),
            enabled: !_working,
            label: memShortLabel,
            labelTrailing: const Icon(
              Icons.expand_more,
              size: PactaIconSizes.micro,
            ),
            labelBackgroundColor: memBg,
            labelForegroundColor: memFg,
            items: [
              for (final access in GrantMemoryAccess.values)
                PactaMenuItem(
                  value: access,
                  label: access.label,
                  enabled: access.allowedFor(grant.scope),
                  selected: access == grant.memoryAccess,
                ),
            ],
            onSelected: (access) => _setMemoryAccess(grant, access),
          )
        : null;
    final Widget trailingAction = active
        ? IconButton(
            key: ValueKey('national-focus-ai-revoke-${grant.id}'),
            onPressed: _working ? null : () => _revokeGrant(grant),
            tooltip: '撤销此连接',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 40, height: 40),
            padding: EdgeInsets.zero,
            icon: Icon(
              Icons.link_off_outlined,
              size: PactaIconSizes.md,
              color: colors.error,
            ),
          )
        : IconButton(
            key: ValueKey('national-focus-ai-delete-${grant.id}'),
            onPressed: _working ? null : () => _deleteGrant(grant),
            tooltip: '删除此记录',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 40, height: 40),
            padding: EdgeInsets.zero,
            icon: Icon(
              Icons.delete_outline,
              size: PactaIconSizes.md,
              color: colors.onSurfaceVariant,
            ),
          );

    return Padding(
      key: ValueKey('national-focus-ai-grant-${grant.id}'),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: brand.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: NationalFocusClientIcon(
                        key: ValueKey(
                          'national-focus-ai-client-icon-${grant.id}',
                        ),
                        preset: preset,
                        size: PactaIconSizes.compact,
                      ),
                    ),
                  ),
                ),
                if (active)
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: statusColors.onSuccessContainer,
                        shape: BoxShape.circle,
                        border: Border.all(color: surfaces.card, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: PactaSpacing.md),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        grant.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: PactaFonts.semibold,
                        ),
                      ),
                    ),
                    if (!active) ...[
                      const SizedBox(width: PactaSpacing.xs),
                      PactaStatusBadge(
                        label: inactiveLabel,
                        tone: PactaStatusBadgeTone.neutral,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: PactaSpacing.xxs),
                Semantics(
                  label: metaText,
                  excludeSemantics: true,
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.start,
                    children: [
                      // 每段自身不折行：放不下时整段换到下一行，
                      // 而不是在「到期」中间拆字。
                      for (final segment in metaSegments)
                        Text(segment, softWrap: false, style: metaStyle),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ?memoryMenu,
          trailingAction,
        ],
      ),
    );
  }

  Future<void> _showBuiltInSkillsDialog(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('national-focus-ai-builtin-skills-dialog'),
        title: const Text('MCP 内置技能'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '连接 MCP 后自动随服务端下发，无需在外部客户端额外安装。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: PactaSpacing.md),
              _BuiltInSkillItem(
                name: 'better-national-focus',
                tag: '国策设计',
                tone: PactaStatusBadgeTone.primary,
                description: '指导 AI 遵循低谷存活、三行卡面契约与国策组容错模型设计、复盘或受限修改国策树。',
              ),
              const SizedBox(height: PactaSpacing.sm),
              _BuiltInSkillItem(
                name: 'personal-memory',
                tag: '个人记忆',
                tone: PactaStatusBadgeTone.warning,
                description:
                    '内置深度梳理与去沉积写作规则，帮助获权 AI 先理解你的长期背景，再按需补充与修剪。仅对已开启记忆权限的连接生效。',
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }
}
