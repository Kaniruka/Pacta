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
class PactaRefreshableScrollView extends StatelessWidget {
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
  Widget build(BuildContext context) => PactaRefreshShortcuts(
    onRefresh: onRefresh,
    child: RefreshIndicator(
      onRefresh: onRefresh,
      child: ScrollConfiguration(
        behavior: const _PactaNoStretchScrollBehavior(),
        child: ListView(
          key: listKey,
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          padding: EdgeInsets.zero,
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: Padding(
                  padding: PactaSpacing.pageInsets(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
