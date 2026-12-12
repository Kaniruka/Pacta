import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_callouts.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_form_controls.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_refresh_shortcuts.dart';
import 'personal_memory_error_text.dart';
import 'personal_memory_history_page.dart';
import 'personal_memory_repository.dart';

part 'personal_memory_entries_part.dart';

/// 空态主引导语：复制后直接粘贴给已授权「可读写记忆」的 AI，启动 `grill-me`
/// 深度梳理访谈；不含给人看的前置操作提示。
part 'personal_memory_page_actions_part.dart';
part 'personal_memory_page_view_part.dart';
part 'personal_memory_summary_part.dart';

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

  void updateState(void Function() mutate) => setState(mutate);

  @override
  Widget build(BuildContext context) => buildPage(context);
}
