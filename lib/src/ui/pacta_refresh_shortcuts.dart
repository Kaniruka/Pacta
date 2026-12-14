import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/pacta_theme.dart';

/// 静默键盘刷新：`F5` 与 `Ctrl+R`（Windows/Linux）触发同一份刷新动作。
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

  /// 刷新动作；返回的 Future 用于下拉指示器，键盘路径不等待它。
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

/// 关闭 Android `StretchingOverscrollIndicator`，避免垂直滚动和
/// `RefreshIndicator` 下拉手势互相抢夺或把正文内容拉变形。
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
/// 下拉手势由本容器自己跟踪 `pullExtent`，不再依赖 [RefreshIndicator]：
/// 用户从顶部向下拉开后若不松手反向向上滑，先按滑距扣减 `pullExtent` 让
/// 指示器平滑收回，并在整个手势内锁住列表（`pixels` 保持 0），不会出现
/// 「指示器停在 armed 高度、页面却已经滚走」的错位；只有松手后的下一次
/// 手势才恢复正常滚页。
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

  /// 刷新时指示器的固定展示高度。
  static const double _refreshingExtent = 56;

  static const double _indicatorDiameter = 40;

  final ScrollController _scrollController = ScrollController();
  double _pullExtent = 0;
  bool _lockScroll = false;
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
    final dy = event.delta.dy;
    if (!_lockScroll) {
      // 只有从顶部继续向下拖才是下拉；向下滚动一离开顶部就交还给列表。
      if (!_isAtTop) {
        _pullGesture = false;
        return;
      }
      if (dy <= 0) return;
      _lockScroll = true;
    }
    final next = (_pullExtent + dy).clamp(0.0, _maxPullExtent);
    if (next == _pullExtent) return;
    setState(() => _pullExtent = next);
  }

  void _handlePointerEnd(PointerEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    if (!_lockScroll) {
      _pullGesture = false;
      return;
    }
    final trigger = _pullExtent >= _triggerExtent;
    _lockScroll = false;
    _pullGesture = false;
    if (!trigger || _refreshing) {
      setState(() => _pullExtent = 0);
      return;
    }
    _refreshing = true;
    setState(() => _pullExtent = _refreshingExtent);
    unawaited(
      widget.onRefresh().whenComplete(() {
        if (!mounted) return;
        setState(() {
          _refreshing = false;
          _pullExtent = 0;
        });
      }),
    );
  }

  @override
  Widget build(BuildContext context) => PactaRefreshShortcuts(
    onRefresh: widget.onRefresh,
    child: Listener(
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: _handlePointerEnd,
      onPointerCancel: _handlePointerEnd,
      behavior: HitTestBehavior.translucent,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          ScrollConfiguration(
            behavior: const _PactaNoStretchScrollBehavior(),
            child: ListView(
              key: widget.listKey,
              controller: _scrollController,
              physics: _PullLockScrollPhysics(locked: () => _lockScroll),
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
          if (_pullExtent > 0 || _refreshing)
            Positioned(
              top:
                  (_refreshing ? _refreshingExtent : _pullExtent) -
                  _indicatorDiameter,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: SizedBox(
                    width: _indicatorDiameter,
                    height: _indicatorDiameter,
                    child: _buildIndicator(context),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _buildIndicator(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return RefreshProgressIndicator(
      value: _refreshing
          ? null
          : (_pullExtent / _triggerExtent).clamp(0.0, 1.0),
      backgroundColor: PactaSurfaces.cardFor(theme.brightness),
      color: colors.primary,
      elevation: 2,
      strokeWidth: 2.5,
    );
  }
}

/// 下拉手势进行中时锁住列表位移：手指反向回拉只消费 `pullExtent`，
/// 不让页面从顶部滚走。
class _PullLockScrollPhysics extends ClampingScrollPhysics {
  const _PullLockScrollPhysics({required this.locked});

  final bool Function() locked;

  /// 与 [AlwaysScrollableScrollPhysics] 同一口径：内容不足一屏也能接住手势。
  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (locked()) return 0;
    return super.applyPhysicsToUserOffset(position, offset);
  }
}
