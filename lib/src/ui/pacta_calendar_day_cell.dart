import 'package:flutter/material.dart';

import '../theme/pacta_calendar_colors.dart';
import '../theme/pacta_fonts.dart';

/// 三层语义的共享日历日格。
///
/// 1. 背景只由业务数据决定：传入的 [backgroundColor] 原样保留，[selected]
///    与 [today] 都不覆写它；
/// 2. 外框只有一层、与单元格等大：选中用 2dp 主蓝描边，今天用 1.5dp 中性
///    描边，同时成立时选中优先，绝不叠加第二层内框；
/// 3. 今天不再在格内画任何“今”字或顶部保留槽：四角完全干净。计划日历把
///    农历副标签替换成主色“今天”，数据热力月历干脆不加任何今日字形，
///    只靠中性 [todayBorder] 与日期详情里的“（今日）”表达今天。
///
/// 计划日历可传农历/节气 [subLabel]；数据热力月历省略它。底部 [bottomDot]
/// 用于统一指示轨（空心环/实心点/蓝点/金点/珊瑚红点），不参与背景语义。
///
/// [reserveBottomSlot] 为 true 时恒定保留 8dp 指示轨；没有任何状态点时也占
/// 同样高度，同行日期的数字基线永远一致。默认 false 时仍只在有标记时补一条
/// 2dp 间隔，供只需要标记的紧凑调用方使用。
class PactaCalendarDayBox extends StatelessWidget {
  const PactaCalendarDayBox({
    super.key,
    required this.dayNumber,
    this.selected = false,
    this.today = false,
    this.backgroundColor,
    required this.foregroundColor,
    this.subLabel,
    this.bottomDot,
    this.minHeight = 48,
    this.borderRadius = 12,
    this.onTap,
    this.semanticLabel,
    this.cellKey,
    this.reserveBottomSlot = false,
  });

  final String dayNumber;
  final bool selected;
  final bool today;

  /// 业务底色（有安排/全部完成/放假日/热力档位）；为 null 时不铺底色。
  final Color? backgroundColor;

  /// 日期数字与副标签的前景色，由业务底色决定，须保证 ≥ 4.5:1。
  final Color foregroundColor;

  /// 农历、节气、节假日或“今天”等副标签；数据热力月历省略它。
  final Widget? subLabel;

  /// 底部统一指示轨里的状态标记：微点/空心环等，不参与背景语义。
  final Widget? bottomDot;

  final double minHeight;
  final double borderRadius;
  final VoidCallback? onTap;

  /// 供读屏使用的完整描述；提供后内部文字不再单独播报。
  final String? semanticLabel;

  /// 命中区域/渲染盒的 Key，便于测试与页面定位。
  final Key? cellKey;

  /// 是否恒定保留底部 8dp 指示轨。为 true 时即使当天没有任何状态点也占
  /// 固定高度，同行日期数字不会因为有无状态而上下错位。
  final bool reserveBottomSlot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calendarColors = PactaCalendarColors.of(context);
    // 单层描边：选中优先于今天，二者都成立时也只画一层。
    final border = selected
        ? Border.all(color: calendarColors.selectedBorder, width: 2)
        : today
        ? Border.all(color: calendarColors.todayBorder, width: 1.5)
        : null;
    return Semantics(
      container: true,
      selected: selected,
      button: onTap != null,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: Material(
        key: cellKey,
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(borderRadius),
            border: border,
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(borderRadius),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                // 左右 3dp：360dp 手机下七列每列仅 44.5dp，2dp 的外间隙
                // 之外不能再让 4dp 内边距吃掉数字的可用宽度。
                padding: const EdgeInsets.fromLTRB(3, 3, 3, 3),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 日期数字等比收缩到可用宽度：320dp × 2.0 字号下
                    // 也绝不换行或溢出。
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        dayNumber,
                        maxLines: 1,
                        softWrap: false,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: foregroundColor,
                          fontWeight: PactaFonts.medium,
                          height: 1.15,
                        ),
                      ),
                    ),
                    if (subLabel != null) ...[
                      const SizedBox(height: 1),
                      Align(alignment: Alignment.center, child: subLabel),
                    ],
                    if (reserveBottomSlot) ...[
                      // 恒定 2dp 间隔 + 8dp 指示轨：没有任何状态点时这两行
                      // 仍然占位，同行日期数字基线严格对齐。
                      const SizedBox(height: 2),
                      SizedBox(
                        height: 8,
                        child: bottomDot == null
                            ? null
                            : Center(child: bottomDot),
                      ),
                    ] else if (bottomDot != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Center(child: bottomDot),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
