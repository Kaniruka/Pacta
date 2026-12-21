import 'package:flutter/material.dart';

import '../focus/effective_duration_text.dart';
import '../focus/focus_chain_history.dart';
import '../focus/focus_models.dart';
import '../national_focus/national_focus_models.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_expressive_loading_indicator.dart';

/// 数据页顶部 KPI 摘要：本月有效专注、国策点亮/内化、链连击。
///
/// 只读投影：专注时长沿用已结算会话的有效区间口径，国策计数沿用树中点亮
/// 与内化阈值，链连击由已结算记录回放得出。读取失败显示“暂时无法读取”，
/// 绝不用 0 冒充真实数据。
class DataKpiSection extends StatelessWidget {
  const DataKpiSection({
    super.key,
    required this.monthly,
    required this.monthlyLoading,
    required this.monthlyFailed,
    required this.cards,
    required this.cardsLoading,
    required this.cardsFailed,
    required this.sessions,
    required this.sessionsLoading,
    required this.sessionsFailed,
    this.appointmentRecord,
    this.onOpenFocusHistory,
    this.onOpenNationalFocusStats,
    this.onRetry,
  });

  /// 当前自然月的有效专注投影；为 null 表示尚未读取成功。
  final FocusMonthMetrics? monthly;
  final bool monthlyLoading;
  final bool monthlyFailed;

  /// 树内 + 卡片库的非删除卡片；为 null 表示尚未读取成功。
  final List<NationalFocusCard>? cards;
  final bool cardsLoading;
  final bool cardsFailed;

  /// 已结算专注记录；用于 7/30 天趋势与链连击。
  final List<FocusSession>? sessions;
  final bool sessionsLoading;
  final bool sessionsFailed;
  final AppointmentChainRecord? appointmentRecord;

  final VoidCallback? onOpenFocusHistory;
  final VoidCallback? onOpenNationalFocusStats;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final lit = _litCardCount;
    final internalized = _internalizedCardCount;
    final history = sessions == null
        ? null
        : buildFocusChainHistory(sessions: sessions!);
    final elite = history?.timelineFor(FocusChainType.elite);
    final regular = history?.timelineFor(FocusChainType.regular);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 720 ? 3 : 2;
        const gap = PactaSpacing.md;
        final cardWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;
        final cardsWidgets = <Widget>[
          _KpiCard(
            key: const ValueKey('data-kpi-focus'),
            label: '本月有效专注',
            loading: monthlyLoading && !monthlyFailed,
            onTap: monthlyFailed ? onRetry : onOpenFocusHistory,
            value: _focusValue,
            valueColor: Theme.of(context).colorScheme.primary,
            sub: _focusSub,
          ),
          _KpiCard(
            key: const ValueKey('data-kpi-national'),
            label: '当前点亮国策',
            loading: cardsLoading && !cardsFailed,
            onTap: cardsFailed ? onRetry : onOpenNationalFocusStats,
            value: _nationalValue(lit),
            valueColor: PactaStatusColors.of(context).onSuccessContainer,
            sub: _nationalSub(internalized),
          ),
          _KpiCard(
            key: const ValueKey('data-kpi-streak'),
            label: '链连击',
            loading: sessionsLoading && !sessionsFailed,
            onTap: sessionsFailed ? onRetry : onOpenFocusHistory,
            value: _streakValue(elite),
            valueColor: Theme.of(context).colorScheme.onSurface,
            sub: _streakSub(elite, regular),
          ),
        ];
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var index = 0; index < cardsWidgets.length; index++)
              SizedBox(
                width: columns == 2 && index == cardsWidgets.length - 1
                    ? constraints.maxWidth
                    : cardWidth,
                child: cardsWidgets[index],
              ),
          ],
        );
      },
    );
  }

  int get _litCardCount {
    final all = cards;
    if (all == null) return 0;
    return all
        .where(
          (card) =>
              !card.isDeleted &&
              card.isInTree &&
              card.state == NationalFocusCardState.lit,
        )
        .length;
  }

  int get _internalizedCardCount {
    final all = cards;
    if (all == null) return 0;
    return all.where((card) => !card.isDeleted && card.isInternalized).length;
  }

  String get _focusValue {
    if (monthlyFailed) return '暂时无法读取';
    final metrics = monthly;
    if (metrics == null) return '暂时无法读取';
    return formatEffectiveDuration(metrics.totalActiveSeconds);
  }

  String get _focusSub {
    if (monthlyFailed) return '点击重试';
    final metrics = monthly;
    if (metrics == null) return '稍后重试';
    final averageSeconds = metrics.activeDayCount == 0
        ? 0
        : metrics.totalActiveSeconds ~/ metrics.activeDayCount;
    return '日均 ${formatEffectiveDuration(averageSeconds)}';
  }

  String _nationalValue(int lit) {
    if (cardsFailed) return '暂时无法读取';
    if (cards == null) return '暂时无法读取';
    return '$lit 张';
  }

  String _nationalSub(int internalized) {
    if (cardsFailed) return '点击重试';
    if (cards == null) return '稍后重试';
    return '已内化 $internalized 张';
  }

  String _streakValue(FocusChainTimeline? elite) {
    if (sessionsFailed) return '暂时无法读取';
    if (sessions == null) return '暂时无法读取';
    return '精锐 #${elite?.currentStreak ?? 0}';
  }

  String _streakSub(FocusChainTimeline? elite, FocusChainTimeline? regular) {
    if (sessionsFailed) return '点击重试';
    if (sessions == null) return '稍后重试';
    final appointmentStreak = appointmentRecord?.currentConsecutive ?? 0;
    return '普通 #${regular?.currentStreak ?? 0}，预约 #$appointmentStreak';
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    super.key,
    required this.label,
    required this.loading,
    required this.value,
    required this.sub,
    required this.valueColor,
    this.onTap,
  });

  final String label;
  final bool loading;
  final String value;
  final String sub;
  final Color valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final surfaces = PactaSurfaces.of(context);
    final radius = BorderRadius.circular(PactaSpacing.cardRadius);
    final content = Padding(
      padding: PactaSpacing.cardInsetsCompact,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.chevron_right,
                  size: PactaIconSizes.compact,
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
          const SizedBox(height: PactaSpacing.xxs),
          if (loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: PactaSpacing.xs),
              child: Center(
                child: PactaExpressiveLoadingIndicator(
                  size: 32,
                  semanticsLabel: '加载中',
                ),
              ),
            )
          else ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                softWrap: false,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: valueColor,
                  fontWeight: PactaFonts.semibold,
                ),
              ),
            ),
            const SizedBox(height: PactaSpacing.xxs),
            Text(
              sub,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
    return Material(
      color: surfaces.card,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, borderRadius: radius, child: content),
    );
  }
}
