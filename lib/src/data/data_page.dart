import 'package:flutter/material.dart';

import '../board/board_page.dart';
import '../theme/pacta_spacing.dart';

/// 数据目的地（T04 的薄占位；T05 会用完整的只读分析页替换本组合）。
///
/// 当前直接复用看板的投影与只读分析卡：KPI、专注热力月历与所选日回顾都
/// 继续可用，但不再呈现看板的行动类入口（置顶目标、国策状态卡与回顾
/// 提示都已移交给启动目的地）。选择整块复用而不是复制组件，避免两套分析
/// 口径同时存在；T05 接管后本文件随组合一起替换。
class DataPage extends StatelessWidget {
  const DataPage({super.key, this.onOpenNationalFocus, this.onOpenPlanDay});

  /// 国策统计卡与日期详情里的国策入口；由外壳切到践行 → 国策树。
  final VoidCallback? onOpenNationalFocus;

  /// 「有效专注 / 当日安排」下钻：带所选日期直达计划日历。
  final ValueChanged<DateTime>? onOpenPlanDay;

  @override
  Widget build(BuildContext context) {
    // 移动端悬浮胶囊叠在页面底部：正文补一档留白，最后一张卡能滚到胶囊
    // 上方。桌面侧栏布局没有胶囊，不补这一档。
    final mobile = MediaQuery.sizeOf(context).width < 840;
    return BoardPage(
      embedded: true,
      // 数据页没有自己的行动入口：两个回调只承接卡片内的只读下钻。
      onOpenNationalFocus: onOpenNationalFocus ?? () {},
      onOpenPlan: () {},
      onOpenPlanDay: onOpenPlanDay,
      bottomPadding:
          28 + (mobile ? PactaSpacing.floatingNavInset : PactaSpacing.xl),
    );
  }
}
