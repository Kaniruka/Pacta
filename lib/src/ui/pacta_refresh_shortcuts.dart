import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/pacta_theme.dart';
import 'pacta_expressive_loading_indicator.dart';

/// 键盘刷新：`F5` 与 `Ctrl+R`（Windows/Linux）触发与下拉松手相同的刷新态。
///
/// 页面已提供下拉刷新；桌面键盘用户不必把鼠标拖到列表顶部，直接按键即可。
/// 快捷键只在页面位于最上层路由时生效，不抢占输入框内的正常按键：焦点在
/// 文本输入或菜单里时原样透传。
class PactaRefreshShortcuts extends StatelessWidget {
  const PactaRefreshShortcuts({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  /// 刷新动作；与下拉刷新共用同一份刷新态与居中动画。
  final Future<void> Function() onRefresh;
  final Widget child;

  bool _isTextInputFocused() {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    return context.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f5): () {
          if (_isTextInputFocused()) return;
          unawaited(onRefresh());
        },
        const SingleActivator(LogicalKeyboardKey.keyR, control: true): () {
          if (_isTextInputFocused()) return;
          unawaited(onRefresh());
        },
      },
      // 页面打开时自己持有焦点：没有任何可聚焦内容时 F5/Ctrl+R 也能生效；
      // 焦点进入输入框后由 EditableText 接管，快捷键按上面的规则透传。
      child: Focus(autofocus: true, child: child),
    );
  }
}

/// 关闭 Android `StretchingOverscrollIndicator`，避免垂直滚动和下拉刷新手势
/// 互相抢夺或把正文内容拉变形。
class _PactaNoStretchScrollBehavior extends PactaScrollBehavior {
  const _PactaNoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

/// 统一的支持键盘快捷刷新 + 防拉伸冲突的整页可下拉刷新列表容器。
///
/// `ListView` 铺满容器宽度、`ConstrainedBox(maxWidth: maxWidth)` 收在列表项内侧，
/// 让屏幕边缘也能稳定接住滑动与下拉刷新手势；搭配 `ClampingScrollPhysics` 与
/// 非拉伸 `ScrollBehavior`，消除 Android 上「刚想上下滑就被拉伸指示器吸住」
/// 的手势冲突。
///
/// 下拉手势由本容器自己跟踪 `pullExtent`：顶部下拉只累积指示器位移并用锁定
/// 物理压住列表；反向回拉先收回指示器，收回归零后立即解锁，把同一次手势里
/// 剩余的向上位移交还给列表。达到阈值松手后，正文由页面正中的 M3 Expressive
/// 形变动画替代，刷新完成再淡出恢复；`F5` / `Ctrl+R` 复用同一刷新态。
class PactaRefreshableScrollView extends StatefulWidget {
  const PactaRefreshableScrollView({
    super.key,
    required this.listKey,
    required this.onRefresh,
    required this.children,
    this.maxWidth = 800,
  });

  final Key listKey;
  final Future<void> Function() onRefresh;
  final List<Widget> children;
  final double maxWidth;

  @override
  State<PactaRefreshableScrollView> createState() =>
      _PactaRefreshableScrollViewState();
}

class _PactaRefreshableScrollViewState
    extends State<PactaRefreshableScrollView> {
  /// 松手时达到该下拉距离即触发刷新。
  static const double _triggerExtent = 64;

  /// 下拉指示器的最大位移，避免长按拖动把指示器拉出屏幕。
  static const double _maxPullExtent = 160;

  static const double _indicatorSize = 48;
  static const double _indicatorTopInset = 8;

  final ScrollController _scrollController = ScrollController();
  double _pullExtent = 0;
  bool _pullGesture = false;
  bool _refreshing = false;
  int? _activePointer;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  ScrollPosition? get _position =>
      _scrollController.hasClients ? _scrollController.position : null;

  bool get _isAtTop {
    final position = _position;
    return position == null ||
        position.pixels <= position.minScrollExtent + 0.5;
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_activePointer != null || _refreshing) return;
    _activePointer = event.pointer;
    _pullGesture = _isAtTop;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer || _refreshing || !_pullGesture) {
      return;
    }
    if (!_isAtTop) {
      _pullGesture = false;
      return;
    }
    final dy = event.delta.dy;
    // 向下行程按原始指针位移累积，包含滚动 recognizer 的触摸 slop；
    // 反向行程不在这里扣减，交给 ScrollPhysics 精确消耗与交还。
    if (dy <= 0) return;
    final next = (_pullExtent + dy).clamp(0.0, _maxPullExtent);
    if (next != _pullExtent) {
      setState(() => _pullExtent = next);
    }
  }

  /// 由 [ScrollPhysics] 在每次拖动增量时调用，返回仍应交给列表的位移。
  ///
  /// 下拉期间锁住列表（返回 0）；反向向上拖先按剩余下拉距离消耗，只有超出
  /// 部分才交还给列表——指示器归零与开始滚页因此严格先后发生在同一手势内。
  double _applyPullOffset(double offset) {
    if (_refreshing) return offset;
    if (offset > 0) {
      return _pullExtent > 0 ? 0 : offset;
    }
    if (offset < 0 && _pullExtent > 0) {
      final consumed = math.min(-offset, _pullExtent);
      final next = _pullExtent - consumed;
      if (next != _pullExtent) {
        setState(() => _pullExtent = next);
      }
      return offset + consumed;
    }
    return offset;
  }

  void _handlePointerEnd(PointerEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    _pullGesture = false;
    if (_refreshing) return;
    if (_pullExtent >= _triggerExtent) {
      unawaited(_startRefresh());
    } else if (_pullExtent != 0) {
      setState(() => _pullExtent = 0);
    }
  }

  /// 下拉松手与 `F5` / `Ctrl+R` 共用：进入刷新态后正文由居中动画替代。
  Future<void> _startRefresh() async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _pullExtent = 0;
      _pullGesture = false;
    });
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PactaRefreshShortcuts(
      onRefresh: _startRefresh,
      child: Listener(
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerEnd,
        onPointerCancel: _handlePointerEnd,
        behavior: HitTestBehavior.translucent,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            ExcludeSemantics(
              // 刷新期间正文视觉与语义都被居中刷新态替代。
              excluding: _refreshing,
              child: ScrollConfiguration(
                behavior: const _PactaNoStretchScrollBehavior(),
                child: ListView(
                  key: widget.listKey,
                  controller: _scrollController,
                  physics: _PullLockScrollPhysics(applyPull: _applyPullOffset),
                  padding: EdgeInsets.zero,
                  children: [
                    Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: widget.maxWidth),
                        child: Padding(
                          padding: PactaSpacing.pageInsets(context),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: widget.children,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!_refreshing && _pullExtent > 0)
              Positioned(
                top: _indicatorTopInset + _pullExtent / 3,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(child: _buildPullIndicator(context)),
                ),
              ),
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: PactaMotion.expandDuration,
                switchInCurve: PactaMotion.curve,
                switchOutCurve: PactaMotion.curve,
                child: _refreshing
                    ? ColoredBox(
                        key: const ValueKey('pacta-refresh-overlay'),
                        color: theme.scaffoldBackgroundColor,
                        child: const Center(
                          child: PactaExpressiveLoadingIndicator(
                            semanticsLabel: '正在刷新',
                          ),
                        ),
                      )
                    : const SizedBox.expand(
                        key: ValueKey('pacta-refresh-overlay-idle'),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPullIndicator(BuildContext context) {
    final rawProgress = _pullExtent / _triggerExtent;
    final progress = rawProgress.clamp(0.0, 1.0);
    return Opacity(
      // 与官方下拉示例一致：前 10% 行程内淡入，前一半行程内从 0.5 放大到 1。
      opacity: math.min(rawProgress * 10, 1.0),
      child: Transform.scale(
        scale: Tween<double>(begin: 0.5, end: 1.0).transform(
          Curves.linearToEaseOut.transform(math.min(rawProgress * 2, 1.0)),
        ),
        child: Transform.rotate(
          // 超过阈值的继续下拉转为额外旋转，提示行程仍在跟踪。
          angle: -math.max(rawProgress - 1, 0.0) * math.pi,
          child: PactaExpressiveLoadingIndicator(
            contained: true,
            value: progress,
            size: _indicatorSize,
            semanticsLabel: progress >= 1 ? '松开刷新' : '下拉刷新',
          ),
        ),
      ),
    );
  }
}

/// 顶部下拉优先：手指向下拖只累积 `pullExtent`，反向回拉先消耗剩余下拉距离，
/// 只有超出部分才交给列表滚页。
///
/// 必须覆写 [applyTo]：`Scrollable` 会把 widget 物理与默认物理链式组合，
/// 而 [ClampingScrollPhysics.applyTo] 返回的是普通 `ClampingScrollPhysics`，
/// 不覆写会让这个子类的位移改写被静默丢弃。
class _PullLockScrollPhysics extends ClampingScrollPhysics {
  const _PullLockScrollPhysics({required this.applyPull, super.parent});

  /// 返回仍应交给列表的用户位移；容器借此在同一次拖动里完成
  /// 「先收指示器、后滚页」的交接。
  final double Function(double offset) applyPull;

  @override
  _PullLockScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _PullLockScrollPhysics(
      applyPull: applyPull,
      parent: buildParent(ancestor),
    );
  }

  /// 与 [AlwaysScrollableScrollPhysics] 同一口径：内容不足一屏也能接住手势。
  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    return super.applyPhysicsToUserOffset(position, applyPull(offset));
  }
}
