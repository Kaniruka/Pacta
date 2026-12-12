import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/board/board_calendar_controller.dart';
import 'package:pacta/src/board/focus_national_calendar_card.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_lighting_log_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/plan/plan_calendar_view.dart';
import 'package:pacta/src/profile/profile_models.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/quick_notes/quick_note_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_calendar_day_cell.dart';
import 'package:pacta/src/ui/pacta_calendar_micro_dot.dart';
import 'package:pacta/src/ui/pacta_focus_heat_legend.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/plan_navigation.dart';
import '../support/test_database.dart';

BoardCalendarController _boardController({
  required FocusRepository focus,
  required NationalFocusRepository national,
  NationalFocusLightingLogRepository? lighting,
  required String zone,
  required DateTime Function() now,
}) => BoardCalendarController(
  profileRepository: _ZoneProfileRepository(zone),
  taskRepository: const UnavailableTaskRepository(),
  focusRepository: focus,
  nationalFocusRepository: national,
  lightingLogRepository: lighting,
  now: now,
);

class _ZoneProfileRepository extends UnavailableProfileRepository {
  const _ZoneProfileRepository(this.zoneId);

  final String zoneId;

  @override
  Stream<ProfileAccount> watchProfile() => Stream.value(
    ProfileAccount(userId: 'geometry-user', displayTimeZoneId: zoneId),
  );
}

class _BoardCardHost extends StatefulWidget {
  const _BoardCardHost({required this.controller, required this.builder});

  final BoardCalendarController controller;
  final Widget Function(BoardCalendarController controller) builder;

  @override
  State<_BoardCardHost> createState() => _BoardCardHostState();
}

class _BoardCardHostState extends State<_BoardCardHost> {
  late BoardCalendarController _controller = widget.controller;

  @override
  void didUpdateWidget(covariant _BoardCardHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.dispose();
      _controller = widget.controller;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_controller);
}

/// 统一日历符号语法守卫：
/// 1. 两个日历都不再出现 '今' 或 12dp 顶部保留槽，四角干净；
/// 2. 计划日历今天把农历槽换成主色“今天”，数据热力月历没有任何格内今日字形；
/// 3. 两边共用 5.5×5.5dp 等高等大底部微点轨：○ / ● / 主蓝 ● 与金 ● / 珊瑚红 ●；
/// 4. 数据热力月历不再画安排点，深绿底上的彩色微点带只填充的对比托底。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('日格基础语义：四角干净、无今字槽', () {
    testWidgets('今天且选中只有一层 2dp 主蓝描边，业务底色不被覆写', (tester) async {
      final colors = PactaCalendarColors.light;
      final backgrounds = <Color>[
        colors.hasPlansBackground,
        colors.allCompleteBackground,
        colors.holidayBackground,
        colors.heat2Background,
      ];
      const states = [(true, false), (false, true), (true, true)];
      for (final background in backgrounds) {
        for (final (selected, today) in states) {
          await tester.pumpWidget(
            MaterialApp(
              theme: pactaTheme(Brightness.light),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 64,
                    child: PactaCalendarDayBox(
                      cellKey: const ValueKey('primitive-cell'),
                      dayNumber: '15',
                      selected: selected,
                      today: today,
                      backgroundColor: background,
                      foregroundColor: colors.heat2Foreground,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final scope = find.byKey(const ValueKey('primitive-cell'));
          final ink = tester.widget<Ink>(
            find.descendant(of: scope, matching: find.byType(Ink)).first,
          );
          final decoration = ink.decoration! as BoxDecoration;
          expect(
            decoration.color,
            background,
            reason: '选中与今天都不覆写业务底色（selected=$selected today=$today）',
          );
          expect(decoration.color, isNot(colors.selectedBackground));
          final border = decoration.border as Border?;
          if (selected) {
            expect(border!.top.width, 2);
            expect(border.top.color, colors.selectedBorder);
          } else {
            expect(border!.top.width, 1.5);
            expect(border.top.color, colors.todayBorder);
          }
          expect(_borderLayers(tester, scope), 1, reason: '只允许一层等大外框');
          expect(
            find.descendant(of: scope, matching: find.text('今')),
            findsNothing,
            reason: '日格内不再有今字',
          );
        }
      }
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 64,
                child: PactaCalendarDayBox(
                  cellKey: ValueKey('plain-cell'),
                  dayNumber: '15',
                  selected: true,
                  today: true,
                  foregroundColor: Color(0xff1f1f1f),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        _borderLayers(tester, find.byKey(const ValueKey('plain-cell'))),
        1,
        reason: '今天且选中仍然只有一层外框',
      );
    });

    testWidgets('今天不再保留顶部今字槽：数字位置与普通日完全相同', (tester) async {
      final colors = PactaCalendarColors.light;
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final today in [false, true])
                  SizedBox(
                    width: 64,
                    child: PactaCalendarDayBox(
                      cellKey: ValueKey('today-slot-$today'),
                      dayNumber: '15',
                      today: today,
                      foregroundColor: colors.heat0Foreground,
                      backgroundColor: colors.heat0Background,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Rect numberOf(bool today) => tester.getRect(
        find.descendant(
          of: find.byKey(ValueKey('today-slot-$today')),
          matching: find.text('15'),
        ),
      );
      expect(
        numberOf(true).center.dy,
        closeTo(numberOf(false).center.dy, 0.01),
        reason: '今天不再多出 12dp 顶栏，数字基线与普通日一致',
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('today-slot-false'))).height,
        closeTo(
          tester.getSize(find.byKey(const ValueKey('today-slot-true'))).height,
          3.5,
        ),
        reason: '今天只多出 1.5dp 外框的内缩，不再多出 12dp 顶栏',
      );
    });

    testWidgets('底部 8dp 指示槽恒定保留：无状态日与有标记日日期基线齐平', (tester) async {
      final colors = PactaCalendarColors.light;
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final day in ['12', '13', '14'])
                  SizedBox(
                    width: 52,
                    child: PactaCalendarDayBox(
                      cellKey: ValueKey('slot-day-$day'),
                      dayNumber: day,
                      foregroundColor: colors.heat0Foreground,
                      backgroundColor: colors.heat0Background,
                      reserveBottomSlot: true,
                      bottomDot: day == '13'
                          ? const PactaCalendarMicroDot(
                              key: ValueKey('slot-dot'),
                              style: PactaCalendarMicroDotStyle.solid,
                              color: Color(0xff1f1f1f),
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final centers = [
        for (final day in ['12', '13', '14'])
          tester
              .getRect(
                find.descendant(
                  of: find.byKey(ValueKey('slot-day-$day')),
                  matching: find.text(day),
                ),
              )
              .center
              .dy,
      ];
      expect(
        centers.reduce((a, b) => a > b ? a : b) -
            centers.reduce((a, b) => a < b ? a : b),
        lessThanOrEqualTo(0.5),
      );
      final heights = [
        for (final day in ['12', '13', '14'])
          tester.getSize(find.byKey(ValueKey('slot-day-$day'))).height,
      ];
      expect(heights.toSet().length, 1, reason: '恒定指示槽让三种格态等高：$heights');
      expect(
        tester.getSize(find.byKey(const ValueKey('slot-dot'))),
        const Size(5.5, 5.5),
      );
    });
  });

  group('两个日历的今天表达', () {
    testWidgets('计划日历写“今天”，数据热力月历没有任何格内今日字形', (tester) async {
      useTestView(tester, const Size(420, 1400));
      final database = openTestDatabase();
      const user = 'guard-calendar';
      var wallTime = DateTime.utc(2026, 11, 15, 2);
      final tasks = LocalTaskRepository(
        database: database,
        userId: user,
        now: () => wallTime,
      );
      final focus = LocalFocusRepository(
        database: database,
        userId: user,
        now: () => wallTime,
      );
      final schedules = LocalScheduleRepository(
        database: database,
        userId: user,
        now: () => wallTime,
      );
      final nationalFocus = LocalNationalFocusRepository(
        database: database,
        userId: user,
        now: () => wallTime,
      );
      final goal = await tasks.createGoal(
        const GoalDraft(
          title: '日历守卫',
          classification: TaskClassification.regular,
        ),
      );
      final task = await tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '写 13 分钟',
          classification: TaskClassification.regular,
        ),
      );
      final session = await focus.startSession(
        taskId: task.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 13),
      );
      wallTime = session.endsAt;
      await focus.settleDueSessions();
      final today = wallTime;
      await schedules.createSchedule(
        ScheduleDraft(
          title: '今日安排',
          window: ScheduleWindow.timed(
            startsAt: DateTime.utc(2026, 11, 15, 3),
            endsAt: DateTime.utc(2026, 11, 15, 4),
          ),
        ),
      );
      final colors = PactaCalendarColors.light;
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: pactaTheme(Brightness.light),
            home: Scaffold(
              body: PlanCalendarView(
                repository: schedules,
                goals: await tasks.getGoals(includeDeleted: true),
                displayTimeZoneId: 'Asia/Shanghai',
                now: () => today,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final planCell = find.byKey(const ValueKey('plan-day-2026-11-15'));
        expect(planCell, findsOneWidget);
        expect(
          find.descendant(of: planCell, matching: find.text('今天')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: planCell, matching: find.text('今')),
          findsNothing,
        );
        expect(
          tester
              .widget<Text>(
                find.descendant(of: planCell, matching: find.text('今天')),
              )
              .style
              ?.color,
          Theme.of(tester.element(planCell)).colorScheme.primary,
          reason: '今天用主色，而不是农历副标签的中性前景',
        );
        final planDecoration =
            tester
                    .widget<Ink>(
                      find
                          .descendant(of: planCell, matching: find.byType(Ink))
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        expect(planDecoration.color, colors.hasPlansBackground);
        expect((planDecoration.border! as Border).top.width, 2);
        expect(_borderLayers(tester, planCell), 1);

        await tester.pumpWidget(
          MaterialApp(
            theme: pactaTheme(Brightness.light),
            home: Scaffold(
              body: SingleChildScrollView(
                child: _BoardCardHost(
                  controller: _boardController(
                    focus: focus,
                    national: nationalFocus,
                    zone: 'Asia/Shanghai',
                    now: () => today,
                  ),
                  builder: (controller) => FocusNationalCalendarCard(
                    controller: controller,
                    onOpenNationalFocus: () {},
                    onRetryProjection: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final boardCell = find.byKey(const ValueKey('board-focus-day-15'));
        expect(boardCell, findsOneWidget);
        expect(
          find.descendant(of: boardCell, matching: find.text('今')),
          findsNothing,
        );
        expect(
          find.descendant(of: boardCell, matching: find.text('今天')),
          findsNothing,
          reason: '数据热力月历格内没有任何今日字形',
        );
        final boardNumber = tester.getRect(
          find.descendant(of: boardCell, matching: find.text('15')),
        );
        final previousNumber = tester.getRect(
          find.descendant(
            of: find.byKey(const ValueKey('board-focus-day-14')),
            matching: find.text('14'),
          ),
        );
        expect(
          boardNumber.center.dy,
          closeTo(previousNumber.center.dy, 0.01),
          reason: '热力月历的今天不再多出顶部今字槽',
        );
        // 默认选中今天（2dp 主蓝），日期详情标题写“（今日）”。
        final boardDecoration =
            tester
                    .widget<Ink>(
                      find
                          .descendant(of: boardCell, matching: find.byType(Ink))
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        expect((boardDecoration.border! as Border).top.width, 2);
        expect(_borderLayers(tester, boardCell), 1);
        expect(find.text('11月15日（今日）'), findsOneWidget);

        // 切到历史日期：今天回到未选中，只保留中性 todayBorder。
        await tester.tap(find.byKey(const ValueKey('board-focus-day-9')));
        await tester.pumpAndSettle();
        final todayDecoration =
            tester
                    .widget<Ink>(
                      find
                          .descendant(of: boardCell, matching: find.byType(Ink))
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        final todayBorder = todayDecoration.border! as Border;
        expect(todayBorder.top.width, 1.5);
        expect(todayBorder.top.color, colors.todayBorder);
        expect(find.text('11月9日'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 1));
        await nationalFocus.dispose();
        await schedules.dispose();
        await focus.dispose();
        await tasks.dispose();
        await database.close();
      }
    });

    testWidgets('320dp × 2.0 字号下计划日历今天仍单行零溢出', (tester) async {
      useTestView(tester, const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlanCalendarView(
                repository: _ReadOnlyScheduleRepository(const <Schedule>[]),
                goals: const <Goal>[],
                displayTimeZoneId: 'Asia/Shanghai',
                now: () => DateTime.utc(2026, 11, 18, 2),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '2.0 字号下不得溢出');
      final cell = find.byKey(const ValueKey('plan-day-2026-11-18'));
      expect(
        find.descendant(of: cell, matching: find.text('今天')),
        findsOneWidget,
      );
      final cellRect = tester.getRect(cell);
      final label = tester.getRect(
        find.descendant(of: cell, matching: find.text('今天')),
      );
      expect(label.left, greaterThanOrEqualTo(cellRect.left - 0.01));
      expect(label.right, lessThanOrEqualTo(cellRect.right + 0.01));
    });
  });

  group('5.5dp 等高等大微点轨', () {
    const zone = 'Asia/Shanghai';
    final now = DateTime.utc(2026, 11, 18, 2);
    final colors = PactaCalendarColors.light;

    NationalFocusFailure failureOn(DateTime checkpointAt, String id) =>
        NationalFocusFailure(
          id: id,
          batchId: 'batch-$id',
          cardId: 'card-$id',
          checkpointAt: checkpointAt,
          cause: NationalFocusFailureCause.missedConfirmation,
          failureReason: null,
          sharedExplanation: null,
          treeSnapshot: [
            NationalFocusCardSnapshot(
              id: 'card-$id',
              name: '先写第一步',
              triggerCondition: '开始前',
              action: '写一步',
              isInTree: true,
              state: NationalFocusCardState.pendingTodayConfirmation,
              successfulDays: 1,
              currentConsecutiveDays: 0,
              bestConsecutiveDays: 1,
              maintenanceCycleStarted: true,
              createdAt: DateTime.utc(2026, 9, 1),
              updatedAt: DateTime.utc(2026, 11, 6),
            ),
          ],
        );

    NationalFocusLightingLog lightingOn(String dateKey, String id) =>
        NationalFocusLightingLog(
          id: id,
          cardId: 'card-$id',
          litAt: DateTime.utc(2026, 11, 12, 2),
          dateKey: dateKey,
        );

    Widget board() => MaterialApp(
      theme: pactaTheme(Brightness.light),
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(
            width: 360,
            child: _BoardCardHost(
              controller: _boardController(
                focus: _ReadOnlyFocusRepository(
                  seconds: {12: 5400, 16: 5400, 18: 9000},
                ),
                national: _ReadOnlyNationalFocusRepository(
                  failures: [
                    failureOn(DateTime.utc(2026, 11, 12, 4), 'f12'),
                    failureOn(DateTime.utc(2026, 11, 16, 4), 'f16'),
                    failureOn(DateTime.utc(2026, 11, 20, 4), 'f20'),
                  ],
                ),
                lighting: _ReadOnlyLightingRepository([
                  lightingOn('2026-11-12', 'l12'),
                  lightingOn('2026-11-18', 'l18'),
                ]),
                zone: zone,
                now: () => now,
              ),
              builder: (controller) => FocusNationalCalendarCard(
                controller: controller,
                onOpenNationalFocus: () {},
                onRetryProjection: () {},
              ),
            ),
          ),
        ),
      ),
    );

    testWidgets('热力月历金点/珊瑚红点等大等高，双态并排，深绿底带托底', (tester) async {
      useTestView(tester, const Size(360, 1400));
      await tester.pumpWidget(board());
      await tester.pumpAndSettle();

      // 12 日：深绿 heat3 + 金点 + 失败点；16 日：深绿 + 失败点；
      // 18 日：今天 + heat4 + 金点；20 日：heat0 + 失败点。
      final gold12 = find.byKey(const ValueKey('board-focus-lighting-dot-12'));
      final coral12 = find.byKey(const ValueKey('board-focus-failure-dot-12'));
      expect(gold12, findsOneWidget);
      expect(coral12, findsOneWidget);
      for (final dot in [gold12, coral12]) {
        expect(_microDotGlyphSize(tester, dot), const Size(5.5, 5.5));
      }
      expect(
        tester.getRect(gold12).overlaps(tester.getRect(coral12)),
        isFalse,
        reason: '金点与失败点并排不重叠',
      );
      expect(
        tester.getRect(gold12).right,
        lessThanOrEqualTo(tester.getRect(coral12).left + 0.01),
      );
      final gold12Widget = tester.widget<PactaCalendarMicroDot>(gold12);
      expect(gold12Widget.color, colors.lightingDotForLevel(3));
      expect(gold12Widget.haloColor, isNotNull, reason: '深绿 heat3 上的金点需要托底');
      expect(
        tester.widget<PactaCalendarMicroDot>(coral12).haloColor,
        isNotNull,
        reason: '深绿 heat3 上的失败点需要托底',
      );
      // heat0 上的失败点不需要托底。
      expect(
        tester
            .widget<PactaCalendarMicroDot>(
              find.byKey(const ValueKey('board-focus-failure-dot-20')),
            )
            .haloColor,
        isNull,
      );
      // 今天的金点同样带托底（heat4）。
      expect(
        tester
            .widget<PactaCalendarMicroDot>(
              find.byKey(const ValueKey('board-focus-lighting-dot-18')),
            )
            .haloColor,
        isNotNull,
      );

      // 热力月历不再画安排点。
      for (var day = 1; day <= 30; day++) {
        expect(
          find.byKey(ValueKey('board-focus-schedule-dot-$day')),
          findsNothing,
          reason: '数据热力月历不画冗余安排点',
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('同行格态数字严格齐平，格子等高，点轨在数字下方', (tester) async {
      useTestView(tester, const Size(360, 1400));
      await tester.pumpWidget(board());
      await tester.pumpAndSettle();

      double numberCenterDy(int day) => tester
          .getRect(
            find.descendant(
              of: find.byKey(ValueKey('board-focus-day-$day')),
              matching: find.text('$day'),
            ),
          )
          .center
          .dy;

      final centers = {
        for (final day in [16, 17, 18, 19, 20]) day: numberCenterDy(day),
      };
      final lowest = centers.values.reduce((a, b) => a < b ? a : b);
      final highest = centers.values.reduce((a, b) => a > b ? a : b);
      expect(highest - lowest, lessThanOrEqualTo(0.5), reason: '$centers');

      final heights = {
        for (final day in [16, 17, 18, 19, 20])
          day: tester
              .getRect(find.byKey(ValueKey('board-focus-day-$day')))
              .height,
      };
      final staticHeights = {
        for (final day in [16, 17, 19, 20]) heights[day]!,
      };
      expect(staticHeights.length, 1, reason: '指示轨恒定保留：$heights');
      expect(
        tester.getSize(find.byKey(ValueKey('board-focus-day-19'))).height,
        tester.getSize(find.byKey(ValueKey('board-focus-day-20'))).height,
        reason: '无边框的格态必须等高',
      );
      expect(
        (heights[18]! - staticHeights.first).abs(),
        lessThanOrEqualTo(4.5),
        reason: '今天只多出 2dp 选中外框的内缩：$heights',
      );

      for (final (day, key) in [
        (12, 'board-focus-lighting-dot-12'),
        (12, 'board-focus-failure-dot-12'),
      ]) {
        final dot = tester.getRect(find.byKey(ValueKey(key)));
        final number = tester.getRect(
          find.descendant(
            of: find.byKey(ValueKey('board-focus-day-$day')),
            matching: find.text('$day'),
          ),
        );
        expect(dot.top, greaterThanOrEqualTo(number.bottom - 0.01));
      }
      expect(
        _borderLayers(tester, find.byKey(const ValueKey('board-focus-day-12'))),
        0,
        reason: '未选中的双态日没有外框，托底也不得带回任何描边',
      );
    });

    testWidgets('图例说明新点亮国策与国策失败，二者都是 5.5dp 微点', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: const Scaffold(body: Center(child: PactaFocusHeatLegend())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('新点亮国策'), findsOneWidget);
      expect(find.text('国策失败'), findsOneWidget);
      expect(find.text('有安排'), findsNothing);
      expect(find.text('有国策失败'), findsNothing);
      expect(
        tester.getSize(
          find.byKey(const ValueKey('pacta-heat-legend-lighting-dot')),
        ),
        const Size(5.5, 5.5),
      );
      expect(
        tester.getSize(
          find.byKey(const ValueKey('pacta-heat-legend-failure-dot')),
        ),
        const Size(5.5, 5.5),
      );
    });
  });

  group('计划日历微点语法与随手记', () {
    Schedule scheduleOn(String id, String title, DateTime startsAt) => Schedule(
      id: id,
      title: title,
      startsAt: startsAt,
      endsAt: startsAt.add(const Duration(hours: 1)),
      createdAt: DateTime.utc(2026, 9, 1),
      updatedAt: DateTime.utc(2026, 9, 1),
      isCompleted: false,
    );

    testWidgets('未完成空心环、全部完成实心点、随手记主蓝点三者等高', (tester) async {
      useTestView(tester, const Size(420, 1400));
      final notes = _FakeQuickNoteRepository();
      await notes.create(dateKey: '2026-11-18', text: '今天状态不错');
      await notes.create(dateKey: '2026-11-19', text: '记一句');
      final schedules = _ReadOnlyScheduleRepository([
        scheduleOn('s18', '复盘', DateTime.utc(2026, 11, 18, 3)),
        scheduleOn('s18b', '已完成', DateTime.utc(2026, 11, 18, 4)),
      ]);
      final completed = schedules.rows.last;
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: PlanCalendarView(
              repository: _ReadOnlyScheduleRepository.withCompletion(
                schedules.rows,
                completedId: completed.id,
              ),
              goals: const <Goal>[],
              displayTimeZoneId: 'Asia/Shanghai',
              quickNoteRepository: notes,
              now: () => DateTime.utc(2026, 11, 18, 2),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 18 日：今天 + 有安排未全部完成 + 有随手记 → 空心环 + 主蓝点。
      final hollow = find.byKey(const ValueKey('plan-day-dot-2026-11-18'));
      final noteDot = find.byKey(const ValueKey('plan-day-note-2026-11-18'));
      expect(hollow, findsOneWidget);
      expect(noteDot, findsOneWidget);
      expect(
        tester.widget<PactaCalendarMicroDot>(hollow).style,
        PactaCalendarMicroDotStyle.hollow,
      );
      expect(
        tester.widget<PactaCalendarMicroDot>(noteDot).color,
        PactaCalendarColors.light.noteDotColor,
      );
      expect(tester.getSize(hollow), const Size(5.5, 5.5));
      expect(tester.getSize(noteDot), const Size(5.5, 5.5));
      expect(tester.getRect(hollow).overlaps(tester.getRect(noteDot)), isFalse);
      expect(
        tester.getRect(hollow).right,
        lessThanOrEqualTo(tester.getRect(noteDot).left + 0.01),
        reason: '状态点在前，随手记蓝点在后，同轨并排',
      );

      // 19 日：有随手记但没有安排 → 只有主蓝点。
      expect(
        find.byKey(const ValueKey('plan-day-dot-2026-11-19')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('plan-day-note-2026-11-19')),
        findsOneWidget,
      );

      // 20 日：无任何状态 → 底部槽仍恒定占位。
      expect(
        find.byKey(const ValueKey('plan-day-note-2026-11-20')),
        findsNothing,
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('plan-day-2026-11-19')))
            .height,
        tester
            .getSize(find.byKey(const ValueKey('plan-day-2026-11-20')))
            .height,
        reason: '无外框的两种格态必须等高',
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('plan-day-2026-11-18')))
            .height,
        closeTo(
          tester
              .getSize(find.byKey(const ValueKey('plan-day-2026-11-19')))
              .height,
          4.5,
        ),
        reason: '今天只多出选中外框的内缩',
      );
      expect(find.text('今'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('全部完成画实心点，不再使用检查勾图标', (tester) async {
      useTestView(tester, const Size(420, 1400));
      final schedule = scheduleOn('s20', '已完成', DateTime.utc(2026, 11, 20, 3));
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: PlanCalendarView(
              repository: _ReadOnlyScheduleRepository.withCompletion([
                schedule,
              ], completedId: schedule.id),
              goals: const <Goal>[],
              displayTimeZoneId: 'Asia/Shanghai',
              now: () => DateTime.utc(2026, 11, 18, 2),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final solid = find.byKey(const ValueKey('plan-day-complete-2026-11-20'));
      expect(solid, findsOneWidget);
      expect(
        tester.widget<PactaCalendarMicroDot>(solid).style,
        PactaCalendarMicroDotStyle.solid,
      );
      expect(tester.getSize(solid), const Size(5.5, 5.5));
      expect(
        find.byKey(const ValueKey('plan-day-check-2026-11-20')),
        findsNothing,
      );
      expect(find.byIcon(Icons.check), findsNothing);
    });

    testWidgets('随手记区默认收起，点开后展开输入、标签与保存', (tester) async {
      useTestView(tester, const Size(420, 1600));
      final notes = _FakeQuickNoteRepository();
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: PlanCalendarView(
              repository: _ReadOnlyScheduleRepository(const <Schedule>[]),
              goals: const <Goal>[],
              displayTimeZoneId: 'Asia/Shanghai',
              quickNoteRepository: notes,
              now: () => DateTime.utc(2026, 11, 18, 2),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('plan-quick-notes')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('plan-quick-note-pill')),
        findsOneWidget,
      );
      expect(find.text('记一句此刻的想法、情绪或小事…'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('plan-quick-note-editor')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('plan-quick-note-pill')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('plan-quick-note-editor')),
        findsOneWidget,
      );
      for (final tag in QuickNoteTag.values) {
        final chip = find.byKey(
          ValueKey('plan-quick-note-tag-${tag.storageValue}'),
        );
        expect(chip, findsOneWidget);
        expect(tester.widget<ChoiceChip>(chip).selected, isFalse);
      }
      final save = find.byKey(const ValueKey('plan-quick-note-save'));
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.enterText(
        find.byKey(const ValueKey('plan-quick-note-field')),
        '今天状态不错',
      );
      await tester.pump();
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      await tester.tap(find.byKey(const ValueKey('plan-quick-note-tag-mood')));
      await tester.pump();
      expect(
        tester
            .widget<ChoiceChip>(
              find.byKey(const ValueKey('plan-quick-note-tag-mood')),
            )
            .selected,
        isTrue,
      );
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(notes.notes.single.dateKey, '2026-11-18');
      expect(notes.notes.single.text, '今天状态不错');
      expect(notes.notes.single.tag, QuickNoteTag.mood);
      expect(
        find.byKey(const ValueKey('plan-quick-note-editor')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('plan-quick-note-pill')),
        findsOneWidget,
      );
      expect(find.text('今天状态不错'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('plan-day-note-2026-11-18')),
        findsOneWidget,
        reason: '保存后日格立即出现主蓝点',
      );
    });
  });
}

/// 统计一个作用域里日格外框层（[Ink] 上的描边）数量。
///
/// 微点空心环也带描边，但它不是日格外框；这里只数承载背景与描边的 Ink 层，
/// 以守住“日格只允许一层等大外框”。
int _borderLayers(WidgetTester tester, Finder scope) {
  final inks = find.descendant(of: scope, matching: find.byType(Ink));
  var count = 0;
  for (final element in inks.evaluate()) {
    final decoration = (element.widget as Ink).decoration;
    if (decoration is BoxDecoration && decoration.border != null) count += 1;
  }
  return count;
}

/// 微点本体（不含 1dp 对比托底）的视觉尺寸。
Size _microDotGlyphSize(WidgetTester tester, Finder dot) => tester.getSize(
  find.descendant(of: dot, matching: find.byType(Container)).last,
);

class _FakeQuickNoteRepository implements QuickNoteRepository {
  final List<QuickNote> notes = <QuickNote>[];
  var _sequence = 0;

  @override
  Future<QuickNote> create({
    required String dateKey,
    required String text,
    QuickNoteTag? tag,
  }) async {
    final timestamp = DateTime.utc(2026, 11, 18, 2, _sequence++);
    final note = QuickNote(
      id: 'note-${notes.length}',
      dateKey: dateKey,
      text: text.trim(),
      tag: tag,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
    notes.add(note);
    return note;
  }

  @override
  Future<void> delete(String noteId) async {
    notes.removeWhere((note) => note.id == noteId);
  }

  @override
  Future<List<QuickNote>> listByDateRange({
    required String fromDateKey,
    required String toDateKey,
  }) async => [
    for (final note in notes)
      if (note.dateKey.compareTo(fromDateKey) >= 0 &&
          note.dateKey.compareTo(toDateKey) <= 0)
        note,
  ];

  @override
  Future<QuickNote> update(
    String noteId, {
    String? text,
    Object? tag = _unchangedFakeTag,
  }) async {
    final index = notes.indexWhere((note) => note.id == noteId);
    final current = notes[index];
    final updated = QuickNote(
      id: current.id,
      dateKey: current.dateKey,
      text: text?.trim() ?? current.text,
      tag: identical(tag, _unchangedFakeTag)
          ? current.tag
          : tag as QuickNoteTag?,
      createdAt: current.createdAt,
      updatedAt: current.updatedAt.add(const Duration(seconds: 1)),
    );
    notes[index] = updated;
    return updated;
  }
}

const _unchangedFakeTag = Object();

class _ReadOnlyFocusRepository extends UnavailableFocusRepository {
  _ReadOnlyFocusRepository({required this.seconds});

  final Map<int, int> seconds;

  @override
  Stream<FocusMonthMetrics> watchMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  }) {
    final start = DateTime.utc(month.year, month.month);
    final count = DateTime.utc(start.year, start.month + 1, 0).day;
    final days = [
      for (var day = 1; day <= count; day++)
        FocusActivityDay(
          date: DateTime.utc(start.year, start.month, day),
          activeSeconds: seconds[day] ?? 0,
        ),
    ];
    return Stream.value(
      FocusMonthMetrics(
        displayTimeZoneId: timeZoneId,
        month: start,
        days: days,
        totalActiveSeconds: days.fold(0, (sum, day) => sum + day.activeSeconds),
        activeDayCount: days.where((day) => day.activeSeconds > 0).length,
      ),
    );
  }
}

class _ReadOnlyNationalFocusRepository
    extends UnavailableNationalFocusRepository {
  _ReadOnlyNationalFocusRepository({required this.failures});

  final List<NationalFocusFailure> failures;

  @override
  Stream<List<NationalFocusCard>> watchTreeCards() =>
      Stream.value(const <NationalFocusCard>[]);

  @override
  Stream<List<NationalFocusFailure>> watchFailures() => Stream.value(failures);

  @override
  Future<void> settleDueCheckpoints() async {}
}

class _ReadOnlyLightingRepository
    implements NationalFocusLightingLogRepository {
  _ReadOnlyLightingRepository(this.logs);

  final List<NationalFocusLightingLog> logs;

  @override
  Future<NationalFocusLightingLog> append({
    required String cardId,
    DateTime? litAt,
  }) => throw UnimplementedError();

  @override
  Future<List<NationalFocusLightingLog>> listByDateRange({
    required String fromDateKey,
    required String toDateKey,
  }) async => logs;

  @override
  Stream<List<NationalFocusLightingLog>> watchByDateRange({
    required String fromDateKey,
    required String toDateKey,
  }) => Stream.value(logs);
}

class _ReadOnlyScheduleRepository extends UnavailableScheduleRepository {
  _ReadOnlyScheduleRepository(this.rows, {this.completedIds = const {}});

  factory _ReadOnlyScheduleRepository.withCompletion(
    List<Schedule> rows, {
    required String completedId,
  }) => _ReadOnlyScheduleRepository(rows, completedIds: {completedId});

  final List<Schedule> rows;
  final Set<String> completedIds;

  Schedule _withCompletion(Schedule schedule) =>
      completedIds.contains(schedule.id)
      ? Schedule(
          id: schedule.id,
          title: schedule.title,
          startsAt: schedule.startsAt,
          endsAt: schedule.endsAt,
          createdAt: schedule.createdAt,
          updatedAt: schedule.updatedAt,
          isCompleted: true,
        )
      : schedule;

  @override
  Stream<List<Schedule>> watchSchedules({DateTime? from, DateTime? to}) =>
      Stream.value([for (final row in rows) _withCompletion(row)]);
}
