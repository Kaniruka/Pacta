import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../national_focus/national_focus_shared_widgets.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';
import 'personal_memory_error_text.dart';
import 'personal_memory_history_page.dart';
import 'personal_memory_repository.dart';

/// 空态主引导语：复制后直接粘贴给已授权「可读写记忆」的 AI，启动 `grill-me`
/// 深度梳理访谈；不含给人看的前置操作提示。
const String personalMemoryGrillPrompt =
    '请使用 personal-memory 技能，用 grill-me 的方式和我做一次深度梳理访谈：'
    '帮我把长期、可复用的个人背景（作息与精力节律、环境干扰、信息流灰区边界、'
    '反复踩过的坑、需要避开的约束）逐条问透，先达成一致理解再整理成核心摘要与主题记忆条目，'
    '并逐条和我确认后再写入个人记忆。';

/// 「开放能力」内的独立入口卡：摘要状态 + 条目数摘要，整行进入《个人记忆》。
///
/// 分区标题由开放能力页提供（`记忆与上下文`），入口卡自身不再重复标题；
/// 有内容态只保留副标题里的条目数，空态才用右侧中性「未建立」微标。
class PersonalMemoryEntryCard extends StatelessWidget {
  const PersonalMemoryEntryCard({
    super.key,
    required this.repository,
    this.accountTimeZoneIdLoader,
    this.writableMemoryGrantLabels,
  });

  final PersonalMemoryRepository? repository;
  final Future<String?> Function()? accountTimeZoneIdLoader;

  /// 当前在「开放能力」中已开启「可读写记忆」的生效连接名列表；为 `null` 时
  /// 表示未知（例如独立入口打开），空态页回落通用提示。
  final List<String>? writableMemoryGrantLabels;

  @override
  Widget build(BuildContext context) => PactaGroupedList(
    children: [
      _PersonalMemoryEntryTile(
        repository: repository,
        accountTimeZoneIdLoader: accountTimeZoneIdLoader,
        writableMemoryGrantLabels: writableMemoryGrantLabels,
      ),
    ],
  );
}

class _PersonalMemoryEntryTile extends StatefulWidget {
  const _PersonalMemoryEntryTile({
    required this.repository,
    this.accountTimeZoneIdLoader,
    this.writableMemoryGrantLabels,
  });

  final PersonalMemoryRepository? repository;
  final Future<String?> Function()? accountTimeZoneIdLoader;
  final List<String>? writableMemoryGrantLabels;

  @override
  State<_PersonalMemoryEntryTile> createState() =>
      _PersonalMemoryEntryTileState();
}

class _PersonalMemoryEntryTileState extends State<_PersonalMemoryEntryTile> {
  PersonalMemorySnapshot? _snapshot;
  bool _loading = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSummary());
  }

  Future<void> _loadSummary() async {
    final repository = widget.repository;
    if (repository == null || _loading) return;
    setState(() => _loading = true);
    try {
      final snapshot = await repository.load();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _loadFailed = false;
      });
    } catch (_) {
      // 入口卡只做摘要：读取失败必须让用户看见，避免把不可用误认为空记忆。
      if (!mounted) return;
      setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _subtitle {
    if (_loadFailed) return '摘要暂不可用，进入后可重试';
    final snapshot = _snapshot;
    if (snapshot == null) return '核心摘要与主题记忆，按连接授权给外部 AI';
    final memory = snapshot.memory;
    if (memory.isEmpty) return '尚无内容，可从 AI 对话梳理或手动新建';
    final entryText = '${memory.entries.length} 条主题';
    final stateText = memory.coreSummary.trim().isEmpty ? '未设置核心摘要' : '已设置核心摘要';
    return '$stateText，$entryText';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final snapshot = _snapshot;
    final showEmptyBadge =
        !_loadFailed && snapshot != null && snapshot.memory.isEmpty;
    return InkWell(
      key: const ValueKey('personal-memory-entry'),
      onTap: () async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PersonalMemoryPage(
              repository: widget.repository,
              accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
              writableMemoryGrantLabels: widget.writableMemoryGrantLabels,
            ),
          ),
        );
        if (mounted) unawaited(_loadSummary());
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.psychology_outlined,
                size: PactaIconSizes.md,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: PactaSpacing.md),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '个人记忆',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: PactaFonts.semibold,
                    ),
                  ),
                  const SizedBox(height: PactaSpacing.xxs),
                  Text(
                    _subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: PactaSpacing.sm),
            if (showEmptyBadge) ...[
              const PactaStatusBadge(
                label: '未建立',
                tone: PactaStatusBadgeTone.neutral,
              ),
              const SizedBox(width: PactaSpacing.xs),
            ],
            Icon(
              Icons.chevron_right,
              size: PactaIconSizes.compact,
              color: colors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// 《个人记忆》主页面：核心摘要 + 主题条目，离线只读、联网 CAS 写入。
///
/// 空态主推一键复制 AI 梳理引导语；有内容态提供摘要编辑页与条目增删改，
/// 顶栏 `ⓘ` 说明云端直存与第三方 AI 数据流向，刷新随时拉取最新版本。
class PersonalMemoryPage extends StatefulWidget {
  const PersonalMemoryPage({
    super.key,
    required this.repository,
    this.accountTimeZoneIdLoader,
    this.writableMemoryGrantLabels,
  });

  final PersonalMemoryRepository? repository;
  final Future<String?> Function()? accountTimeZoneIdLoader;

  /// 已开启「可读写记忆」的生效连接名列表；用于空态联动显示就绪或前置提醒。
  final List<String>? writableMemoryGrantLabels;

  @override
  State<PersonalMemoryPage> createState() => _PersonalMemoryPageState();
}

class _PersonalMemoryPageState extends State<PersonalMemoryPage> {
  final GlobalKey<TooltipState> _infoTooltipKey = GlobalKey<TooltipState>();
  PersonalMemorySnapshot? _snapshot;
  String? _loadError;
  String? _actionMessage;
  bool _loading = true;
  bool _working = false;
  String? _displayTimeZoneId;

  @override
  void initState() {
    super.initState();
    unawaited(_loadTimeZone());
    unawaited(_reload());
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

  Future<void> _reload() async {
    final repository = widget.repository;
    if (repository == null) {
      setState(() {
        _loading = false;
        _loadError = '云端服务尚未配置，个人记忆暂时无法读取。';
      });
      return;
    }
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final snapshot = await repository.load();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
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

  Future<void> _openHistory() async {
    final repository = widget.repository;
    final snapshot = _snapshot;
    if (repository == null || snapshot == null || _working) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PersonalMemoryHistoryPage(
          repository: repository,
          expectedRevision: snapshot.memory.revision,
          accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
        ),
      ),
    );
    if (!mounted) return;
    // 历史里可能发生了回退：返回后以云端最新内容刷新页面与只读缓存。
    unawaited(_reload());
  }

  Future<void> _save({
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  }) async {
    final repository = widget.repository;
    final snapshot = _snapshot;
    if (repository == null || snapshot == null || _working) return;
    setState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      final saved = await repository.save(
        expectedRevision: snapshot.memory.revision,
        coreSummary: coreSummary,
        entries: entries,
      );
      if (!mounted) return;
      setState(() {
        _snapshot = saved;
        _working = false;
        _actionMessage = '个人记忆已保存。';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _working = false;
        _actionMessage = _friendlyError(error);
      });
      rethrow;
    }
  }

  Future<void> _openCoreSummaryEditor() async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => _CoreSummaryEditorPage(
          initialText: snapshot.memory.coreSummary,
          onSave: (text) =>
              _save(coreSummary: text, entries: snapshot.memory.entries),
          onConflictReload: _reload,
        ),
      ),
    );
  }

  Future<void> _openEntryEditor({PersonalMemoryEntry? entry}) async {
    final snapshot = _snapshot;
    if (snapshot == null || _working) return;
    final entries = snapshot.memory.entries;
    if (entry == null && entries.length >= personalMemoryMaxEntries) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _EntryEditorPage(
          initialEntry: entry,
          onSave: (draft) {
            final next = <PersonalMemoryEntry>[];
            var inserted = false;
            for (final existing in entries) {
              if (entry != null && existing.id == entry.id) {
                next.add(draft);
                inserted = true;
              } else {
                next.add(existing);
              }
            }
            if (!inserted) next.add(draft);
            return _save(
              coreSummary: snapshot.memory.coreSummary,
              entries: next,
            );
          },
          onDelete: entry == null ? null : () => _deleteEntry(entry),
          onConflictReload: _reload,
        ),
      ),
    );
    if (!mounted || saved != true) return;
    setState(() {
      _actionMessage ??= '个人记忆已更新。';
    });
  }

  /// 删除确认在条目编辑器内发起，这里负责确认、整批保存与错误处理。
  Future<bool> _deleteEntry(PersonalMemoryEntry entry) async {
    final snapshot = _snapshot;
    if (snapshot == null || _working || entry.id == null) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('删除「${entry.title}」？'),
        content: const Text('删除后该主题条目会从个人记忆移除；最近 15 版历史里仍可找回。'),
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
    if (confirmed != true || !mounted) return false;
    // 保存失败必须把领域错误抛回条目编辑器，由它展示错误并保留草稿；
    // 在主场悄悄吞掉会让删除按钮看起来没反应。
    await _save(
      coreSummary: snapshot.memory.coreSummary,
      entries: [
        for (final existing in snapshot.memory.entries)
          if (existing.id != entry.id) existing,
      ],
    );
    if (mounted) setState(() => _actionMessage = '已删除「${entry.title}」。');
    return true;
  }

  String _friendlyError(Object error) {
    if (error is PersonalMemoryConflict) {
      return '内容已在别处更新，请刷新后重试。';
    }
    if (error is PersonalMemoryOfflineError) {
      return '当前处于离线状态，个人记忆只能查看本机缓存；联网后才能保存。';
    }
    if (error is PersonalMemoryServerError) {
      return '个人记忆服务暂时不可用，请稍后重试；你的内容没有变化。';
    }
    if (error is PersonalMemoryAccessError) {
      final text = personalMemoryAccessErrorText(error);
      if (text != null) return text;
    }
    return formatUserError(error, fallback: '个人记忆操作未完成，请检查网络后重试。');
  }

  /// 两步确认清空：第一步说明影响与 15 版历史可恢复，第二步才是真正的
  /// 危险动作按钮。任一步取消都不会调用服务端。
  Future<void> _showClearAllFlow() async {
    final repository = widget.repository;
    final snapshot = _snapshot;
    if (repository == null || snapshot == null || _working) return;

    final firstConfirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清空全部个人记忆？'),
        content: const Text('会清空核心摘要与所有主题记忆条目。清空后仍可在 15 版历史中恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('personal-memory-clear-all-continue'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('继续'),
          ),
        ],
      ),
    );
    if (firstConfirmed != true || !mounted) return;

    final finalConfirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: const Text('确认清空全部个人记忆'),
          content: const Text('这是最后一次确认。清空会生成一个新版本，内容仍可在「历史版本」中找回；离线时不会执行。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              key: const ValueKey('personal-memory-clear-all-confirm'),
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('确认清空'),
            ),
          ],
        );
      },
    );
    if (finalConfirmed != true || !mounted) return;

    setState(() {
      _working = true;
      _actionMessage = null;
    });
    try {
      final cleared = await repository.clearAll(
        expectedRevision: snapshot.memory.revision,
      );
      if (!mounted) return;
      setState(() {
        _snapshot = cleared;
        _working = false;
        _actionMessage = '已清空个人记忆；可在「历史版本」中恢复。';
      });
    } catch (error) {
      if (!mounted) return;
      if (error is PersonalMemoryConflict) {
        setState(() => _working = false);
        await _reload();
        if (!mounted) return;
        setState(() => _actionMessage = '内容已在别处更新，已刷新最新内容；请再次确认后重试。');
        return;
      }
      setState(() {
        _working = false;
        _actionMessage = _clearAllErrorText(error);
      });
    }
  }

  String _clearAllErrorText(Object error) {
    if (error is PersonalMemoryOfflineError) {
      return '当前处于离线状态，清空个人记忆需要联网；你的内容没有任何变化。';
    }
    if (error is PersonalMemoryServerError) {
      return '个人记忆服务暂时不可用，清空未完成，请稍后重试；你的内容没有任何变化。';
    }
    return _friendlyError(error);
  }

  @override
  Widget build(BuildContext context) {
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

  Future<void> _copyGrillPrompt() async {
    await Clipboard.setData(
      const ClipboardData(text: personalMemoryGrillPrompt),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('已复制引导语')));
  }
}

class _OfflineBadge extends StatelessWidget {
  const _OfflineBadge();

  @override
  Widget build(BuildContext context) => const PactaStatusBadge(
    label: '离线只读',
    icon: Icons.cloud_off_outlined,
    tone: PactaStatusBadgeTone.warning,
  );
}

/// 核心摘要的独立编辑页：字数计数 + 软/硬上限提示，保存失败保留草稿。
class _CoreSummaryEditorPage extends StatefulWidget {
  const _CoreSummaryEditorPage({
    required this.initialText,
    required this.onSave,
    required this.onConflictReload,
  });

  final String initialText;
  final Future<void> Function(String text) onSave;
  final Future<void> Function() onConflictReload;

  @override
  State<_CoreSummaryEditorPage> createState() => _CoreSummaryEditorPageState();
}

class _CoreSummaryEditorPageState extends State<_CoreSummaryEditorPage> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );
  bool _saving = false;
  bool _conflict = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller.text;
    if (text.trim().length > personalMemoryCoreSummaryHardLimit) {
      setState(
        () => _error = '核心摘要不能超过 $personalMemoryCoreSummaryHardLimit 字。',
      );
      return;
    }
    setState(() {
      _saving = true;
      _conflict = false;
      _error = null;
    });
    try {
      await widget.onSave(text);
      if (!mounted) return;
      Navigator.of(context).pop(text);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _conflict = error is PersonalMemoryConflict;
        _error = _saveErrorText(error);
      });
    }
  }

  /// CAS 冲突的唯一正确恢复路径：拉取最新内容并关闭编辑页，绝不覆盖。
  Future<void> _reloadAfterConflict() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onConflictReload();
    } catch (_) {
      // 刷新失败时保留页面与错误提示，用户可再次尝试。
    }
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = PactaSurfaces.of(context);
    final length = _controller.text.trim().length;
    return PactaSurfaces.wrapIfMissing(
      context,
      Scaffold(
        appBar: AppBar(title: const Text('编辑核心摘要')),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              padding: PactaSpacing.pageInsets(context),
              children: [
                TextField(
                  key: const ValueKey('personal-memory-core-summary-field'),
                  controller: _controller,
                  enabled: !_saving,
                  maxLines: null,
                  minLines: 8,
                  maxLength: personalMemoryCoreSummaryHardLimit,
                  onChanged: (_) => setState(() {}),
                  buildCounter:
                      (
                        context, {
                        required currentLength,
                        required maxLength,
                        required isFocused,
                      }) {
                        final trimmed = _controller.text.trim().length;
                        final color =
                            trimmed > personalMemoryCoreSummaryHardLimit
                            ? colors.error
                            : trimmed > personalMemoryCoreSummaryWarnLimit
                            ? colors.tertiary
                            : trimmed > personalMemoryCoreSummarySoftLimit
                            ? colors.primary
                            : colors.onSurfaceVariant;
                        return Text(
                          '$trimmed / $personalMemoryCoreSummaryHardLimit',
                          key: const ValueKey(
                            'personal-memory-core-summary-count',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: color,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        );
                      },
                  decoration: pactaCardInputDecoration(
                    context,
                    hintText: '用简短的长期事实描述你的背景，例如作息、精力节律与必须避开的约束。',
                    alignLabelWithHint: true,
                    enabled: !_saving,
                  ),
                ),
                const SizedBox(height: PactaSpacing.md),
                NationalFocusInfoCallout(
                  message: length > personalMemoryCoreSummaryWarnLimit
                      ? '已超过 $personalMemoryCoreSummaryWarnLimit 字：摘要过长会稀释 AI 的注意力，'
                            '建议压缩为高杠杆的长期事实，其余细节拆成主题条目。'
                      : '建议控制在 $personalMemoryCoreSummarySoftLimit 字以内；'
                            '超过 $personalMemoryCoreSummaryWarnLimit 字会提醒压缩，'
                            '硬上限 $personalMemoryCoreSummaryHardLimit 字。',
                ),
                if (_error != null) ...[
                  const SizedBox(height: PactaSpacing.md),
                  NationalFocusInlineError(_error!),
                  if (_conflict) ...[
                    const SizedBox(height: PactaSpacing.sm),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        key: const ValueKey('personal-memory-reload'),
                        onPressed: _saving ? null : _reloadAfterConflict,
                        icon: const Icon(
                          Icons.refresh,
                          size: PactaIconSizes.sm,
                        ),
                        label: const Text('刷新最新内容'),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: surfaces.actionBar,
            border: Border(top: BorderSide(color: surfaces.hairline)),
          ),
          child: SafeArea(
            top: false,
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: PactaSpacing.pageInsets(
                    context,
                    top: PactaSpacing.md,
                    bottom: PactaSpacing.md,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      key: const ValueKey('personal-memory-save'),
                      onPressed: _saving ? null : _save,
                      icon: const Icon(
                        Icons.save_outlined,
                        size: PactaIconSizes.sm,
                      ),
                      label: Text(_saving ? '保存中' : '保存摘要'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _saveErrorText(Object error) {
  if (error is PersonalMemoryConflict) {
    return '内容已在别处更新，请刷新后重试。';
  }
  if (error is PersonalMemoryOfflineError) {
    return '当前处于离线状态，联网后才能保存；你的编辑内容仍保留在表单里。';
  }
  if (error is PersonalMemoryServerError) {
    return '个人记忆服务暂时不可用，保存未完成，请稍后重试；你的编辑内容仍保留在表单里。';
  }
  if (error is PersonalMemoryAccessError) {
    final text = personalMemoryAccessErrorText(error);
    if (text != null) return text;
  }
  return formatUserError(error, fallback: '保存未完成，请检查网络后重试。');
}

String _deleteErrorText(Object error) {
  if (error is PersonalMemoryConflict) {
    return '内容已在别处更新，请刷新后重试。';
  }
  if (error is PersonalMemoryOfflineError) {
    return '当前处于离线状态，删除条目需要联网；你的内容没有任何变化。';
  }
  if (error is PersonalMemoryServerError) {
    return '个人记忆服务暂时不可用，删除未完成，请稍后重试；你的内容没有任何变化。';
  }
  if (error is PersonalMemoryAccessError) {
    final text = personalMemoryAccessErrorText(error);
    if (text != null) return text;
  }
  return formatUserError(error, fallback: '删除未完成，请检查网络后重试。');
}

/// 主题条目的新建 / 编辑页：标题、`kind` 选择、阅读触发场景与正文。
class _EntryEditorPage extends StatefulWidget {
  const _EntryEditorPage({
    required this.onSave,
    required this.onConflictReload,
    this.initialEntry,
    this.onDelete,
  });

  final PersonalMemoryEntry? initialEntry;

  /// 成功时返回 null 表示已由调用方处理；抛错表示保存失败。
  final Future<void> Function(PersonalMemoryEntry draft) onSave;

  /// 删除确认与整批保存由调用方完成；抛错表示删除失败。
  final Future<bool> Function()? onDelete;

  /// CAS 冲突后刷新主页面内容。
  final Future<void> Function() onConflictReload;

  @override
  State<_EntryEditorPage> createState() => _EntryEditorPageState();
}

class _EntryEditorPageState extends State<_EntryEditorPage> {
  late final _titleController = TextEditingController(
    text: widget.initialEntry?.title ?? '',
  );
  late final _whenController = TextEditingController(
    text: widget.initialEntry?.whenToRead ?? '',
  );
  late final _contentController = TextEditingController(
    text: widget.initialEntry?.content ?? '',
  );
  late PersonalMemoryKind _kind =
      widget.initialEntry?.kind ?? PersonalMemoryKind.pattern;
  bool _saving = false;
  bool _conflict = false;
  String? _error;

  @override
  void dispose() {
    _titleController.dispose();
    _whenController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  PersonalMemoryEntry get _draft => PersonalMemoryEntry(
    id: widget.initialEntry?.id,
    title: _titleController.text.trim(),
    kind: _kind,
    whenToRead: _whenController.text.trim(),
    content: _contentController.text.trim(),
  );

  Future<void> _save() async {
    final draft = _draft;
    final validation = draft.validate();
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() {
      _saving = true;
      _conflict = false;
      _error = null;
    });
    try {
      await widget.onSave(draft);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _conflict = error is PersonalMemoryConflict;
        _error = _saveErrorText(error);
      });
    }
  }

  Future<void> _reloadAfterConflict() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onConflictReload();
    } catch (_) {
      // 刷新失败时保留页面与错误提示，用户可再次尝试。
    }
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final entry = widget.initialEntry;
    final onDelete = widget.onDelete;
    if (entry == null || entry.id == null || onDelete == null || _saving) {
      return;
    }
    setState(() {
      _saving = true;
      _conflict = false;
      _error = null;
    });
    try {
      final deleted = await onDelete();
      if (!mounted) return;
      if (deleted) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() => _saving = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _conflict = error is PersonalMemoryConflict;
        _error = _deleteErrorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = PactaSurfaces.of(context);
    final editing = widget.initialEntry != null;
    return PactaSurfaces.wrapIfMissing(
      context,
      Scaffold(
        appBar: AppBar(
          title: Text(editing ? '编辑记忆条目' : '新建记忆条目'),
          actions: [
            if (editing && widget.onDelete != null)
              IconButton(
                key: const ValueKey('personal-memory-entry-delete'),
                onPressed: _saving ? null : _delete,
                tooltip: '删除此条目',
                icon: Icon(
                  Icons.delete_outline,
                  size: PactaIconSizes.md,
                  color: colors.error,
                ),
              ),
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              key: const ValueKey('personal-memory-entry-editor'),
              padding: PactaSpacing.pageInsets(context),
              children: [
                TextField(
                  key: const ValueKey('personal-memory-entry-title'),
                  controller: _titleController,
                  enabled: !_saving,
                  maxLength: personalMemoryEntryTitleMaxLength,
                  decoration: pactaCardInputDecoration(
                    context,
                    labelText: '标题',
                    hintText: '例如：低能量日',
                    enabled: !_saving,
                  ),
                ),
                const SizedBox(height: PactaSpacing.md),
                Text('类型', style: theme.textTheme.labelLarge),
                const SizedBox(height: PactaSpacing.xs),
                SegmentedButton<PersonalMemoryKind>(
                  segments: [
                    for (final kind in PersonalMemoryKind.values)
                      ButtonSegment<PersonalMemoryKind>(
                        value: kind,
                        label: Text(kind.label),
                      ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: _saving
                      ? null
                      : (selection) => setState(() => _kind = selection.first),
                ),
                const SizedBox(height: PactaSpacing.md),
                TextField(
                  key: const ValueKey('personal-memory-entry-when'),
                  controller: _whenController,
                  enabled: !_saving,
                  maxLength: personalMemoryWhenToReadMaxLength,
                  decoration: pactaCardInputDecoration(
                    context,
                    labelText: '何时读取',
                    hintText: '例如：为低谷日排计划时',
                    enabled: !_saving,
                  ),
                ),
                const SizedBox(height: PactaSpacing.md),
                TextField(
                  key: const ValueKey('personal-memory-entry-content'),
                  controller: _contentController,
                  enabled: !_saving,
                  maxLines: null,
                  minLines: 6,
                  maxLength: personalMemoryEntryContentMaxLength,
                  decoration: pactaCardInputDecoration(
                    context,
                    labelText: '正文',
                    hintText: '写清这一条对 AI 的具体约束或可操作事实。',
                    alignLabelWithHint: true,
                    enabled: !_saving,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: PactaSpacing.md),
                  NationalFocusInlineError(_error!),
                  if (_conflict) ...[
                    const SizedBox(height: PactaSpacing.sm),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        key: const ValueKey('personal-memory-reload'),
                        onPressed: _saving ? null : _reloadAfterConflict,
                        icon: const Icon(
                          Icons.refresh,
                          size: PactaIconSizes.sm,
                        ),
                        label: const Text('刷新最新内容'),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: surfaces.actionBar,
            border: Border(top: BorderSide(color: surfaces.hairline)),
          ),
          child: SafeArea(
            top: false,
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: PactaSpacing.pageInsets(
                    context,
                    top: PactaSpacing.md,
                    bottom: PactaSpacing.md,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      key: const ValueKey('personal-memory-entry-save'),
                      onPressed: _saving ? null : _save,
                      icon: const Icon(
                        Icons.save_outlined,
                        size: PactaIconSizes.sm,
                      ),
                      label: Text(_saving ? '保存中' : '保存条目'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
