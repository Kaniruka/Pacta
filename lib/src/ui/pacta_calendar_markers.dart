/// 日历日格的格底标记几何：安排圆点与国策失败短杠。
///
/// 看板热力月历与融合卡热力图例共用同一组尺寸，标记在两处必须读成同一种
/// 形状。这是内部几何常量，不是新的公开设计系统 token 或组件。
abstract final class PactaCalendarMarkers {
  /// 安排圆点直径；两处都画成实心圆。
  static const double scheduleDotSize = 4;

  /// 国策失败短杠的宽度、高度与圆角半径。
  static const double failureBarWidth = 10;
  static const double failureBarHeight = 3;
  static const double failureBarRadius = 999;
}
