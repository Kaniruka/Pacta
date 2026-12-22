import 'package:flutter/widgets.dart';

const String _focusSessionRoutePrefix = 'focus-session:';
const String _appointmentPreparationRoutePrefix = 'appointment-preparation:';

/// 专注会话页路由名：同一会话重复点击通知时据此回到已有页面。
String focusSessionRouteName(String sessionId) =>
    '$_focusSessionRoutePrefix$sessionId';

/// 预约准备页路由名：同一预约重复点击通知时据此回到已有页面。
String appointmentPreparationRouteName(String appointmentId) =>
    '$_appointmentPreparationRoutePrefix$appointmentId';

/// 追踪根 Navigator 栈中带名称的路由，供通知跳转对同一会话去重。
///
/// 只记录路由引用，不保存业务数据；弹窗与底部抽屉也作为路由入栈，因此
/// `popUntil` 能连同覆盖在目标页之上的弹层一起收回。
class FocusFlowRouteTracker extends NavigatorObserver {
  final List<Route<dynamic>> _stack = <Route<dynamic>>[];

  bool containsRouteName(String name) =>
      _stack.any((route) => route.settings.name == name);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute == null) {
        _stack.removeAt(index);
      } else {
        _stack[index] = newRoute;
      }
    } else if (newRoute != null) {
      _stack.add(newRoute);
    }
  }
}
