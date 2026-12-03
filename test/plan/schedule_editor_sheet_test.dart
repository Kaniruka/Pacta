import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/plan/schedule_editor_dialogs.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/ui/pacta_time_picker.dart';

/// A5 + C3：安排编辑/改期是底部抽屉，开始改动按原时长平移结束，非法区间内联拦截。
const _zone = 'Etc/UTC';

final _initialDay = DateTime(2026, 3, 14);
final _now = DateTime.utc(2026, 3, 1, 12);

Schedule _schedule({DateTime? start, DateTime? end}) => Schedule(
  id: 's1',
  title: '改期目标',
  startsAt: start ?? DateTime.utc(2026, 3, 14, 9),
  endsAt: end ?? DateTime.utc(2026, 3, 14, 10, 30),
  createdAt: _now,
  updatedAt: _now,
);

class _EditorHost extends StatefulWidget {
  const _EditorHost({this.schedule});

  final Schedule? schedule;

  @override
  State<_EditorHost> createState() => _EditorHostState();
}

class _EditorHostState extends State<_EditorHost> {
  String _result = '未保存';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton(
                onPressed: () async {
                  final result = await showScheduleEditor(
                    context,
                    goals: const [],
                    displayTimeZoneId: _zone,
                    initialDay: _initialDay,
                    initial: widget.schedule,
                    now: () => _now,
                  );
                  if (!mounted || result == null) return;
                  final window = result.draft.window;
                  setState(
                    () => _result =
                        '${window.startsAt.toUtc().toIso8601String()}|${window.endsAt.toUtc().toIso8601String()}',
                  );
                },
                child: const Text('打开编辑器'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final window = await showRescheduleDialog(
                    context,
                    schedule: widget.schedule ?? _schedule(),
                    displayTimeZoneId: _zone,
                  );
                  if (!mounted || window == null) return;
                  setState(
                    () => _result =
                        '${window.startsAt.toUtc().toIso8601String()}|${window.endsAt.toUtc().toIso8601String()}',
                  );
                },
                child: const Text('打开改期'),
              ),
              Text(_result, key: const ValueKey('editor-result')),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _pumpHost(
  WidgetTester tester, {
  Size size = const Size(411, 800),
  Schedule? schedule,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: pactaTheme(Brightness.light),
      home: _EditorHost(schedule: schedule),
    ),
  );
  await tester.pumpAndSettle();
}

/// 在打开的时间选择器里改用键盘输入，填入精确的 HH:mm。
Future<void> _typeClock(WidgetTester tester, String text) async {
  expect(
    find.byKey(const ValueKey('pacta-time-picker-sheet')),
    findsOneWidget,
    reason: '时间按钮必须打开共享的 Pacta 时间选择器',
  );
  await tester.tap(find.byKey(const ValueKey('pacta-time-picker-mode-toggle')));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey('pacta-time-picker-input')),
    text,
  );
  await tester.tap(find.byKey(const ValueKey('pacta-time-picker-confirm')));
  await tester.pumpAndSettle();
}

String _result(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('editor-result'))).data!;

void main() {
  testWidgets('新建安排是整屏宽的底部抽屉，不再是窄 AlertDialog', (tester) async {
    await _pumpHost(tester);

    await tester.tap(find.text('打开编辑器'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing, reason: 'A5：编辑不再用对话框');
    final sheet = find.byKey(const ValueKey('schedule-editor-sheet'));
    expect(sheet, findsOneWidget);
    expect(tester.getSize(sheet).width, 411, reason: '窄屏铺满整屏宽');
    expect(find.text('新建安排'), findsOneWidget);
  });

  testWidgets('宽屏上编辑抽屉居中限宽 480dp', (tester) async {
    await _pumpHost(tester, size: const Size(1280, 800));

    await tester.tap(find.text('打开编辑器'));
    await tester.pumpAndSettle();

    final sheet = find.byKey(const ValueKey('schedule-editor-sheet'));
    expect(tester.getSize(sheet).width, pactaSheetMaxWidth);
    expect(
      tester.getRect(sheet).center.dx,
      moreOrLessEquals(640, epsilon: 0.5),
      reason: '桌面端居中限宽，不再横向拉满',
    );
  });

  testWidgets('改期同样是底部抽屉，并复用共享时间选择器', (tester) async {
    await _pumpHost(tester, schedule: _schedule());

    await tester.tap(find.text('打开改期'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byKey(const ValueKey('reschedule-sheet')), findsOneWidget);
    expect(find.text('开始 09:00'), findsOneWidget);
    expect(find.text('结束 10:30'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('reschedule-start-time')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('pacta-time-picker-sheet')),
      findsOneWidget,
      reason: '改期的时间按钮同样接共享选择器',
    );
    expect(
      find.byType(TimePickerDialog),
      findsNothing,
      reason: '不再出现 Material 双环时钟',
    );
  });

  testWidgets('开始时间改动按原时长平移结束时间，跨午夜推进结束日期', (tester) async {
    await _pumpHost(tester);

    await tester.tap(find.text('打开编辑器'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) => widget is TextField && widget.decoration?.labelText == '名称',
      ),
      '夜班',
    );

    await tester.tap(find.byKey(const ValueKey('schedule-editor-start-time')));
    await tester.pumpAndSettle();
    await _typeClock(tester, '23:30');

    expect(find.text('开始 23:30'), findsOneWidget);
    expect(find.text('结束 00:30'), findsOneWidget, reason: '1 小时跨度保持');
    expect(find.text('结束 2026-03-15'), findsOneWidget, reason: '跨午夜把结束日期推进到次日');

    await tester.tap(find.byKey(const ValueKey('schedule-editor-save')));
    await tester.pumpAndSettle();
    expect(
      _result(tester),
      '2026-03-14T23:30:00.000Z|2026-03-15T00:30:00.000Z',
    );
  });

  testWidgets('手动改结束时间会重算跨度，之后再改开始仍按新跨度平移', (tester) async {
    await _pumpHost(tester);

    await tester.tap(find.text('打开编辑器'));
    await tester.pumpAndSettle();

    // 默认 09:00–10:00；先把结束改到 11:30，跨度变成 2.5 小时。
    await tester.tap(find.byKey(const ValueKey('schedule-editor-end-time')));
    await tester.pumpAndSettle();
    await _typeClock(tester, '11:30');
    expect(find.text('结束 11:30'), findsOneWidget);

    // 再把开始改到 08:00：结束按 2.5 小时落到 10:30。
    await tester.tap(find.byKey(const ValueKey('schedule-editor-start-time')));
    await tester.pumpAndSettle();
    await _typeClock(tester, '08:00');
    expect(find.text('开始 08:00'), findsOneWidget);
    expect(find.text('结束 10:30'), findsOneWidget);
  });

  testWidgets('编辑既有安排取原跨度：只改开始日期，结束日期同步平移', (tester) async {
    final schedule = _schedule(
      start: DateTime.utc(2026, 3, 14, 9),
      end: DateTime.utc(2026, 3, 14, 10, 30),
    );
    await _pumpHost(tester, schedule: schedule);

    await tester.tap(find.text('打开编辑器'));
    await tester.pumpAndSettle();
    expect(find.text('开始 2026-03-14'), findsOneWidget);
    expect(find.text('结束 2026-03-14'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('schedule-editor-start-day')));
    await tester.pumpAndSettle();
    // 日期选择器里点 16 号（当月 14 号之后的第一个可选日）。
    await tester.tap(find.text('16').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('开始 2026-03-16'), findsOneWidget);
    expect(find.text('结束 2026-03-16'), findsOneWidget, reason: '跨度 1.5 小时不变');
    expect(find.text('开始 09:00'), findsOneWidget);
    expect(find.text('结束 10:30'), findsOneWidget);
  });

  testWidgets('终止早于开始时内联提示并拦下保存', (tester) async {
    await _pumpHost(tester);

    await tester.tap(find.text('打开编辑器'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) => widget is TextField && widget.decoration?.labelText == '名称',
      ),
      '非法区间',
    );

    // 结束改到 08:00，早于默认的 09:00。
    await tester.tap(find.byKey(const ValueKey('schedule-editor-end-time')));
    await tester.pumpAndSettle();
    await _typeClock(tester, '08:00');

    expect(
      find.byKey(const ValueKey('schedule-editor-range-error')),
      findsOneWidget,
    );
    expect(find.text(scheduleRangeErrorMessage), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('schedule-editor-save')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('schedule-editor-sheet')),
      findsOneWidget,
      reason: '非法区间不关闭抽屉',
    );
    expect(_result(tester), '未保存');
  });

  testWidgets('改期改开始时间同样按原时长平移结束，并内联拦截非法区间', (tester) async {
    await _pumpHost(
      tester,
      schedule: _schedule(
        start: DateTime.utc(2026, 3, 14, 9),
        end: DateTime.utc(2026, 3, 14, 10, 30),
      ),
    );

    await tester.tap(find.text('打开改期'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reschedule-start-time')));
    await tester.pumpAndSettle();
    await _typeClock(tester, '07:15');
    expect(find.text('开始 07:15'), findsOneWidget);
    expect(find.text('结束 08:45'), findsOneWidget, reason: '1.5 小时跨度保持');

    await tester.tap(find.byKey(const ValueKey('reschedule-end-time')));
    await tester.pumpAndSettle();
    await _typeClock(tester, '06:00');
    expect(
      find.byKey(const ValueKey('reschedule-range-error')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('reschedule-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reschedule-sheet')), findsOneWidget);
    expect(_result(tester), '未保存');
  });
}
