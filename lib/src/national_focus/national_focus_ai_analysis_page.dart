import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../personal_memory/personal_memory_page.dart';
import '../personal_memory/personal_memory_repository.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_disclosure_section.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_popup_menu_button.dart';
import 'national_focus_ai_access.dart';
import 'national_focus_client_icons.dart';
import 'national_focus_shared_widgets.dart';

/// 从「不可访问」开启记忆权限后给用户的轻提示：MCP 客户端只在连接时读取
/// 工具清单，已连接的会话需要重连或刷新才能看到新增工具。
const String grantMemoryAccessEnabledHint = '已连接的外部客户端可能需要重连或刷新工具列表才能看到新工具';

class NationalFocusAiAnalysisEntry extends StatelessWidget {
  const NationalFocusAiAnalysisEntry({
    super.key,
    required this.mcpUrl,
    required this.repository,
    this.onOpenSync,
    this.accountTimeZoneIdLoader,
    this.personalMemoryRepository,
  });

  final String? mcpUrl;
  final NationalFocusAiGrantRepository? repository;
  final VoidCallback? onOpenSync;
  final Future<String?> Function()? accountTimeZoneIdLoader;
  final PersonalMemoryRepository? personalMemoryRepository;

  @override
  Widget build(BuildContext context) => PactaGroupedList(
    children: [
      PactaSettingsTile(
        tileKey: const ValueKey('national-focus-ai-entry'),
        leadingIcon: Icons.auto_awesome_outlined,
        title: '开放能力',
        subtitle: '连接外部 AI 工具与服务，管理访问权限与记录',
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => NationalFocusAiAnalysisPage(
              mcpUrl: mcpUrl,
              repository: repository,
              onOpenSync: onOpenSync,
              accountTimeZoneIdLoader: accountTimeZoneIdLoader,
              personalMemoryRepository: personalMemoryRepository,
            ),
          ),
        ),
      ),
    ],
  );
}

class NationalFocusAiAnalysisPage extends StatefulWidget {
  const NationalFocusAiAnalysisPage({
    super.key,
    required this.mcpUrl,
    required this.repository,
    this.onOpenSync,
    this.accountTimeZoneIdLoader,
    this.personalMemoryRepository,
  });

  final String? mcpUrl;
  final NationalFocusAiGrantRepository? repository;
  final VoidCallback? onOpenSync;
  final Future<String?> Function()? accountTimeZoneIdLoader;
  final PersonalMemoryRepository? personalMemoryRepository;

  @override
  State<NationalFocusAiAnalysisPage> createState() =>
      _NationalFocusAiAnalysisPageState();
}

class _NationalFocusAiAnalysisPageState
    extends State<NationalFocusAiAnalysisPage> {
  final GlobalKey<TooltipState> _infoTooltipKey = GlobalKey<TooltipState>();
  List<NationalFocusAiGrant> _grants = const [];
  List<NationalFocusAiAuditLog> _auditLogs = const [];
  String? _loadError;
  String? _actionMessage;
  bool _loading = true;
  bool _working = false;
  bool _expiredExpanded = false;
  String? _displayTimeZoneId;
  final Set<String> _expandedAuditLogIds = <String>{};

  @override
  void initState() {
    super.initState();
    unawaited(_loadTimeZone());
    unawaited(_loadData());
  }

  Future<void> _loadTimeZone() async {
    final loader = widget.accountTimeZoneIdLoader;
    if (loader == null) return;
    try {
      final zone = await loader();
      if (!mounted) return;
      setState(() => _displayTimeZoneId = zone);
    } catch (_) {
      // 时区读取失败时回退到本机时区。
    }
  }

  Future<void> _loadData() async {
    final repository = widget.repository;
    if (repository == null) {
      setState(() {
        _loading = false;
        _loadError = null;
        _grants = const [];
        _auditLogs = const [];
      });
      return;
    }
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait<Object>([
        repository.listMyGrants(),
        repository.listRecentAuditLogs(limit: 20),
      ]);
      if (!mounted) return;
      setState(() {
        _grants = results[0] as List<NationalFocusAiGrant>;
        _auditLogs = results[1] as List<NationalFocusAiAuditLog>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = _friendlyError(error);
      });
    }
  }

  Future<void> _openCreateSheet() async {
    final repository = widget.repository;
    final mcpUrl = widget.mcpUrl;
    if (repository == null || mcpUrl == null || _working) return;
    final created = await showModalBottomSheet<CreatedNationalFocusAiGrant>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CreateConnectionSheet(
        mcpUrl: mcpUrl,
        onCreate:
            ({
              required String label,
              required NationalFocusAiScope scope,
              Duration? ttl,
              String? agentPreset,
              GrantMemoryAccess memoryAccess = GrantMemoryAccess.none,
            }) => repository.createGrant(
              label: label,
              scope: scope,
              ttl: ttl,
              agentPreset: agentPreset,
              memoryAccess: memoryAccess,
            ),
      ),
    );
    if (!mounted || created == null) return;
    setState(() => _actionMessage = '已创建连接「${created.grant.label}」。');
    await _loadData();
  }

  Future<void> _setMemoryAccess(
    NationalFocusAiGrant grant,
    GrantMemoryAccess access,
  ) async {
    final repository = widget.repository;
    if (repository == null || _working) return;
    if (!access.allowedFor(grant.scope)) return;
    setState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      await repository.setMemoryAccess(grant.id, access);
      if (!mounted) return;
      setState(() {
        _actionMessage =
            grant.memoryAccess == GrantMemoryAccess.none &&
                access != GrantMemoryAccess.none
            ? grantMemoryAccessEnabledHint
            : '已更新「${grant.label}」的记忆权限。';
      });
      await _loadData();
    } catch (error) {
      if (mounted) setState(() => _actionMessage = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _revokeGrant(NationalFocusAiGrant grant) async {
    final repository = widget.repository;
    if (repository == null || _working) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('撤销「${grant.label}」？'),
        content: const Text('撤销后，该连接令牌会立即失效并从列表移除，历史调用日志仍会保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('保留连接'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认撤销'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      await repository.revokeGrant(grant.id);
      if (!mounted) return;
      setState(() => _actionMessage = '已撤销连接「${grant.label}」。');
      await _loadData();
    } catch (error) {
      if (mounted) setState(() => _actionMessage = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _deleteGrant(NationalFocusAiGrant grant) async {
    final repository = widget.repository;
    if (repository == null || _working) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('删除「${grant.label}」？'),
        content: const Text('删除后该条失效连接记录将从列表中移除，历史调用日志仍会保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      await repository.deleteGrant(grant.id);
      if (!mounted) return;
      setState(() => _actionMessage = '已删除失效连接「${grant.label}」。');
      await _loadData();
    } catch (error) {
      if (mounted) setState(() => _actionMessage = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _revokeAllGrants() async {
    final repository = widget.repository;
    if (repository == null || _working) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('撤销全部连接？'),
        content: const Text('当前所有生效中的连接令牌都会立即失效并移除，历史调用日志仍会保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('全部撤销'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      final count = await repository.revokeAllGrants();
      if (!mounted) return;
      setState(() => _actionMessage = '已撤销 $count 个有效连接。');
      await _loadData();
    } catch (error) {
      if (mounted) setState(() => _actionMessage = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _clearExpiredGrants() async {
    final repository = widget.repository;
    if (repository == null || _working) return;
    setState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      final count = await repository.clearExpiredGrants();
      if (!mounted) return;
      setState(() => _actionMessage = '已清空 $count 条已过期连接。');
      await _loadData();
    } catch (error) {
      if (mounted) setState(() => _actionMessage = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final now = DateTime.now().toUtc();
    final activeGrants = _grants.where((g) => g.isActiveAt(now)).toList();
    final expiredGrants = _grants.where((g) => !g.isActiveAt(now)).toList();
    final canManage = widget.mcpUrl != null && widget.repository != null;

    return PactaSurfaces.wrapIfMissing(
      context,
      Scaffold(
        appBar: AppBar(
          title: const Text('开放能力'),
          actions: [
            IconButton(
              onPressed: (_loading || _working || widget.repository == null)
                  ? null
                  : _loadData,
              tooltip: '刷新状态',
              icon: const Icon(Icons.refresh, size: PactaIconSizes.md),
            ),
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
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              key: const ValueKey('national-focus-ai-analysis-page'),
              padding: PactaSpacing.pageInsets(context),
              children: [
                _buildHeroCard(
                  context,
                  activeCount: activeGrants.length,
                  canManage: canManage,
                ),
                if (_actionMessage != null) ...[
                  const SizedBox(height: PactaSpacing.md),
                  NationalFocusInfoCallout(message: _actionMessage!),
                ],
                PactaSectionHeader(
                  title: '已授权连接',
                  trailing: activeGrants.length > 1
                      ? TextButton(
                          key: const ValueKey('national-focus-ai-revoke-all'),
                          onPressed: _working ? null : _revokeAllGrants,
                          child: const Text('全部撤销'),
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
                const PactaSectionHeader(title: '记忆与上下文'),
                PersonalMemoryEntryCard(
                  repository: widget.personalMemoryRepository,
                  accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
                  writableMemoryGrantLabels: (!_loading && _loadError == null)
                      ? [
                          for (final grant in activeGrants)
                            if (grant.memoryAccess ==
                                GrantMemoryAccess.readWrite)
                              grant.label,
                        ]
                      : null,
                ),
                const PactaSectionHeader(title: '最近调用与写入记录'),
                _buildAuditSection(context, colors),
              ],
            ),
          ),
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
                const SizedBox(width: PactaSpacing.sm),
                OutlinedButton(
                  key: const ValueKey('national-focus-ai-builtin-skills'),
                  onPressed: () => _showBuiltInSkillsDialog(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.primary,
                    side: BorderSide(color: colors.outlineVariant),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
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
                ),
              ],
            ),
            if (!canManage) ...[
              const SizedBox(height: PactaSpacing.md),
              const NationalFocusInfoCallout(
                message: '服务地址或登录会话尚未配置，请联系应用维护者。',
              ),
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
                final syncButton = widget.onOpenSync == null
                    ? null
                    : OutlinedButton.icon(
                        key: const ValueKey('national-focus-ai-open-sync'),
                        onPressed: widget.onOpenSync,
                        icon: const Icon(
                          Icons.sync_outlined,
                          size: PactaIconSizes.sm,
                        ),
                        label: const Text('前往数据同步'),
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
        NationalFocusAgentPreset.genericHttp;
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
    final metaText = '$timeMetaText，$lastUsedText';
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
                      Text('$timeMetaText，', softWrap: false, style: metaStyle),
                      Text(lastUsedText, softWrap: false, style: metaStyle),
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

  Widget _buildAuditSection(BuildContext context, ColorScheme colors) {
    final theme = Theme.of(context);
    if (_loading) {
      return PactaGroupedList(
        children: [
          Padding(
            padding: PactaSpacing.cardInsets,
            child: Text(
              '正在读取最近调用记录…',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      );
    }
    if (_auditLogs.isEmpty) {
      return PactaGroupedList(
        children: [
          Padding(
            padding: PactaSpacing.cardInsets,
            child: Text(
              '尚无调用记录',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      );
    }
    return PactaGroupedList(
      children: [for (final log in _auditLogs) _buildAuditRow(context, log)],
    );
  }

  static final RegExp _legacyFailureRangePattern = RegExp(
    r'^查询失败记录\s+(\d{4}-\d{2}-\d{2})\.\.(\d{4}-\d{2}-\d{2})$',
  );
  static final RegExp _memoryWriteAuditPattern = RegExp(
    r'^写入个人记忆（条目\s+(\d+) 条\s*(?:：(.*))?）$',
  );
  static final RegExp _memoryReadOnDemandPattern = RegExp(
    r'^读取个人记忆条目（按需\s+(\d+) 条\s*(?:：(.*?))?(?:；缺失 \d+ 条)?）$',
  );
  static final RegExp _batchAuditPattern = RegExp(
    r'^批量修改国策（(\d+) 项）(?:：(.*))?$',
  );
  static final RegExp _legacyBatchAuditPattern = RegExp(
    r'^批量执行\s+(\d+) 项\s*(?:：(.*))?$',
  );

  String _formatAuditSummary(String raw) {
    final match = _legacyFailureRangePattern.firstMatch(raw.trim());
    if (match != null) {
      return '查询失败记录（${match.group(1)} 至 ${match.group(2)}）';
    }
    return raw;
  }

  List<String> _splitAuditDetail(String? raw, String separator, int count) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return const [];
    final items = [
      for (final item in value.split(separator))
        if (item.trim().isNotEmpty) item.trim(),
    ];
    // 标题本身可能含分隔字符；只有切分数与声明数量一致时才按条目编号，
    // 否则保留原文段落，避免编号数与计数胶囊自相矛盾。
    return items.length == count ? items : const [];
  }

  _AuditLogPresentation _presentAuditLog(NationalFocusAiAuditLog log) {
    final raw = _formatAuditSummary(log.summary).trim();
    if (log.isWrite) {
      final memory = _memoryWriteAuditPattern.firstMatch(raw);
      if (memory != null) {
        final details = _splitAuditDetail(
          memory.group(2),
          '；',
          int.parse(memory.group(1)!),
        );
        if (details.isNotEmpty) {
          return _AuditLogPresentation(
            title: '写入个人记忆',
            countLabel: '${memory.group(1)} 条',
            detailItems: details,
          );
        }
        final paragraph = memory.group(2)?.trim();
        if (paragraph != null && paragraph.isNotEmpty) {
          return _AuditLogPresentation(
            title: '写入个人记忆',
            countLabel: '${memory.group(1)} 条',
            detailItems: [paragraph],
            numbered: false,
          );
        }
      }
      final batch =
          _batchAuditPattern.firstMatch(raw) ??
          _legacyBatchAuditPattern.firstMatch(raw);
      if (batch != null) {
        final details = _splitAuditDetail(
          batch.group(2),
          '；',
          int.parse(batch.group(1)!),
        );
        if (details.isNotEmpty) {
          return _AuditLogPresentation(
            title: '批量修改国策',
            countLabel: '${batch.group(1)} 项',
            detailItems: details,
          );
        }
        final paragraph = batch.group(2)?.trim();
        if (paragraph != null && paragraph.isNotEmpty) {
          return _AuditLogPresentation(
            title: '批量修改国策',
            countLabel: '${batch.group(1)} 项',
            detailItems: [paragraph],
            numbered: false,
          );
        }
      }
    } else {
      final read = _memoryReadOnDemandPattern.firstMatch(raw);
      if (read != null) {
        final details = _splitAuditDetail(
          read.group(2),
          '；',
          int.parse(read.group(1)!),
        );
        if (details.isNotEmpty) {
          return _AuditLogPresentation(
            title: '读取个人记忆条目',
            countLabel: '${read.group(1)} 条',
            detailItems: details,
          );
        }
        final paragraph = read.group(2)?.trim();
        if (paragraph != null && paragraph.isNotEmpty) {
          return _AuditLogPresentation(
            title: '读取个人记忆条目',
            countLabel: '${read.group(1)} 条',
            detailItems: [paragraph],
            numbered: false,
          );
        }
      }
    }
    return _AuditLogPresentation(title: raw);
  }

  Widget _buildAuditRow(BuildContext context, NationalFocusAiAuditLog log) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = PactaSurfaces.of(context);
    final timeLabel = formatPactaRelativePast(
      log.createdAt,
      timeZoneId: _displayTimeZoneId,
    );
    final presentation = _presentAuditLog(log);
    final hasDetails = presentation.detailItems.isNotEmpty;
    final expanded = hasDetails && _expandedAuditLogIds.contains(log.id);
    final revision = log.snapshotRevision;
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _AuditKindIcon(isWrite: log.isWrite),
              const SizedBox(width: PactaSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  presentation.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: PactaFonts.medium,
                                  ),
                                ),
                              ),
                              if (presentation.countLabel != null) ...[
                                const SizedBox(width: PactaSpacing.xs),
                                _AuditCountChip(
                                  key: ValueKey(
                                    'national-focus-ai-audit-count-${log.id}',
                                  ),
                                  label: presentation.countLabel!,
                                  expanded: expanded,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (log.isWrite && revision != null) ...[
                          const SizedBox(width: PactaSpacing.sm),
                          Text(
                            '第 $revision 版',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: PactaSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            log.grantLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: PactaSpacing.sm),
                        Text(
                          timeLabel,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (expanded) ...[
            const SizedBox(height: PactaSpacing.sm),
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: surfaces.hairline)),
              ),
              child: Padding(
                padding: const EdgeInsets.only(top: PactaSpacing.sm),
                child: presentation.numbered
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (
                            var index = 0;
                            index < presentation.detailItems.length;
                            index++
                          )
                            Padding(
                              padding: EdgeInsets.only(
                                bottom:
                                    index == presentation.detailItems.length - 1
                                    ? 0
                                    : PactaSpacing.xs,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 24,
                                    ),
                                    child: Text(
                                      '${index + 1}.',
                                      maxLines: 1,
                                      softWrap: false,
                                      textAlign: TextAlign.right,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant
                                                .withValues(alpha: 0.65),
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: PactaSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      presentation.detailItems[index],
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      )
                    : Text(
                        presentation.detailItems.single,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
              ),
            ),
          ],
        ],
      ),
    );
    final key = ValueKey('national-focus-ai-audit-${log.id}');
    if (!hasDetails) return KeyedSubtree(key: key, child: body);
    return InkWell(
      key: key,
      onTap: () => setState(() {
        if (!_expandedAuditLogIds.remove(log.id)) {
          _expandedAuditLogIds.add(log.id);
        }
      }),
      child: body,
    );
  }

  String _friendlyError(Object error) {
    if (error is NationalFocusAiAccessError) {
      switch (error.code) {
        case '42501':
          return '当前账号状态不允许执行此操作，请重新登录后重试。';
        case 'PT429':
          return '有效连接数量已达上限，请先撤销不再使用的连接。';
        case '22023':
          return '连接参数无效，请检查名称与有效期后重试。';
      }
    }
    return formatUserError(error, fallback: '无法完成 AI 连接操作，请检查网络后重试。');
  }
}

class _BuiltInSkillItem extends StatelessWidget {
  const _BuiltInSkillItem({
    required this.name,
    required this.tag,
    required this.tone,
    required this.description,
  });

  final String name;
  final String tag;
  final PactaStatusBadgeTone tone;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: PactaFonts.semibold,
                  ),
                ),
                PactaStatusBadge(label: tag, tone: tone),
              ],
            ),
            const SizedBox(height: PactaSpacing.xs),
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuditLogPresentation {
  const _AuditLogPresentation({
    required this.title,
    this.countLabel,
    this.detailItems = const [],
    this.numbered = true,
  });

  final String title;
  final String? countLabel;
  final List<String> detailItems;
  final bool numbered;
}

class _AuditKindIcon extends StatelessWidget {
  const _AuditKindIcon({required this.isWrite});

  final bool isWrite;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: isWrite ? colors.primaryContainer : colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Icon(
        isWrite ? Icons.edit_outlined : Icons.visibility_outlined,
        size: PactaIconSizes.sm,
        color: isWrite ? colors.onPrimaryContainer : colors.onSurfaceVariant,
      ),
    );
  }
}

class _AuditCountChip extends StatelessWidget {
  const _AuditCountChip({
    super.key,
    required this.label,
    required this.expanded,
  });

  final String label;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 2, 4, 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: PactaFonts.medium,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: PactaSpacing.xxs),
            AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: const Duration(milliseconds: 180),
              child: Icon(
                Icons.expand_more,
                size: PactaIconSizes.micro,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateConnectionSheet extends StatefulWidget {
  const _CreateConnectionSheet({required this.mcpUrl, required this.onCreate});

  final String mcpUrl;
  final Future<CreatedNationalFocusAiGrant> Function({
    required String label,
    required NationalFocusAiScope scope,
    Duration? ttl,
    String? agentPreset,
    GrantMemoryAccess memoryAccess,
  })
  onCreate;

  @override
  State<_CreateConnectionSheet> createState() => _CreateConnectionSheetState();
}

class _CreateConnectionSheetState extends State<_CreateConnectionSheet> {
  final _labelController = TextEditingController(
    text: NationalFocusAgentPreset.antigravity.defaultConnectionName,
  );
  final _customTtlController = TextEditingController(text: '14');
  NationalFocusAgentPreset _preset = NationalFocusAgentPreset.antigravity;
  NationalFocusAiScope _scope = NationalFocusAiScope.read;
  GrantMemoryAccess _memoryAccess = GrantMemoryAccess.none;
  NationalFocusAiTtlPreset _ttlPreset = NationalFocusAiTtlPreset.sevenDays;
  bool _customTtlSelected = false;
  NationalFocusAiCustomTtlUnit _customTtlUnit =
      NationalFocusAiCustomTtlUnit.days;
  bool _labelEditedManually = false;
  bool _submitting = false;
  String? _error;
  CreatedNationalFocusAiGrant? _created;

  @override
  void dispose() {
    _labelController.dispose();
    _customTtlController.dispose();
    super.dispose();
  }

  void _selectPreset(NationalFocusAgentPreset preset) {
    setState(() {
      _preset = preset;
      if (!_labelEditedManually && _created == null) {
        _labelController.text = preset.defaultConnectionName;
      }
    });
  }

  /// 主权限变化时收敛记忆权限：只读连接不能携带「可读写记忆」。
  void _selectScope(NationalFocusAiScope scope) {
    setState(() {
      _scope = scope;
      if (!_memoryAccess.allowedFor(scope)) {
        _memoryAccess = GrantMemoryAccess.read;
      }
    });
  }

  Future<void> _submit() async {
    final label = _labelController.text.trim();
    if (label.isEmpty) {
      setState(() => _error = '请输入连接名称。');
      return;
    }
    Duration? ttl;
    if (_customTtlSelected) {
      ttl = parseCustomNationalFocusTtl(
        _customTtlController.text,
        _customTtlUnit,
      );
      if (ttl == null) {
        setState(() => _error = '自定义有效期需在 1 分钟至 3650 天之间。');
        return;
      }
    } else {
      ttl = _ttlPreset.duration;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final created = await widget.onCreate(
        label: label,
        scope: _scope,
        ttl: ttl,
        agentPreset: _preset.storageValue,
        memoryAccess: _memoryAccess,
      );
      if (!mounted) return;
      setState(() {
        _created = created;
        _submitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = error is NationalFocusAiAccessError && error.code == 'PT429'
            ? '有效连接数量已达上限，请先撤销不再使用的连接。'
            : formatUserError(error, fallback: '创建连接失败，请稍后重试。');
      });
    }
  }

  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final created = _created;
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + viewInsets),
      child: SingleChildScrollView(
        child: created == null
            ? _buildCreateForm(context)
            : _buildCredentialResult(context, created),
      ),
    );
  }

  Widget _buildCreateForm(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '创建 MCP 连接',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: PactaFonts.semibold,
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        Text('客户端预设', style: theme.textTheme.labelLarge),
        const SizedBox(height: PactaSpacing.xs),
        Wrap(
          spacing: PactaSpacing.sm,
          runSpacing: PactaSpacing.xs,
          children: [
            for (final preset in NationalFocusAgentPreset.values)
              ChoiceChip(
                label: Text(preset.label),
                selected: _preset == preset,
                onSelected: _submitting ? null : (_) => _selectPreset(preset),
              ),
          ],
        ),
        const SizedBox(height: PactaSpacing.md),
        TextField(
          key: const ValueKey('national-focus-ai-grant-label'),
          controller: _labelController,
          enabled: !_submitting,
          maxLength: 80,
          onChanged: (_) => _labelEditedManually = true,
          decoration: pactaCardInputDecoration(
            context,
            labelText: '连接名称',
            hintText: '例如：MacBook Codex、家里 Antigravity',
            enabled: !_submitting,
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        Text('授权范围', style: theme.textTheme.labelLarge),
        const SizedBox(height: PactaSpacing.xs),
        SegmentedButton<NationalFocusAiScope>(
          segments: [
            for (final scope in NationalFocusAiScope.values)
              ButtonSegment<NationalFocusAiScope>(
                value: scope,
                label: Text(scope.label),
              ),
          ],
          selected: {_scope},
          onSelectionChanged: _submitting
              ? null
              : (selection) => _selectScope(selection.first),
        ),
        const SizedBox(height: PactaSpacing.xs),
        Text(
          _scope == NationalFocusAiScope.readWrite
              ? '允许 AI 创建/修改卡片、调整强化与树结构并自动备份云端快照；禁止修改点亮状态、连胜与失败记录。'
              : '仅允许读取最近一次上传的云端快照与失败历史，不提供写入工具。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        Text('个人记忆权限', style: theme.textTheme.labelLarge),
        const SizedBox(height: PactaSpacing.xs),
        SegmentedButton<GrantMemoryAccess>(
          key: const ValueKey('national-focus-ai-memory-access'),
          segments: [
            for (final access in GrantMemoryAccess.values)
              ButtonSegment<GrantMemoryAccess>(
                value: access,
                label: Text(access.label),
                enabled: access.allowedFor(_scope),
              ),
          ],
          selected: {_memoryAccess},
          onSelectionChanged: _submitting
              ? null
              : (selection) => setState(() => _memoryAccess = selection.first),
        ),
        const SizedBox(height: PactaSpacing.xs),
        Text(
          _memoryAccess == GrantMemoryAccess.none
              ? '默认不可访问：该连接看不到也读不到你的个人记忆。'
              : _scope == NationalFocusAiScope.read
              ? '只读主权限最高仅可读记忆；外部客户端可能需要重连后才能看到记忆工具。'
              : '可读并可请求修改个人记忆；每次改动仍需你在对话中确认，且外部客户端可能需要重连后才能看到记忆工具。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        Text('有效期', style: theme.textTheme.labelLarge),
        const SizedBox(height: PactaSpacing.xs),
        Wrap(
          spacing: PactaSpacing.sm,
          runSpacing: PactaSpacing.xs,
          children: [
            for (final ttl in NationalFocusAiTtlPreset.values)
              ChoiceChip(
                label: Text(ttl.label),
                selected: !_customTtlSelected && _ttlPreset == ttl,
                onSelected: _submitting
                    ? null
                    : (_) => setState(() {
                        _customTtlSelected = false;
                        _ttlPreset = ttl;
                      }),
              ),
            ChoiceChip(
              key: const ValueKey('national-focus-ai-ttl-custom'),
              label: const Text('自定义'),
              selected: _customTtlSelected,
              onSelected: _submitting
                  ? null
                  : (_) => setState(() => _customTtlSelected = true),
            ),
          ],
        ),
        if (_customTtlSelected) ...[
          const SizedBox(height: PactaSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 108,
                child: TextField(
                  key: const ValueKey('national-focus-ai-ttl-custom-value'),
                  controller: _customTtlController,
                  enabled: !_submitting,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: pactaCardInputDecoration(
                    context,
                    labelText: '时长',
                    hintText: '14',
                    enabled: !_submitting,
                  ),
                ),
              ),
              const SizedBox(width: PactaSpacing.sm),
              Expanded(
                child: SegmentedButton<NationalFocusAiCustomTtlUnit>(
                  segments: [
                    for (final unit in NationalFocusAiCustomTtlUnit.values)
                      ButtonSegment<NationalFocusAiCustomTtlUnit>(
                        value: unit,
                        label: Text(unit.label),
                      ),
                  ],
                  selected: {_customTtlUnit},
                  onSelectionChanged: _submitting
                      ? null
                      : (selection) =>
                            setState(() => _customTtlUnit = selection.first),
                ),
              ),
            ],
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: PactaSpacing.md),
          NationalFocusInlineError(_error!),
        ],
        const SizedBox(height: PactaSpacing.lg),
        FilledButton.icon(
          key: const ValueKey('national-focus-ai-submit-create'),
          onPressed: _submitting ? null : _submit,
          icon: const Icon(Icons.vpn_key_outlined, size: PactaIconSizes.sm),
          label: Text(_submitting ? '生成中…' : '生成连接令牌'),
        ),
      ],
    );
  }

  Widget _buildCredentialResult(
    BuildContext context,
    CreatedNationalFocusAiGrant created,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final endpoint = nationalFocusMcpEndpointUrl(
      widget.mcpUrl,
      created.grant.scope,
    );
    final config = buildNationalFocusAgentConfig(
      preset: _preset,
      endpointUrl: endpoint,
      token: created.token,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '连接已创建',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: PactaFonts.semibold,
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        const NationalFocusInfoCallout(
          message: '令牌仅展示这一次，关闭后无法再次查看；如遗失请撤销后重新创建。',
        ),
        const SizedBox(height: PactaSpacing.md),
        Text('切换客户端配置格式', style: theme.textTheme.labelLarge),
        const SizedBox(height: PactaSpacing.xs),
        Wrap(
          spacing: PactaSpacing.sm,
          runSpacing: PactaSpacing.xs,
          children: [
            for (final preset in NationalFocusAgentPreset.values)
              ChoiceChip(
                label: Text(preset.label),
                selected: _preset == preset,
                onSelected: (_) => setState(() => _preset = preset),
              ),
          ],
        ),
        const SizedBox(height: PactaSpacing.md),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(PactaSpacing.md),
            child: SelectableText(
              config,
              key: const ValueKey('national-focus-ai-config-preview'),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ),
        const SizedBox(height: PactaSpacing.md),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('national-focus-ai-copy-token'),
                onPressed: () => _copy(created.token, '已复制连接令牌'),
                icon: const Icon(Icons.key_outlined, size: PactaIconSizes.sm),
                label: const Text('复制令牌'),
              ),
            ),
            const SizedBox(width: PactaSpacing.sm),
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('national-focus-ai-copy-config'),
                onPressed: () => _copy(config, '已复制 ${_preset.label} 配置'),
                icon: const Icon(Icons.copy_outlined, size: PactaIconSizes.sm),
                label: const Text('复制配置'),
              ),
            ),
          ],
        ),
        const SizedBox(height: PactaSpacing.sm),
        TextButton(
          key: const ValueKey('national-focus-ai-sheet-done'),
          onPressed: () => Navigator.of(context).pop(created),
          child: const Text('完成'),
        ),
      ],
    );
  }
}
