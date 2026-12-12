import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/plan/schedule_editor_dialogs.dart';

/// R8：打开日期选择器前先清掉输入框焦点，返回后键盘不会自动弹回。
void main() {
  testWidgets('安排编辑器打开日期选择器前先收起键盘', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showScheduleEditor(
                  context,
                  goals: const [],
                  displayTimeZoneId: 'Asia/Shanghai',
                  initialDay: DateTime(2026, 11, 17),
                ),
                child: const Text('打开编辑器'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开编辑器'));
    await tester.pumpAndSettle();

    // 点名称输入框，让键盘出现（测试里用 viewInsets 模拟）。
    final sheet = find.byKey(const ValueKey('schedule-editor-sheet'));
    final nameField = find.descendant(
      of: sheet,
      matching: find.byType(TextField),
    );
    await tester.tap(nameField.first);
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    addTearDown(tester.view.resetViewInsets);

    final editable = tester.widget<EditableText>(
      find.descendant(of: nameField.first, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue);

    // 打开开始日期选择器：选择器出现前，名称输入框必须已经失焦。
    await tester.tap(find.byKey(const ValueKey('schedule-editor-start-day')));
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(editable.focusNode.hasFocus, isFalse, reason: '日期选择器打开前应先清掉名称输入框焦点');
  });
}
