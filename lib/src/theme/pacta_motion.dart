import 'package:flutter/animation.dart';

/// 全站动效的唯一令牌来源：选中/切换与展开/收起只取这两档时长和一条曲线，
/// 页面不再各自写毫秒数或曲线。
abstract final class PactaMotion {
  /// 选中、单选与开关等状态切换的过渡时长。
  static const Duration selectionDuration = Duration(milliseconds: 180);

  /// 折叠面板、展开详情等尺寸变化的过渡时长。
  static const Duration expandDuration = Duration(milliseconds: 220);

  /// 全站统一缓动曲线。
  static const Curve curve = Curves.easeOutCubic;
}
