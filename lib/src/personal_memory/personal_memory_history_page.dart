import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_callouts.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_refresh_shortcuts.dart';
import 'personal_memory_error_text.dart';
import 'personal_memory_repository.dart';

part 'personal_memory_history_preview_part.dart';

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
        body: PactaRefreshShortcuts(
          onRefresh: () => _loadHistory(),
          child: RefreshIndicator(
            onRefresh: () => _loadHistory(),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: ListView(
                  key: const ValueKey('personal-memory-history-page'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: PactaSpacing.pageInsets(context),
                  children: [
                    if (_actionMessage != null) ...[
                      PactaInfoCallout(message: _actionMessage!),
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
                              onTap: _loading
                                  ? null
                                  : () => _openPreview(version),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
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
          PactaInlineError(_error!),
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
