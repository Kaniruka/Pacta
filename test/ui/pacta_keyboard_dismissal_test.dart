import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/ui/pacta_keyboard_dismissal.dart';

/// R8 键盘卫生：软键盘由系统手势收起后，输入框不能继续持有焦点，否则下一次
/// 页面重建或打开选择器时键盘会意外弹回。
void main() {
  testWidgets('键盘从可见回落到收起时清掉输入框焦点', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            PactaKeyboardDismissal(child: child ?? const SizedBox.shrink()),
        home: const Scaffold(
          body: Center(
            child: TextField(key: ValueKey('keyboard-probe'), autofocus: true),
          ),
        ),
      ),
    );
    await tester.pump();

    final field = find.byKey(const ValueKey('keyboard-probe'));
    final editable = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    expect(FocusManager.instance.primaryFocus, isNotNull);

    // 键盘出现：viewInsets.bottom > 0。
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pump();
    tester.binding.handleMetricsChanged();
    await tester.pump();

    // 键盘收起：viewInsets.bottom 回到 0，守卫应清空焦点。
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    tester.binding.handleMetricsChanged();
    await tester.pump();

    expect(editable.focusNode.hasFocus, isFalse, reason: '键盘收起后输入框不应继续持有焦点');
    expect(
      FocusManager.instance.primaryFocus?.context?.widget,
      isNot(same(editable)),
    );
    addTearDown(tester.view.resetViewInsets);
  });

  testWidgets('点表单空白处收起键盘并清焦点', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PactaTapToDismissKeyboard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 120),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: TextField(
                    key: ValueKey('tap-dismiss-probe'),
                    autofocus: true,
                  ),
                ),
                const SizedBox(height: 240),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final editable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('tap-dismiss-probe')),
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.focusNode.hasFocus, isTrue);

    // 点输入框下方的空白处：透明命中层接住点击并清焦点。
    await tester.tapAt(const Offset(200, 500));
    await tester.pump();

    expect(editable.focusNode.hasFocus, isFalse);
  });
}
