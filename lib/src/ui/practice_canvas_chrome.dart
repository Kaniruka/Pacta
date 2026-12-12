import 'package:flutter/widgets.dart';

/// 践行目的地浮层切换器占用的顶部高度：切换器由外壳绘制，画布页据此让出
/// 自己的悬浮胶囊位置，切换器因此不会压住「每日结算」状态胶囊。
const double practiceSwitcherOverlayHeight = 44;

/// 践行两页共享的画布 chrome 状态。
///
/// 切换器是外壳浮层（`PracticePage`），但「沉浸画布」由国策树页自己管理；
/// 两边通过同一个 notifier 表达显隐，避免树页切换沉浸后切换器还留在画布上。
class PracticeCanvasChrome extends InheritedWidget {
  const PracticeCanvasChrome({
    super.key,
    required this.immersive,
    required super.child,
  });

  /// 是否处于沉浸画布：为 true 时外壳隐藏切换器，树页只保留恢复按钮。
  final ValueNotifier<bool> immersive;

  static ValueNotifier<bool>? maybeImmersiveOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<PracticeCanvasChrome>()
      ?.immersive;

  @override
  bool updateShouldNotify(PracticeCanvasChrome oldWidget) =>
      oldWidget.immersive != immersive;
}
