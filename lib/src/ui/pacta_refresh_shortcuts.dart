import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
