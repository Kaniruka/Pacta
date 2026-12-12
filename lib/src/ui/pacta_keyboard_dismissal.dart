import 'package:flutter/widgets.dart';

/// 软键盘收起后清掉残留焦点的全局守卫。
///
/// 系统键盘由用户手势收起时，`TextField` 往往仍持有焦点：下一次页面重建、
/// 打开选择器或从后台恢复，键盘会莫名其妙地再次弹出。这里监听
/// `WidgetsBindingObserver.didChangeMetrics`，在 `viewInsets.bottom` 从
/// 大于 0 回落到 0 的那一帧清空焦点，让键盘的收起成为唯一事实。
///
/// 挂在 `MaterialApp.builder` 外层即可覆盖全部路由与弹层；除焦点外不改变
/// 任何布局，也不会拦截手势。
class PactaKeyboardDismissal extends StatefulWidget {
  const PactaKeyboardDismissal({super.key, required this.child});

  final Widget child;

  @override
  State<PactaKeyboardDismissal> createState() => _PactaKeyboardDismissalState();
}

class _PactaKeyboardDismissalState extends State<PactaKeyboardDismissal>
    with WidgetsBindingObserver {
  bool _keyboardVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 首次挂载时只记录基线，不主动清焦点：启动瞬间还没有用户输入。
    _keyboardVisible = View.of(context).viewInsets.bottom > 0;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final visible = View.of(context).viewInsets.bottom > 0;
    if (_keyboardVisible && !visible) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    _keyboardVisible = visible;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 表单页面的点空白收键盘：透明命中测试包住整页，点任意非输入区域即清焦点。
///
/// 放在表单页根节点（滚动视图外）即可，不改变布局与滚动；输入框、按钮等
/// 自身会吞掉点击的控件不受影响。
class PactaTapToDismissKeyboard extends StatelessWidget {
  const PactaTapToDismissKeyboard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
    child: child,
  );
}
