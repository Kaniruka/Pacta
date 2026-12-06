import 'dart:async';

import 'package:flutter/material.dart';

import '../national_focus/national_focus_shared_widgets.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';
import 'personal_memory_error_text.dart';
import 'personal_memory_repository.dart';

/// 《个人记忆》最近 15 份历史版本：列表、只读预览与非破坏性回退。
///
/// 历史只保存在云端（不进本机只读缓存），读取、预览与回退都必须联网；
/// 回退会把选定版本写成新的 revision，当前内容与其他历史不会被删除。
class PersonalMemoryHistoryPage extends StatefulWidget {
  const PersonalMemoryHistoryPage({
    super.key,
    required this.repository,
    required this.expectedRevision,
    this.accountTimeZoneIdLoader,
  });

  final PersonalMemoryRepository repository;

  /// 打开历史页时调用方看到的当前 revision；回退以它做 CAS 基线。
  final int expectedRevision;

  final Future<String?> Function()? accountTimeZoneIdLoader;

  @override
  State<PersonalMemoryHistoryPage> createState() =>
      _PersonalMemoryHistoryPageState();
}

class _PersonalMemoryHistoryPageState extends State<PersonalMemoryHistoryPage> {
  final GlobalKey<TooltipState> _infoTooltipKey = GlobalKey<TooltipState>();
  List<PersonalMemoryHistorySummary> _versions = const [];
  late int _expectedRevision = widget.expectedRevision;
  String? _error;
  String? _actionMessage;
  String? _displayTimeZoneId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadTimeZone());
    unawaited(_loadHistory());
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

  Future<void> _loadHistory({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final versions = await widget.repository.listHistory(
        limit: personalMemoryHistoryLimit,
      );
      if (!mounted) return;
      setState(() {
        _versions = versions.take(personalMemoryHistoryLimit).toList();
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _historyErrorText(error);
      });
    }
  }

  String _historyErrorText(Object error) {
    if (error is PersonalMemoryOfflineError) {
      return '当前处于离线状态，历史版本需要联网查看；你的个人记忆内容没有变化。';
    }
    if (error is PersonalMemoryServerError) {
      return '个人记忆服务暂时不可用，历史版本读取失败，请稍后重试；你的个人记忆内容没有变化。';
    }
    if (error is PersonalMemoryAccessError) {
      final text = personalMemoryAccessErrorText(
        error,
        accountText: '当前账号状态不允许查看个人记忆历史，请重新登录后重试。',
      );
      if (text != null) return text;
    }
    return formatUserError(error, fallback: '历史版本读取失败，请检查网络后重试。');
  }

  Future<void> _openPreview(PersonalMemoryHistorySummary version) async {
    if (_loading) return;
    final result = await Navigator.of(context).push<PersonalMemorySnapshot>(
      MaterialPageRoute<PersonalMemorySnapshot>(
        builder: (_) => PersonalMemoryHistoryPreviewPage(
          repository: widget.repository,
          revision: version.revision,
          expectedRevision: _expectedRevision,
          accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
          onExpectedRevisionChanged: (revision) => _expectedRevision = revision,
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _expectedRevision = result.memory.revision;
      _actionMessage = '已回退到版本 ${version.revision} 并生成新版本；历史仍可继续回退。';
    });
    await _loadHistory(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PactaSurfaces.wrapIfMissing(
      context,
      Scaffold(
        appBar: AppBar(
          title: const Text('历史版本'),
          actions: [
            IconButton(
              key: const ValueKey('personal-memory-history-refresh'),
              onPressed: _loading ? null : () => _loadHistory(),
              tooltip: '刷新历史版本',
              icon: const Icon(Icons.refresh, size: PactaIconSizes.md),
            ),
            Tooltip(
              key: _infoTooltipKey,
              message:
                  '每次实质保存、回退或清空都会保留一份完整历史，最多 15 版；'
                  '回退会把旧版本写成新的版本号，不会删除当前内容与历史。',
              child: IconButton(
                key: const ValueKey('personal-memory-history-info'),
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
              key: const ValueKey('personal-memory-history-page'),
              padding: PactaSpacing.pageInsets(context),
              children: [
                if (_actionMessage != null) ...[
                  NationalFocusInfoCallout(message: _actionMessage!),
                  const SizedBox(height: PactaSpacing.md),
                ],
                if (_loading)
                  _buildLoading(context)
                else if (_error != null)
                  _buildError(context)
                else if (_versions.isEmpty)
                  _buildEmpty(context)
                else ...[
                  PactaSectionHeader(
                    title: '版本记录',
                    trailing: Text(
                      '${_versions.length} / $personalMemoryHistoryLimit',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  PactaGroupedList(
                    key: const ValueKey('personal-memory-history-list'),
                    children: [
                      for (final version in _versions)
                        _HistoryVersionTile(
                          version: version,
                          timeZoneId: _displayTimeZoneId,
                          onTap: _loading ? null : () => _openPreview(version),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoading(BuildContext context) => Card(
    child: Padding(
      padding: PactaSpacing.cardInsets,
      child: Row(
        children: [
          const SizedBox(
            width: PactaIconSizes.compact,
            height: PactaIconSizes.compact,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: PactaSpacing.md),
          Text('正在读取历史版本…', style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    ),
  );

  Widget _buildError(BuildContext context) => Card(
    child: Padding(
      padding: PactaSpacing.cardInsets,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NationalFocusInlineError(_error!),
          const SizedBox(height: PactaSpacing.md),
          OutlinedButton.icon(
            key: const ValueKey('personal-memory-history-retry'),
            onPressed: _loading ? null : () => _loadHistory(),
            icon: const Icon(Icons.refresh, size: PactaIconSizes.sm),
            label: const Text('重试'),
          ),
        ],
      ),
    ),
  );

  Widget _buildEmpty(BuildContext context) => Card(
    child: Padding(
      padding: PactaSpacing.cardInsets,
      child: Text(
        '还没有历史版本；保存、回退或清空个人记忆后会生成版本记录。',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    ),
  );
}

class _HistoryVersionTile extends StatelessWidget {
  const _HistoryVersionTile({
    required this.version,
    required this.onTap,
    this.timeZoneId,
  });

  final PersonalMemoryHistorySummary version;
  final VoidCallback? onTap;
  final String? timeZoneId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final createdAt = version.createdAt;
    return InkWell(
      key: ValueKey('personal-memory-history-version-${version.revision}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PactaSpacing.lg,
          vertical: PactaSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '版本 ${version.revision}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: PactaFonts.semibold,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      PactaStatusBadge(
                        label: version.sourceLabel,
                        tone: version.source == 'mcp'
                            ? PactaStatusBadgeTone.primary
                            : PactaStatusBadgeTone.neutral,
                      ),
                      PactaStatusBadge(label: '${version.entryCount} 条'),
                    ],
                  ),
                  if (version.changeSummary.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      version.changeSummary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (createdAt != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '写入于 ${formatPactaDateTimeInZone(createdAt, timeZoneId: timeZoneId)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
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

/// 单个历史版本的只读预览：核心摘要 + 全部条目，底部可二次确认回退。
class PersonalMemoryHistoryPreviewPage extends StatefulWidget {
  const PersonalMemoryHistoryPreviewPage({
    super.key,
    required this.repository,
    required this.revision,
    required this.expectedRevision,
    this.accountTimeZoneIdLoader,
    this.onExpectedRevisionChanged,
  });

  final PersonalMemoryRepository repository;
  final int revision;
  final int expectedRevision;
  final Future<String?> Function()? accountTimeZoneIdLoader;

  /// 冲突后刷新出的新 revision 回传给历史列表，避免下一次预览继续用旧基线。
  final ValueChanged<int>? onExpectedRevisionChanged;

  @override
  State<PersonalMemoryHistoryPreviewPage> createState() =>
      _PersonalMemoryHistoryPreviewPageState();
}

class _PersonalMemoryHistoryPreviewPageState
    extends State<PersonalMemoryHistoryPreviewPage> {
  PersonalMemoryHistoryVersion? _version;
  late int _expectedRevision = widget.expectedRevision;
  String? _loadError;
  String? _actionMessage;
  String? _displayTimeZoneId;
  bool _loading = true;
  bool _working = false;
  bool _conflict = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadTimeZone());
    unawaited(_loadVersion());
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

  Future<void> _loadVersion() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final version = await widget.repository.loadHistoryVersion(
        widget.revision,
      );
      if (!mounted) return;
      setState(() {
        _version = version;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = _previewLoadErrorText(error);
      });
    }
  }

  String _previewLoadErrorText(Object error) {
    if (error is PersonalMemoryOfflineError) {
      return '当前处于离线状态，历史版本需要联网查看。';
    }
    if (error is PersonalMemoryServerError) {
      return '个人记忆服务暂时不可用，版本内容读取失败，请稍后重试。';
    }
    if (error is PersonalMemoryAccessError) {
      final text = personalMemoryAccessErrorText(
        error,
        accountText: '当前账号状态不允许查看个人记忆历史，请重新登录后重试。',
        invalidArgumentText: '该版本已不在最近 15 版历史中，请返回刷新列表后重试。',
      );
      if (text != null) return text;
    }
    return formatUserError(error, fallback: '历史版本读取失败，请检查网络后重试。');
  }

  Future<void> _confirmAndRollback() async {
    final version = _version;
    if (version == null || _working) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('回退到版本 ${widget.revision}？'),
        content: const Text(
          '将把该版本的摘要与条目写回，并生成一个新的版本号；'
          '不会删除当前内容与其他历史版本。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('personal-memory-history-rollback-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认回退'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _rollback();
  }

  Future<void> _rollback() async {
    setState(() {
      _working = true;
      _conflict = false;
      _actionMessage = null;
    });
    try {
      final snapshot = await widget.repository.rollback(
        revision: widget.revision,
        expectedRevision: _expectedRevision,
      );
      if (!mounted) return;
      Navigator.of(context).pop(snapshot);
    } catch (error) {
      if (!mounted) return;
      if (error is PersonalMemoryConflict) {
        setState(() {
          _working = false;
          _conflict = true;
          _actionMessage = '内容已在别处更新，请刷新后重试。';
        });
        return;
      }
      setState(() {
        _working = false;
        _actionMessage = _rollbackErrorText(error);
      });
    }
  }

  /// 冲突的唯一恢复路径：拉取最新 revision 后由用户再次确认回退。
  Future<void> _refreshAfterConflict() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final snapshot = await widget.repository.load();
      if (!mounted) return;
      if (snapshot.isCached) {
        setState(() {
          _working = false;
          _actionMessage = '当前处于离线状态，无法确认最新版本；联网后再试。';
        });
        return;
      }
      _expectedRevision = snapshot.memory.revision;
      widget.onExpectedRevisionChanged?.call(_expectedRevision);
      setState(() {
        _working = false;
        _conflict = false;
        _actionMessage = '已刷新最新内容，请再次确认后回退。';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _working = false;
        _actionMessage = _previewLoadErrorText(error);
      });
    }
  }

  String _rollbackErrorText(Object error) {
    if (error is PersonalMemoryOfflineError) {
      return '当前处于离线状态，回退需要联网；你的个人记忆内容没有变化。';
    }
    if (error is PersonalMemoryServerError) {
      return '个人记忆服务暂时不可用，回退未完成，请稍后重试；你的个人记忆内容没有变化。';
    }
    if (error is PersonalMemoryAccessError) {
      final text = personalMemoryAccessErrorText(
        error,
        invalidArgumentText: '该版本已不在最近 15 版历史中，请返回刷新列表后重试。',
      );
      if (text != null) return text;
    }
    return formatUserError(error, fallback: '回退未完成，请检查网络后重试。');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = PactaSurfaces.of(context);
    final version = _version;
    final canRollback =
        version != null && !_loading && _loadError == null && !_working;
    return PactaSurfaces.wrapIfMissing(
      context,
      Scaffold(
        appBar: AppBar(title: Text('版本 ${widget.revision}')),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              key: const ValueKey('personal-memory-history-preview'),
              padding: PactaSpacing.pageInsets(context),
              children: [
                if (_loading)
                  _buildLoading(context)
                else if (_loadError != null)
                  _buildLoadError(context)
                else if (version != null) ...[
                  if (_actionMessage != null) ...[
                    NationalFocusInfoCallout(message: _actionMessage!),
                    const SizedBox(height: PactaSpacing.md),
                    if (_conflict)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          key: const ValueKey(
                            'personal-memory-history-conflict-refresh',
                          ),
                          onPressed: _working ? null : _refreshAfterConflict,
                          icon: const Icon(
                            Icons.refresh,
                            size: PactaIconSizes.sm,
                          ),
                          label: const Text('刷新最新内容'),
                        ),
                      ),
                    const SizedBox(height: PactaSpacing.md),
                  ],
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PactaStatusBadge(
                        label: version.sourceLabel,
                        tone: version.source == 'mcp'
                            ? PactaStatusBadgeTone.primary
                            : PactaStatusBadgeTone.neutral,
                      ),
                      if (version.createdAt != null)
                        Text(
                          '写入于 ${formatPactaDateTimeInZone(version.createdAt!, timeZoneId: _displayTimeZoneId)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: PactaSpacing.sm),
                  NationalFocusInfoCallout(
                    message: '回退会把此版本写回为新的个人记忆版本，不会删除当前内容与历史。',
                  ),
                  const SizedBox(height: PactaSpacing.md),
                  Card(
                    key: const ValueKey(
                      'personal-memory-history-preview-summary',
                    ),
                    child: Padding(
                      padding: PactaSpacing.cardInsets,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '核心摘要',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.primary,
                              fontWeight: PactaFonts.medium,
                            ),
                          ),
                          const SizedBox(height: PactaSpacing.sm),
                          Text(
                            version.memory.coreSummary.trim().isEmpty
                                ? '该版本没有核心摘要'
                                : version.memory.coreSummary,
                            style: theme.textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                  PactaSectionHeader(
                    title: '主题记忆',
                    trailing: Text(
                      '${version.memory.entries.length} 条',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  PactaGroupedList(
                    children: [
                      for (final entry in version.memory.entries)
                        _PreviewEntryRow(
                          entry: entry,
                          key: ValueKey(
                            'personal-memory-history-entry-${entry.id ?? entry.title}',
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        bottomNavigationBar: canRollback
            ? DecoratedBox(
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
                            key: const ValueKey(
                              'personal-memory-history-rollback',
                            ),
                            onPressed: _working ? null : _confirmAndRollback,
                            icon: const Icon(
                              Icons.restore_outlined,
                              size: PactaIconSizes.sm,
                            ),
                            label: const Text('回退到此版本'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildLoading(BuildContext context) => Card(
    child: Padding(
      padding: PactaSpacing.cardInsets,
      child: Row(
        children: [
          const SizedBox(
            width: PactaIconSizes.compact,
            height: PactaIconSizes.compact,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: PactaSpacing.md),
          Text('正在读取版本内容…', style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    ),
  );

  Widget _buildLoadError(BuildContext context) => Card(
    child: Padding(
      padding: PactaSpacing.cardInsets,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NationalFocusInlineError(_loadError!),
          const SizedBox(height: PactaSpacing.md),
          OutlinedButton.icon(
            key: const ValueKey('personal-memory-history-preview-retry'),
            onPressed: _working ? null : _loadVersion,
            icon: const Icon(Icons.refresh, size: PactaIconSizes.sm),
            label: const Text('重试'),
          ),
        ],
      ),
    ),
  );
}

class _PreviewEntryRow extends StatelessWidget {
  const _PreviewEntryRow({super.key, required this.entry});

  final PersonalMemoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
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
          const SizedBox(height: PactaSpacing.sm),
          Text(entry.content, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
