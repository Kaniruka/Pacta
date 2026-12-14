import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as timezone;

import '../focus/focus_metrics_projection.dart';
import '../focus/focus_models.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_motion.dart';
import '../theme/pacta_spacing.dart';
import '../time/account_time_zone.dart';
import '../time/pacta_time_zones.dart';

/// 一根趋势柱：一天的有效专注秒数与它在账号时区里的日期。
class DataTrendBar {
  const DataTrendBar({required this.date, required this.seconds});

  final DateTime date;
  final int seconds;
}

/// 由已结算专注记录投影出最近 [days] 天（含今天）的每日有效专注。
///
/// 与热力图、看板共用同一套有效区间口径：暂停、待核对与被排除的区间都不
/// 计入；账号时区与设备时区无关。
List<DataTrendBar> computeDataTrendBars({
  required Iterable<FocusSession> sessions,
  required String timeZoneId,
  required DateTime nowUtc,
  required int days,
}) {
  final zoneId = PactaTimeZones.contains(timeZoneId) ? timeZoneId : 'Etc/UTC';
  final location = PactaTimeZones.location(zoneId);
  final secondsByDay = <String, int>{};
  for (final session in sessions) {
    if (!contributesToFocusProjection(session)) continue;
    for (final interval in effectiveIntervalsForProjection(session)) {
      addIntervalByCalendarDay(interval, location, secondsByDay);
    }
  }
  final localNow = timezone.TZDateTime.from(nowUtc.toUtc(), location);
  final today = timezone.TZDateTime(
    location,
    localNow.year,
    localNow.month,
    localNow.day,
  );
  return [
    for (var ago = days - 1; ago >= 0; ago--)
      _barFor(
        timezone.TZDateTime(location, today.year, today.month, today.day - ago),
        secondsByDay,
        zoneId,
      ),
  ];
}

DataTrendBar _barFor(
  timezone.TZDateTime localDate,
  Map<String, int> secondsByDay,
  String zoneId,
) {
  final key = AccountTimeZones.civilDateKey(
    localDate,
    accountTimeZoneId: zoneId,
  );
  return DataTrendBar(
    date: DateTime.utc(localDate.year, localDate.month, localDate.day),
    seconds: secondsByDay[key] ?? 0,
  );
}

/// 7/30 天专注时长趋势柱状图。
///
/// 高度按当前区间最大值等比缩放到 66dp，最后一根（今天）保持最高对比，
/// 其余略淡；数值以分钟显示，零值日仍保留一根 2dp 的发丝柱，不制造断档。
class DataTrendBars extends StatelessWidget {
  const DataTrendBars({
    super.key,
    required this.bars,
    required this.days,
    required this.onDaysChanged,
  });

  static const double _maxBarHeight = 66;

  final List<DataTrendBar> bars;
  final int days;
  final ValueChanged<int> onDaysChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final caption = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final valueLabel = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final maxSeconds = bars.fold<int>(
      0,
      (best, bar) => bar.seconds > best ? bar.seconds : best,
    );
    return Column(
      key: const ValueKey('data-trend-bars'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 窄屏 + 2 倍字号时标题与两枚区间按钮必须能换行：按钮组自身也用
        // Wrap，极端宽度下逐个落行而不是把标题挤成 0 宽后再溢出一截。
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: PactaSpacing.sm,
          runSpacing: PactaSpacing.xs,
          children: [
            Text('专注时长趋势', style: theme.textTheme.titleSmall),
            Wrap(
              spacing: PactaSpacing.xs,
              runSpacing: PactaSpacing.xs,
              children: [
                _RangeButton(
                  key: const ValueKey('data-trend-range-7'),
                  label: '近 7 天',
                  selected: days == 7,
                  onTap: () => onDaysChanged(7),
                ),
                _RangeButton(
                  key: const ValueKey('data-trend-range-30'),
                  label: '近 30 天',
                  selected: days == 30,
                  onTap: () => onDaysChanged(30),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: PactaSpacing.sm),
        Semantics(
          container: true,
          label:
              '最近 $days 天每日有效专注柱状图，'
              '最高 ${(maxSeconds / 60).round()} 分钟。',
          excludeSemantics: true,
          child: SizedBox(
            height: 108,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var index = 0; index < bars.length; index++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: bars.length > 14 ? 0.5 : 2,
                      ),
                      child: _TrendColumn(
                        key: ValueKey('data-trend-bar-$index'),
                        bar: bars[index],
                        height: _barHeight(bars[index].seconds, maxSeconds),
                        showValue: bars.length <= 7,
                        label: _labelFor(index),
                        last: index == bars.length - 1,
                        valueStyle: valueLabel,
                        labelStyle: caption,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  double _barHeight(int seconds, int maxSeconds) {
    if (seconds <= 0 || maxSeconds <= 0) return 2;
    final ratio = seconds / maxSeconds;
    return (_maxBarHeight * ratio).clamp(2, _maxBarHeight);
  }

  String _labelFor(int index) {
    final bar = bars[index];
    if (days <= 7) {
      if (index == bars.length - 1) return '今';
      const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
      return weekdays[bar.date.weekday - 1];
    }
    if (index % 5 != 0 && index != bars.length - 1) return '';
    return '${bar.date.month}/${bar.date.day}';
  }
}

class _TrendColumn extends StatelessWidget {
  const _TrendColumn({
    super.key,
    required this.bar,
    required this.height,
    required this.showValue,
    required this.label,
    required this.last,
    required this.valueStyle,
    required this.labelStyle,
  });

  final DataTrendBar bar;
  final double height;
  final bool showValue;
  final String label;
  final bool last;
  final TextStyle? valueStyle;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final minutes = (bar.seconds / 60).round();
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (showValue)
          Text(
            '$minutes',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            textScaler: MediaQuery.textScalerOf(context)
                .clamp(minScaleFactor: 1.0, maxScaleFactor: 1.2),
            style: valueStyle,
          ),
        const SizedBox(height: 2),
        Container(
          height: height,
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: last ? 1 : 0.72),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(4),
              bottom: Radius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(minScaleFactor: 1.0, maxScaleFactor: 1.1),
          style: labelStyle,
        ),
      ],
    );
  }
}

class _RangeButton extends StatelessWidget {
  const _RangeButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AnimatedContainer(
      duration: PactaMotion.selectionDuration,
      curve: PactaMotion.curve,
      decoration: BoxDecoration(
        color: selected ? scheme.primaryContainer : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PactaSpacing.sm,
              vertical: PactaSpacing.xs,
            ),
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 趋势卡外壳：数据页把标题与 7/30 切换放在同一张卡里。
class DataTrendCard extends StatelessWidget {
  const DataTrendCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('data-trend-card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(PactaSpacing.lg),
        child: child,
      ),
    );
  }
}

/// 趋势卡空态/失败时的最小说明（数据页在记录未就绪时使用）。
class DataTrendPlaceholder extends StatelessWidget {
  const DataTrendPlaceholder({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          Icons.show_chart,
          size: PactaIconSizes.sm,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: PactaSpacing.sm),
        Expanded(
          child: Text(
            message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: const Text('重试')),
      ],
    );
  }
}
