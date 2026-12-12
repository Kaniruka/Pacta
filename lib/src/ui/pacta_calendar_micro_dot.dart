import 'package:flutter/material.dart';

/// 日历日格底部指示轨里的等高空心/实心微点。
///
/// 计划日历用 [PactaCalendarMicroDotStyle.hollow] 表示仍有未完成安排、
/// [PactaCalendarMicroDotStyle.solid] 表示安排全部完成、
/// [PactaCalendarMicroDotStyle.note] 表示当天有随手记；
/// 数据热力月历用 [PactaCalendarMicroDotStyle.lighting] 表示当天新点亮国策、
/// [PactaCalendarMicroDotStyle.failure] 表示当天有国策失败。
///
/// 所有样式都是 5.5×5.5dp 的正圆，在同一行里高度完全一致：只有描边/填充
/// 与颜色的差别，不会出现勾选图标或短杠把日期数字的基线挤歪。
class PactaCalendarMicroDot extends StatelessWidget {
  const PactaCalendarMicroDot({
    super.key,
    required this.style,
    required this.color,
    this.haloColor,
  });

  /// 微点直径；与指示轨的固定高度一起保证所有格态等高。
  static const double size = 5.5;

  /// 空心环的描边宽度：5.5dp 圆内仍能清楚读出“未完成”的空心。
  static const double ringStrokeWidth = 1.6;

  final PactaCalendarMicroDotStyle style;
  final Color color;

  /// 深色热力底上的对比托底；为 null 时不加托底。
  ///
  /// 托底只填充、绝不描边：日格的“只允许一层等大外框”守卫依赖装饰层
  /// 不带 border，加边框会立刻变成双层框。
  final Color? haloColor;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: style == PactaCalendarMicroDotStyle.hollow
            ? Colors.transparent
            : color,
        border: style == PactaCalendarMicroDotStyle.hollow
            ? Border.all(color: color, width: ringStrokeWidth)
            : null,
      ),
    );
    final halo = haloColor;
    if (halo == null) return dot;
    return Container(
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(shape: BoxShape.circle, color: halo),
      child: dot,
    );
  }
}

enum PactaCalendarMicroDotStyle { hollow, solid, note, lighting, failure }
