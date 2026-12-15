import 'package:flutter/widgets.dart';

/// 全站横向节奏的唯一来源。
///
/// 页面、卡片与底部固定操作区都从这里取边距，页面里不再写 14/20 之类的
/// 字面量：窄屏与宽屏的差别只在这一处决定。
abstract final class PactaSpacing {
  /// 仅用于同一行内的标签/数值/说明之间的字距缝隙，不用于区块间距。
  static const double xxs = 2;

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// 窄屏页边距（手机与窄窗口）。
  static const double compactGutter = lg;

  /// 宽屏页边距。
  static const double wideGutter = xl;

  /// 达到该逻辑宽度后按宽屏排版。
  static const double wideBreakpoint = 720;

  /// 达到该逻辑宽度后外壳改用左侧 `NavigationRail`，窄于此值用悬浮胶囊底栏。
  static const double navigationRailBreakpoint = 840;

  /// 正文内容的最大宽度，与 AppShell 的目的地约束一致。
  static const double maxContentWidth = 960;

  /// 卡片圆角：页面级卡片统一用一个值，避免每处各写一遍。
  static const double cardRadius = 20;

  /// 胶囊形圆角：悬浮底栏、分段切换器与胶囊按钮共用的全圆角。
  static const double pillRadius = 999;

  /// 文本输入框与下拉菜单的统一圆角。
  static const double inputRadius = 16;

  /// AppBar 返回键槽位：16dp 页边距 + 40dp 圆钮 + 16dp 标题间距。
  ///
  /// 圆钮左缘因此与窄屏卡片的 16dp 页边距同线；宽屏顶栏保持同一槽位，
  /// 正文自己居中。
  static const double appBarLeadingWidth = 72;

  /// 底部抽屉的水平外边距：顶栏标题、正文与底栏动作共用一条基准线。
  static const double modalSheetHorizontalPadding = 20;

  /// 可滚动页面在悬浮底栏占位之外额外保留的底部滚动留白。
  ///
  /// 与 [bottomBarInset] 相加后保证最后一行停在胶囊上方，不被底栏压盖。
  static const double bottomBarClearance = xl;

  /// 外壳悬浮底栏占用的底部留白（胶囊高度 + 距底间距 + 系统安全区）。
  ///
  /// 外壳用 `Scaffold.extendBody` 让正文铺到胶囊下面，Scaffold 因此把底栏
  /// 实际高度注入 `MediaQuery.padding.bottom`。可滚动页面用它补最后一行的
  /// 滚动留白；全幅画布（国策树）不补，直接透到胶囊下方。这是底部留白的
  /// 唯一来源，页面不再叠加固定常量。
  static double bottomBarInset(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom;

  /// 弹出菜单项圆角：外层容器保持 20dp，菜单项在内缘留 4dp 后取 12dp。
  static const double menuItemRadius = 12;

  /// 分区卡片的内边距：详情页里并列的规则区／记录区共用同一个 16dp 内缘。
  static const EdgeInsets cardInsets = EdgeInsets.all(lg);

  static bool isWide(double width) => width >= wideBreakpoint;

  static double gutterFor(double width) =>
      isWide(width) ? wideGutter : compactGutter;

  /// 页面左右边距：窄屏 16、宽屏 24。
  static EdgeInsets pageInsets(
    BuildContext context, {
    double top = lg,
    double bottom = xl,
  }) {
    final gutter = gutterFor(MediaQuery.sizeOf(context).width);
    return EdgeInsets.fromLTRB(gutter, top, gutter, bottom);
  }
}
