import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import '../ui/pacta_grouped_list.dart';
import 'effective_duration_text.dart';
import 'focus_chain_overview.dart';
import 'focus_models.dart';
import 'focus_statistics.dart';

/// 专注链首屏底部的双行入口：专注历史与「下必为例」共用同一张分段卡片。
class FocusChainBottomEntries extends StatelessWidget {
  const FocusChainBottomEntries({
    super.key,
    required this.sessions,
    required this.precedentRulesFuture,
    required this.onOpenHistory,
    required this.onOpenPrecedentRules,
  });

  final List<FocusSession> sessions;
  final Future<List<PrecedentRule>> precedentRulesFuture;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenPrecedentRules;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final stats = focusStatisticsByMode(sessions);
    final recordCount = stats.values.fold<int>(
      0,
      (sum, item) => sum + item.acceptedSessionCount,
    );
    final totalSeconds = stats.values.fold<int>(
      0,
      (sum, item) => sum + item.totalDurationSeconds,
    );
    final historySubtitle = recordCount == 0
        ? '完成专注或预约后在此回看'
        : '$recordCount 条记录，累计 ${formatEffectiveDuration(totalSeconds)}';
    return PactaGroupedList(
      key: const ValueKey('focus-chain-bottom-entries'),
      children: [
        ListTile(
          key: const ValueKey('focus-history-entry'),
          dense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: PactaSpacing.lg,
          ),
          horizontalTitleGap: PactaSpacing.md,
          minLeadingWidth: 32,
          leading: focusChainIconWell(
            context,
            Icons.history,
            emphasised: false,
          ),
          title: const Text('专注历史'),
          subtitle: Text(
            historySubtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Icon(
            Icons.chevron_right,
            size: PactaIconSizes.compact,
            color: colors.onSurfaceVariant,
          ),
          onTap: onOpenHistory,
        ),
        FutureBuilder<List<PrecedentRule>>(
          future: precedentRulesFuture,
          builder: (context, snapshot) {
            final count = snapshot.data?.length;
            final loading = !snapshot.hasError && count == null;
            final subtitle = snapshot.hasError
                ? '读取失败，进入管理后可重试'
                : count == null
                ? '读取中…'
                : '$count 条持续许可';
            // 与信号卡同一套分组语法：行首同样使用 32dp 圆底图标井，
            // 图标井右缘与文字左缘和上方信号行动作列完全齐平。
            return KeyedSubtree(
              key: const ValueKey('focus-allowance-entry'),
              child: ListTile(
                key: const ValueKey('focus-allowance-manage'),
                dense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: PactaSpacing.lg,
                ),
                horizontalTitleGap: PactaSpacing.md,
                minLeadingWidth: 32,
                leading: focusChainIconWell(
                  context,
                  Icons.rule_outlined,
                  emphasised: false,
                ),
                title: const Text('下必为例'),
                subtitle: loading
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PactaInlineLoadingIndicator(),
                          SizedBox(width: PactaSpacing.xs),
                          Flexible(
                            child: Text(
                              '读取中…',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (snapshot.hasError) ...[
                      const PactaStatusBadge(
                        label: '读取失败',
                        tone: PactaStatusBadgeTone.error,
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
                onTap: onOpenPrecedentRules,
              ),
            );
          },
        ),
      ],
    );
  }
}
