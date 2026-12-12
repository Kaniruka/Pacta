import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/plan/schedule_editor_dialogs.dart';
import 'package:pacta/src/schedules/schedule_repeat.dart';
import 'package:pacta/src/schedules/schedule_repeat_editor.dart';

/// R8：打开日期选择器前先清掉输入框焦点，返回后键盘不会自动弹回。
///
/// 断言点是「选择器关闭之后」：不先 `unfocus()` 时，选择器路由把自己的
/// 焦点域还给原来的输入框，键盘会随返回动画重新弹起。
void main() {
  Future<EditableText> focusNameField(WidgetTester tester, Finder field) async {
    await tester.tap(field.first);
    await tester.pump();
    // 模拟键盘弹起，让「选择器返回后键盘重弹」的路径真实存在。
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    addTearDown(tester.view.resetViewInsets);
    final editable = tester.widget<EditableText>(
      find.descendant(of: field.first, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    return editable;
  }

  Future<void> dismissPicker(WidgetTester tester) async {
    // 点对话框外的遮罩关闭选择器：路由 pop 会把焦点域还给上一页，
    // 这正是「未预先失焦时键盘重弹」的触发点。
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsNothing);
  }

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

    final sheet = find.byKey(const ValueKey('schedule-editor-sheet'));
    final editable = await focusNameField(
      tester,
      find.descendant(of: sheet, matching: find.byType(TextField)),
    );

    await tester.tap(find.byKey(const ValueKey('schedule-editor-start-day')));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);

    await dismissPicker(tester);
    expect(editable.focusNode.hasFocus, isFalse, reason: '选择器返回后名称输入框不得重新获得焦点');
  });

  testWidgets('任务弹窗打开截止日期选择器前先收起键盘', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showTaskDialog(context),
                child: const Text('打开任务弹窗'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开任务弹窗'));
    await tester.pumpAndSettle();

    final editable = await focusNameField(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
    );

    final deadline = find.byTooltip('设置截止时间');
    await tester.ensureVisible(deadline);
    await tester.pumpAndSettle();
    await tester.tap(deadline);
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);

    await dismissPicker(tester);
    expect(
      editable.focusNode.hasFocus,
      isFalse,
      reason: '选择器返回后任务名称输入框不得重新获得焦点',
    );
  });

  testWidgets('重复设置打开结束日期选择器前先收起键盘', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                const TextField(decoration: InputDecoration(labelText: '标题')),
                ScheduleRepeatEditor(
                  value: const ScheduleRepeatSelection.repeating(
                    frequency: ScheduleRepeatFrequency.daily,
                  ),
                  firstDate: DateTime(2026, 11, 17),
                  onChanged: (next) => setState(() {}),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final editable = await focusNameField(tester, find.byType(TextField));

    final endDate = find.text('不结束');
    await tester.ensureVisible(endDate);
    await tester.pumpAndSettle();
    await tester.tap(endDate);
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);

    await dismissPicker(tester);
    expect(
      editable.focusNode.hasFocus,
      isFalse,
      reason: '选择器返回后外层表单输入框不得重新获得焦点',
    );
  });
}
