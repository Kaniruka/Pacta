import 'package:flutter/material.dart';

import '../board/board_page.dart';
import '../theme/pacta_spacing.dart';

/// 数据目的地（T04 的薄占位；T05 会用完整的只读分析页替换本组合）。
///
/// 当前直接复用看板的投影与只读分析卡：KPI、专注热力月历与所选日回顾都
/// 继续可用，但不再呈现看板的行动类入口（置顶目标、国策状态卡与回顾
/// 提示都已移交给启动目的地）。`readOnly` 组合进一步收掉置顶目标区块与
/// 重排/取消置顶入口：`数据` 是只读分析面，任何会写 `local_goals.sort_order`
/// 的交互都只属于计划页。选择整块复用而不是复制组件，避免两套分析口径
/// 同时存在；T05 接管后本文件随组合一起替换。
class DataPage extends StatelessWidget {
  const DataPage({super.key, this.onOpenNationalFocus, this.onOpenPlanDay});

  /// 国策统计卡与日期详情里的国策入口；由外壳切到践行 → 国策树。
  final VoidCallback? onOpenNationalFocus;

  /// 「有效专注 / 当日安排」下钻：带所选日期直达计划日历。
  final ValueChanged<DateTime>? onOpenPlanDay;

  @override
  Widget build(BuildContext context) {
    // 悬浮胶囊叠在页面底部：正文补一档留白，最后一张卡能滚到胶囊上方。
    // 这一档只由外壳 `extendBody` 暴露的底部内边距提供（胶囊高度加安全区），
    // 页面不再叠加固定常量，避免同一段留白被算两次。桌面侧栏布局没有胶囊，
    // 这里只剩系统安全区。
    return BoardPage(
      embedded: true,
      readOnly: true,
      onOpenNationalFocus: onOpenNationalFocus ?? () {},
      onOpenPlanDay: onOpenPlanDay,
      bottomPadding:
          PactaSpacing.xl +
          PactaSpacing.xs +
          MediaQuery.paddingOf(context).bottom,
    );
  }
}
