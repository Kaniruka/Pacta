import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/ui/pacta_time_picker.dart';

/// A4：24 小时双列滚轮 + 键盘输入的共享时间选择器。
///
/// 断言的是用户看到的行为：滚轮里的 00..23 / 00..59、点击行即可选中、
/// 键盘 HH:mm 校验、取消不返回值，以及窄屏整屏宽 / 宽屏居中限宽。
class _PickerHost extends StatefulWidget {
  const _PickerHost({required this.initialTime, this.title});

  final TimeOfDay initialTime;
  final String? title;

  @override
  State<_PickerHost> createState() => _PickerHostState();
}

class _PickerHostState extends State<_PickerHost> {
  TimeOfDay? _picked;

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton(
              onPressed: () async {
                final value = await showPactaTimePicker(
                  context: context,
                  initialTime: widget.initialTime,
                  title: widget.title,
                );
                if (!mounted) return;
                setState(() => _picked = value);
              },
              child: const Text('打开时间选择'),
            ),
            Text(
              picked == null ? '未选择' : pactaClockLabel(picked),
              key: const ValueKey('picker-result'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _openPicker(
  WidgetTester tester, {
  TimeOfDay initialTime = const TimeOfDay(hour: 9, minute: 30),
  Size size = const Size(411, 800),
  String? title,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: pactaTheme(Brightness.light),
      home: _PickerHost(initialTime: initialTime, title: title),
    ),
  );
  await tester.tap(find.text('打开时间选择'));
  await tester.pumpAndSettle();
}

Finder _wheel(String prefix) => find.byKey(ValueKey('$prefix-wheel'));

Finder _row(String prefix, String label) =>
    find.byKey(ValueKey('$prefix-$label'));

void main() {
  testWidgets('底部抽屉里给出 24 小时双列滚轮，初始值落在中间的选中行', (tester) async {
    await _openPicker(tester);

    expect(
      find.byKey(const ValueKey('pacta-time-picker-sheet')),
      findsOneWidget,
    );
    final hourWheel = tester.widget<ListWheelScrollView>(
      _wheel('pacta-time-picker-hour'),
    );
    final minuteWheel = tester.widget<ListWheelScrollView>(
      _wheel('pacta-time-picker-minute'),
    );
    expect(
      (hourWheel.childDelegate as ListWheelChildBuilderDelegate).childCount,
      24,
      reason: '小时只有 00..23，不再有 12 小时制上下午',
    );
    expect(
      (minuteWheel.childDelegate as ListWheelChildBuilderDelegate).childCount,
      60,
      reason: '分钟 00..59 逐分钟可选',
    );
    expect(find.text('09'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
  });

  testWidgets('点击滚轮里可见的行即选中，确定后返回该时刻', (tester) async {
    await _openPicker(tester);

    await tester.tap(_row('pacta-time-picker-hour', '10'));
    await tester.pumpAndSettle();
    await tester.tap(_row('pacta-time-picker-minute', '31'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('pacta-time-picker-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('pacta-time-picker-sheet')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('picker-result'))).data,
      '10:31',
      reason: '返回值交给调用方展示',
    );
  });

  testWidgets('拖拽滚轮按等宽行滚动，松手后落到新的整行', (tester) async {
    await _openPicker(tester);

    await tester.drag(_wheel('pacta-time-picker-hour'), const Offset(0, -88));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pacta-time-picker-confirm')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('picker-result'))).data,
      '11:30',
      reason: '9 点向上滚两行到 11 点',
    );
  });

  testWidgets('键盘输入校验 HH:mm：非法输入内联提示且不返回', (tester) async {
    await _openPicker(tester);

    await tester.tap(
      find.byKey(const ValueKey('pacta-time-picker-mode-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('pacta-time-picker-input')),
      '24:70',
    );
    await tester.tap(find.byKey(const ValueKey('pacta-time-picker-confirm')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('pacta-time-picker-sheet')),
      findsOneWidget,
    );
    expect(find.textContaining('请按 HH:mm 输入'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('pacta-time-picker-input')),
      '07:45',
    );
    await tester.tap(find.byKey(const ValueKey('pacta-time-picker-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('pacta-time-picker-sheet')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('picker-result'))).data,
      '07:45',
    );
  });

  testWidgets('取消不返回任何时刻', (tester) async {
    await _openPicker(tester);

    await tester.tap(find.byKey(const ValueKey('pacta-time-picker-cancel')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('pacta-time-picker-sheet')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('picker-result'))).data,
      '未选择',
      reason: '取消后调用方拿不到新时间',
    );
  });

  testWidgets('窄屏整屏宽、宽屏居中限宽 480dp', (tester) async {
    await _openPicker(tester, size: const Size(411, 800));
    expect(
      tester
          .getSize(find.byKey(const ValueKey('pacta-time-picker-sheet')))
          .width,
      411,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));

    await _openPicker(tester, size: const Size(1280, 800));
    final sheet = find.byKey(const ValueKey('pacta-time-picker-sheet'));
    expect(tester.getSize(sheet).width, pactaSheetMaxWidth);
    expect(
      tester.getRect(sheet).center.dx,
      moreOrLessEquals(640, epsilon: 0.5),
      reason: '宽屏居中，不再横向拉满',
    );
  });

  test('共享选择器接管安排编辑：源码里没有 showTimePicker、裸字号与中圆点', () {
    const picker = 'lib/src/ui/pacta_time_picker.dart';
    const editor = 'lib/src/plan/schedule_editor_dialogs.dart';
    for (final path in <String>[picker, editor]) {
      final source = File(path).readAsStringSync();
      expect(
        source.contains('showTimePicker'),
        isFalse,
        reason: '$path 不得再退回 Material 双环时钟（外层 9 会压住内层 21）',
      );
      expect(
        source.contains('fontSize'),
        isFalse,
        reason: '$path 字号只能来自 Theme.textTheme',
      );
      expect(source.contains('·'), isFalse, reason: '$path 文案禁用中圆点');
    }
    final editorSource = File(editor).readAsStringSync();
    final sheets = 'showModalBottomSheet'.allMatches(editorSource).length;
    final guarded = editorSource
        .split('showModalBottomSheet')
        .skip(1)
        .where((chunk) => chunk.contains('useSafeArea: true'))
        .length;
    expect(sheets, 2, reason: '编辑与改期各一个抽屉');
    expect(guarded, sheets, reason: '每个底部抽屉都必须显式 useSafeArea: true');
    expect(
      editorSource.contains('showPactaTimePicker'),
      isTrue,
      reason: '起止时间按钮接共享选择器',
    );
  });
}
