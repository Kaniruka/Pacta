import 'package:flutter/material.dart';

import '../theme/pacta_calendar_colors.dart';
import '../theme/pacta_spacing.dart';
import 'pacta_calendar_micro_dot.dart';

/// 专注热力五档图例与格底标记说明。
///
/// 看板「专注与国策」融合卡片与独立数据页共用这一份说明，色阶深浅与格底
/// 标记的含义只有一处定义；色块从 [PactaCalendarColors] 取色，亮暗主题
/// 自动跟随。
///
/// 第一行是「专注时长」+ 五档色块，每个色块下带分钟刻度，悬停/长按还有
/// 区间说明；第二行「日期标记」说明底部 5.5dp 微点轨的两种标记：金点是当天
/// 手动新点亮/复亮国策，珊瑚红点是当天有国策失败。整块仍是冗余提示，读屏
/// 收敛成一条语义说明，真正的时长数字仍由调用方在页面上给出。
class PactaFocusHeatLegend extends StatelessWidget {
  const PactaFocusHeatLegend({super.key, this.label = '专注时长'});

  /// 图例第一行前缀说明，默认与看板融合卡内的说明保持同一句话。
  final String label;

  /// 五档色块下方的可见刻度，与 `heatLevelForSeconds` 的 30/90/180 分钟
  /// 分界一一对应。
  static const List<String> tickLabels = <String>[
    '0',
    '<30分',
    '<90分',
    '<180分',
    '≥3小时',
  ];

  /// 每档的完整区间说明，供色块 Tooltip 使用。
  static const List<String> rangeLabels = <String>[
    '没有有效专注',
    '不足 30 分钟',
    '30 分钟到 90 分钟',
    '90 分钟到 3 小时',
    '3 小时及以上',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = PactaCalendarColors.of(context);
    final captionStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final tickStyle = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Semantics(
      container: true,
      label:
          '专注热力图例：颜色越深表示当天有效专注时长越长'
          '（0 / 不足 30 分钟 / 30 到 90 分钟 / 90 分钟到 3 小时 / 3 小时以上）；'
          '日期标记中，金色圆点表示当天新点亮国策，珊瑚红圆点表示当天有国策失败。',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: PactaSpacing.md,
            runSpacing: PactaSpacing.xs,
            children: [
              Text(label, style: captionStyle),
              Wrap(
                spacing: PactaSpacing.sm,
                runSpacing: PactaSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.start,
                children: [
                  for (var level = 0; level <= 4; level++)
                    Tooltip(
                      message: rangeLabels[level],
                      excludeFromSemantics: true,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            key: ValueKey('pacta-heat-legend-$level'),
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: colors.heatColorsForLevel(level).$1,
                              borderRadius: BorderRadius.circular(3),
                              // 0 档在暗色里与卡片面接近：统一加 1dp 发丝
                              // 描边，亮暗模式下五档轮廓都清晰可辨。
                              border: Border.all(
                                color: theme.colorScheme.outlineVariant
                                    .withValues(alpha: 0.7),
                                width: 1,
                              ),
                            ),
                          ),
                          const SizedBox(height: PactaSpacing.xxs),
                          Text(
                            tickLabels[level],
                            key: ValueKey('pacta-heat-legend-tick-$level'),
                            style: tickStyle,
                            maxLines: 1,
                            softWrap: false,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: PactaSpacing.xs),
          // 第二行与第一行同构：左侧「日期标记」与「专注时长」同缘，右侧
          // 标记说明与五档色块组同缘，窄屏或大字号下整体折行而不横向溢出。
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: PactaSpacing.md,
            runSpacing: PactaSpacing.xs,
            children: [
              Text('日期标记', style: captionStyle),
              Wrap(
                spacing: PactaSpacing.md,
                runSpacing: PactaSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PactaCalendarMicroDot(
                        key: const ValueKey('pacta-heat-legend-lighting-dot'),
                        style: PactaCalendarMicroDotStyle.lighting,
                        color: colors.lightingDotColor,
                      ),
                      const SizedBox(width: PactaSpacing.sm),
                      Text('新点亮国策', style: captionStyle),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PactaCalendarMicroDot(
                        key: const ValueKey('pacta-heat-legend-failure-dot'),
                        style: PactaCalendarMicroDotStyle.failure,
                        color: colors.failureDotColor,
                      ),
                      const SizedBox(width: PactaSpacing.sm),
                      Text('国策失败', style: captionStyle),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
