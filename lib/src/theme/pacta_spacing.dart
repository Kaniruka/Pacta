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

  /// 顶部抽屉/页头标题栏到首个内容区块的统一垂直间距。
  static const double topBarContentGap = lg;

  /// 页面分区标题的上下节奏：上方明显大于下方，标题与所属内容强关联。
  static const double sectionHeaderTop = lg;
  static const double sectionHeaderBottom = sm;
  static const double sectionHeaderHorizontal = 0;

  /// 非首屏分区标题的默认内边距；水平 0 表示与卡片外缘共用页面基准线。
  static const EdgeInsets sectionHeaderInsets = EdgeInsets.fromLTRB(
    sectionHeaderHorizontal,
    sectionHeaderTop,
    sectionHeaderHorizontal,
    sectionHeaderBottom,
  );

  /// 首屏首个分区标题：顶部归零，避免与页头留白叠加成 32dp 双倍顶距。
  static const EdgeInsets firstSectionHeaderInsets = EdgeInsets.fromLTRB(
    sectionHeaderHorizontal,
    0,
    sectionHeaderHorizontal,
    sectionHeaderBottom,
  );

  /// 弹窗与表单内灰色分组标签的上下间距。
  static const double sheetSectionLabelTop = lg;
  static const double sheetSectionLabelBottom = xs;
  static const EdgeInsets sheetSectionLabelInsets = EdgeInsets.only(
    top: sheetSectionLabelTop,
    bottom: sheetSectionLabelBottom,
  );

  /// 抽屉首条灰色分组标签：顶部归零，避免与头部留白叠加成双倍顶距。
  static const EdgeInsets firstSheetSectionLabelInsets = EdgeInsets.only(
    top: 0,
    bottom: sheetSectionLabelBottom,
  );

  /// 同组连续项 / 聚合卡片的段间透明间隙。
  static const double groupedItemGap = xxs;

  /// 分组卡片相邻段交界处的内圆角。
  static const double groupedInnerRadius = xs;

  /// 裸列表选项（无卡片容器）之间的垂直间距。
  static const double sheetOptionGap = xs;

  /// 裸列表选项单行最小高度与上下内边距。
  static const double sheetOptionMinHeight = 56;
  static const double sheetOptionVerticalPadding = sm;

  /// 高亮底块内部的对称水平内边距：选中与未选中态复用同一值，切换不横移。
  static const double sheetOptionHorizontalPadding = md;

  /// 列表选项左侧控制/图标与文案之间的横向间距。
  static const double sheetOptionLeadingGap = sm;

  /// 同级独立模块卡片之间的垂直间距。
  static const double cardStackGap = md;

  /// 独立卡片壳内加载区块的最小高度：保证 32dp 指示器上下有足够呼吸空间。
  static const double sectionLoadingCardMinHeight = 72;

  /// 顶层模块与无标题独立入口卡片之间的垂直间距。
  static const double moduleGap = lg;

  /// 无标题独立入口卡与上方开关/列表组的跨组间距。
  static const double standaloneCardGroupGap = xl;

  /// 复合卡片内「信息区」与「底部操作按钮行」之间的紧凑间距。
  static const double cardInfoActionGap = md;

  /// 竖排同组按钮之间的真实视觉空白目标。
  ///
  /// `pactaTheme` 全站固定 `MaterialTapTargetSize.padded` 与
  /// `VisualDensity.standard`，按钮视觉面 40dp、命中盒 48dp，上下各有
  /// 4dp 透明内缩。组内紧邻排列（不额外加 `SizedBox`）时，相邻 48dp
  /// 命中盒相接，真实视觉空白正好 8dp，热区不重叠；再加一个 8dp 布局
  /// 间距会把真实空白撑成 16dp。
  static const double verticalButtonGroupGap = sm;

  /// 底部抽屉的水平外边距：顶栏标题、正文、列表项与底栏动作共用一条基准线。
  static const double modalSheetHorizontalPadding = 20;

  /// 抽屉头部右侧 48×48dp 动作内 24dp 图标的视觉内缩。
  static const double sheetHeaderActionVisualInset = md;

  /// 抽屉头部右侧外边距：图标视觉右缘与抽屉 20dp 外基准线同线。
  static const double modalSheetHeaderEndPadding =
      modalSheetHorizontalPadding - sheetHeaderActionVisualInset;

  /// 抽屉标题行与右侧动作的最小行高，保证标题和收回按钮垂直居中。
  static const double modalSheetHeaderMinHeight = 48;

  /// 底部抽屉内容区底部与底栏上方的留白。
  static const double modalSheetBottomPadding = 20;
  static const double modalSheetFooterTopGap = sm;

  /// 抽屉内容与底栏之间的分隔留白（内容底 + 底栏顶）。
  static const double modalSheetFooterContentGap = sm;

  /// 抽屉头部标题到副标题的间距。
  static const double modalSubtitleGap = xs;

  /// 抽屉头部底缘到首条内容的固定紧凑间距；有无副标题都取同一档。
  static const double modalHeaderContentGap = md;

  /// 抽屉内容区默认内边距：左右 20、顶部 0（头部已给间隔）、底部 20。
  static const EdgeInsets modalSheetContentInsets = EdgeInsets.fromLTRB(
    modalSheetHorizontalPadding,
    0,
    modalSheetHorizontalPadding,
    modalSheetBottomPadding,
  );

  /// 浮动标签绘制在输入框边框上方约 5.25dp：模态抽屉内容顶部内边距为 0
  /// 时，首个输入框上方至少留出这一档空间，避免标签被内容视口上沿裁切。
  static const double inputTopLabelClearance = sm;

  /// 文本输入框被聚焦滚动进视口时的上下留白：顶部覆盖浮动标签外溢并留出
  /// 余量，底部避免辅助说明与计数器贴住软键盘。
  static const EdgeInsets inputScrollPadding = EdgeInsets.only(
    top: xl + sm,
    bottom: modalSheetBottomPadding,
  );

  /// 抽屉底栏默认内边距：左右 20、顶部 8、底部 20（系统安全区另由 SafeArea 兜底）。
  static const EdgeInsets modalSheetFooterInsets = EdgeInsets.fromLTRB(
    modalSheetHorizontalPadding,
    modalSheetFooterTopGap,
    modalSheetHorizontalPadding,
    modalSheetBottomPadding,
  );

  /// 带右下角 FAB 的滚动页底部留白：FAB 高度 56 + 上下呼吸 16 + 底部基准 24。
  static const double fabClearance = 96;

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

  /// 所有滚动页统一的底部缓冲：底栏基准 + 系统底部安全区。
  static double scrollBottomPadding(BuildContext context) =>
      bottomBarClearance + bottomBarInset(context);

  /// 带右下角 FAB 的滚动页底部缓冲：FAB 避让 + 系统底部安全区。
  static double fabScrollBottomPadding(BuildContext context) =>
      fabClearance + bottomBarInset(context);

  /// 弹出菜单项圆角：外层容器保持 20dp，菜单项在内缘留 4dp 后取 12dp。
  static const double menuItemRadius = 12;

  /// 卡片标准内边距：四边 16dp。
  static const EdgeInsets cardInsets = EdgeInsets.all(lg);

  /// 首屏摘要/行动卡片的紧凑内边距：水平 16dp、垂直 12dp。
  static const EdgeInsets cardInsetsCompact = EdgeInsets.symmetric(
    horizontal: lg,
    vertical: md,
  );

  /// 卡片头部默认内边距：四边 16dp；带 48dp 行内操作时由组件自行扣出图标视觉内缩。
  static const EdgeInsets cardHeaderInsets = EdgeInsets.all(lg);

  /// AppBar 右侧操作图标（48dp 按钮内 24dp 图标）距按钮右缘的视觉内缩。
  static const double appBarActionVisualInset = md;

  /// AppBar `actionsPadding`：让 24dp 图标的视觉右缘落在页面 gutter 基准线上。
  static EdgeInsets appBarActionsPadding(BuildContext context) {
    final right =
        gutterFor(MediaQuery.sizeOf(context).width) - appBarActionVisualInset;
    return EdgeInsets.only(right: right < 0 ? 0 : right);
  }

  static bool isWide(double width) => width >= wideBreakpoint;

  static double gutterFor(double width) =>
      isWide(width) ? wideGutter : compactGutter;

  /// 页面左右边距：窄屏 16、宽屏 24；底部默认叠加底栏避让与系统安全区。
  static EdgeInsets pageInsets(
    BuildContext context, {
    double top = lg,
    double? bottom,
  }) {
    final gutter = gutterFor(MediaQuery.sizeOf(context).width);
    return EdgeInsets.fromLTRB(
      gutter,
      top,
      gutter,
      bottom ?? scrollBottomPadding(context),
    );
  }
}
