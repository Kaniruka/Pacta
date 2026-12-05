import 'package:flutter/material.dart';

import '../theme/pacta_calendar_colors.dart';
import 'pacta_calendar_markers.dart';

/// 专注热力五档图例与格底标记说明。
///
/// 看板「专注与国策」融合卡片内部使用这一份说明，色阶深浅与格底标记的
/// 含义只有一处定义；色块从 [PactaCalendarColors] 取色，亮暗主题自动跟随。
///
/// 第一行是「专注时长」+ 五档色块；第二行说明格底的两种标记：安排圆点与
/// 国策失败短杠。整块仍是冗余提示，读屏不逐块朗读：整块收敛成一条语义
/// 说明，真正的时长数字仍由调用方在页面上给出，颜色不承担唯一的语义线索。
class PactaFocusHeatLegend extends StatelessWidget {
  const PactaFocusHeatLegend({super.key, this.label = '专注时长'});

  /// 图例第一行前缀说明，默认与看板融合卡内的说明保持同一句话。
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = PactaCalendarColors.of(context);
    final captionStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Semantics(
      container: true,
      label:
          '专注热力图例：颜色越深表示当天有效专注时长越长；'
          '圆点表示有安排，短杠表示有国策失败。',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(label, style: captionStyle),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var level = 0; level <= 4; level++)
                    Padding(
                      padding: EdgeInsets.only(left: level == 0 ? 0 : 3),
                      child: Container(
                        key: ValueKey('pacta-heat-legend-$level'),
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: colors.heatColorsForLevel(level).$1,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          // 第二行沿用日格标记的尺寸与形状：中性圆点 = 有安排，珊瑚短杠 =
          // 有国策失败。窄屏或大字号下由 Wrap 换行，不横向溢出。
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    key: const ValueKey('pacta-heat-legend-schedule-dot'),
                    width: PactaCalendarMarkers.scheduleDotSize,
                    height: PactaCalendarMarkers.scheduleDotSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('有安排', style: captionStyle),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    key: const ValueKey('pacta-heat-legend-failure-bar'),
                    width: PactaCalendarMarkers.failureBarWidth,
                    height: PactaCalendarMarkers.failureBarHeight,
                    decoration: BoxDecoration(
                      color: colors.failureDotColor,
                      borderRadius: BorderRadius.circular(
                        PactaCalendarMarkers.failureBarRadius,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('有国策失败', style: captionStyle),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
