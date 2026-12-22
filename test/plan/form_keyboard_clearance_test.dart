import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/focus/focus_flow_helpers.dart';
import 'package:pacta/src/focus/focus_session_shared.dart';
import 'package:pacta/src/plan/task_dialogs.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

import '../support/pacta_headless_screenshot.dart';

Future<void> _openDialog(
  WidgetTester tester, {
  required Size size,
  required void Function(BuildContext context) open,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: pactaTheme(Brightness.light),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => open(context),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('打开'));
  await tester.pumpAndSettle();
}

void _expectLabelInsideScrollViewport(WidgetTester tester, String label) {
  final scrollView = find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(SingleChildScrollView),
  );
  expect(scrollView, findsOneWidget);
  final viewport = tester.getRect(scrollView);
  final labelRect = tester.getRect(find.text(label));
  expect(
    labelRect.top,
    greaterThanOrEqualTo(viewport.top - 0.5),
    reason: '浮动标签上沿被弹窗滚动视口裁切：label=$labelRect viewport=$viewport',
  );
  expect(
    labelRect.bottom,
    lessThanOrEqualTo(viewport.bottom + 0.5),
    reason: '浮动标签下沿超出弹窗滚动视口：label=$labelRect viewport=$viewport',
  );
}

Future<void> _focusAndShowKeyboard(
  WidgetTester tester, {
  required String label,
  required double keyboardHeight,
}) async {
  final field = find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  );
  await tester.tap(field);
  await tester.pump();
  tester.view.viewInsets = FakeViewPadding(bottom: keyboardHeight);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadPactaTestFonts);

  testWidgets('新建目标弹窗键盘弹起时目标名称标签完整可见且不溢出', (tester) async {
    await _openDialog(
      tester,
      size: const Size(360, 640),
      open: (context) => showGoalDialog(context),
    );
    await _focusAndShowKeyboard(tester, label: '目标名称', keyboardHeight: 280);

    expect(tester.takeException(), isNull);
    _expectLabelInsideScrollViewport(tester, '目标名称');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('新建任务弹窗键盘弹起时任务名称标签完整可见且不溢出', (tester) async {
    await _openDialog(
      tester,
      size: const Size(360, 640),
      open: (context) => showTaskDialog(context),
    );
    await _focusAndShowKeyboard(tester, label: '任务名称', keyboardHeight: 280);

    expect(tester.takeException(), isNull);
    _expectLabelInsideScrollViewport(tester, '任务名称');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('失败原因弹窗键盘弹起时不溢出且标签完整可见', (tester) async {
    await _openDialog(
      tester,
      size: const Size(360, 640),
      open: (context) => showFocusFailureReasonDialog(
        context,
        description: '本次专注未达成，请填写改判失败的原因，记录会保留。',
      ),
    );
    await _focusAndShowKeyboard(tester, label: '失败原因', keyboardHeight: 280);

    expect(tester.takeException(), isNull);
    _expectLabelInsideScrollViewport(tester, '失败原因');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('文本编辑弹窗键盘弹起时标签完整可见', (tester) async {
    await _openDialog(
      tester,
      size: const Size(360, 560),
      open: (context) =>
          showTextEditor(context, title: '编辑原因', label: '原因', initial: ''),
    );
    await _focusAndShowKeyboard(tester, label: '原因', keyboardHeight: 300);

    expect(tester.takeException(), isNull);
    _expectLabelInsideScrollViewport(tester, '原因');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });
}
