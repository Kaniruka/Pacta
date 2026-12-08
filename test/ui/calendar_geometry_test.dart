import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/board/board_calendar_controller.dart';
import 'package:pacta/src/board/focus_national_calendar_card.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/plan/plan_calendar_view.dart';
import 'package:pacta/src/profile/profile_models.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/theme/pacta_calendar_colors.dart';
import 'package:pacta/src/theme/pacta_surfaces.dart';
import 'package:pacta/src/ui/pacta_calendar_day_cell.dart';
import 'package:pacta/src/ui/pacta_focus_heat_legend.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/plan_navigation.dart';
import '../support/test_database.dart';

BoardCalendarController _boardController({
  required FocusRepository focus,
  required NationalFocusRepository national,
  ScheduleRepository? schedules,
  required String zone,
  required DateTime Function() now,
}) => BoardCalendarController(
  profileRepository: _ZoneProfileRepository(zone),
  taskRepository: const UnavailableTaskRepository(),
  focusRepository: focus,
  nationalFocusRepository: national,
  scheduleRepository: schedules,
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

/// 日历与热力月历的几何与三层语义守卫：
/// 1. 业务底色、描边与「今」微字三层解耦，绝不出现双层内框或填充胶囊；
/// 2. 320dp × 2.0 字号窄格零溢出、无重叠；
/// 3. 同行不同格态的数字垂直中心齐平、底部指示轨恒定存在；
/// 4. 计划日历与看板热力月历共用同一套日格几何与中性底块。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('日历三层独立语义与窄格边界', () {
    testWidgets('今天且选中只有一层 2dp 主蓝描边，业务底色不被覆写', (tester) async {
      final colors = PactaCalendarColors.light;
      final backgrounds = <Color>[
        colors.hasPlansBackground,
        colors.allCompleteBackground,
        colors.holidayBackground,
        colors.heat2Background,
      ];
      // 三种状态各自成立：只选中、只今天、今天且选中。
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
          expect(
            _borderLayers(tester, scope),
            1,
            reason: '只允许一层等大外框（selected=$selected today=$today）',
          );
          expect(
            find.descendant(of: scope, matching: find.text('今')),
            today ? findsOneWidget : findsNothing,
            reason: '今天用独立角标表达，与描边解耦',
          );
        }
      }
      // 无业务底色时也不允许出现第二层内框。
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
      expect(
        _hasKeyContaining(tester, 'plan-day-selected-ring'),
        isFalse,
        reason: '双层 plan-day-selected-ring 框必须彻底消失',
      );
    });

    testWidgets('计划日历、看板热力月历与融合卡片今天格都是单层描边加独立今角标', (tester) async {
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
        // 计划日历：今天默认选中，有安排则保留柔和黄底。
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
        final planDecoration =
            tester
                    .widget<Ink>(
                      find
                          .descendant(of: planCell, matching: find.byType(Ink))
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        expect(
          planDecoration.color,
          colors.hasPlansBackground,
          reason: '有安排的底色不被选中蓝覆写',
        );
        expect((planDecoration.border! as Border).top.width, 2);
        expect(_borderLayers(tester, planCell), 1);
        expect(
          find.descendant(of: planCell, matching: find.text('今')),
          findsOneWidget,
        );
        expect(_todayLabelBackdrops(tester), 0, reason: '计划日历的今字不得被填充胶囊包住');

        // 融合卡片：同一格同样是单层描边 + 今角标 + 热力底色。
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
        final boardDecoration =
            tester
                    .widget<Ink>(
                      find
                          .descendant(of: boardCell, matching: find.byType(Ink))
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        expect(boardDecoration.color, colors.heat1Background);
        expect((boardDecoration.border! as Border).top.width, 2);
        expect(_borderLayers(tester, boardCell), 1);
        expect(
          find.descendant(of: boardCell, matching: find.text('今')),
          findsOneWidget,
        );
        expect(_todayLabelBackdrops(tester), 0, reason: '融合看板的今字不得被填充胶囊包住');
        expect(_hasKeyContaining(tester, 'plan-day-selected-ring'), isFalse);

        // 历史日期没有失败记录时必须显示未知，不推断为已完成。
        await tester.tap(find.byKey(const ValueKey('board-focus-day-9')));
        await tester.pumpAndSettle();
        expect(find.text('11月9日'), findsOneWidget);
        expect(find.text('未知'), findsOneWidget);
        expect(find.text('全点亮'), findsNothing);
        expect(find.text('有失败记录'), findsNothing);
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

    // 320dp × textScaler 2.0：'今' 角标必须自己收紧并二次缩放，绝不把右上角
    // 标记挤出 32.3dp 窄格。
    testWidgets('320dp 与 2.0 字号下今字与右上角标记同排零溢出且不重叠', (tester) async {
      useTestView(tester, const Size(320, 568));
      final colors = PactaCalendarColors.light;
      final markers = <(String, Widget)>[
        (
          'dot',
          ExcludeSemantics(
            child: Container(
              key: const ValueKey('guard-marker-dot'),
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.heat2Foreground,
              ),
            ),
          ),
        ),
        (
          'check',
          ExcludeSemantics(
            child: Icon(
              Icons.check,
              key: const ValueKey('guard-marker-check'),
              size: 10,
              color: colors.heat2Foreground,
            ),
          ),
        ),
      ];

      Future<void> pumpCell({
        required double width,
        required bool today,
        required Widget? marker,
        required double textScale,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: pactaTheme(Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: PactaCalendarDayBox(
                    cellKey: const ValueKey('guard-cell'),
                    dayNumber: '15',
                    today: today,
                    foregroundColor: colors.heat2Foreground,
                    topRightMarker: marker,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      // 32.3dp 是实机日志里的真实约束，38dp 是紧凑七列的量级。
      for (final width in <double>[32.3, 38]) {
        for (final (name, marker) in markers) {
          await pumpCell(
            width: width,
            today: true,
            marker: marker,
            textScale: 2.0,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: '${width}dp 宽 + $name 标记在 2.0 字号下不允许溢出',
          );
          final cell = tester.getRect(find.byKey(const ValueKey('guard-cell')));
          final label = _todayBadgeRect(tester);
          final topBar = tester.getRect(
            find
                .descendant(
                  of: find.byKey(const ValueKey('guard-cell')),
                  matching: find.byType(Row),
                )
                .first,
          );
          final markerRect = tester.getRect(
            find.byKey(ValueKey('guard-marker-$name')),
          );
          for (final rect in <Rect>[label, markerRect]) {
            expect(
              rect.left,
              greaterThanOrEqualTo(cell.left - 0.01),
              reason: '$name：不得越过格子左边界',
            );
            expect(
              rect.right,
              lessThanOrEqualTo(cell.right + 0.01),
              reason: '$name：不得越过格子右边界（右溢回归）',
            );
            expect(rect.top, greaterThanOrEqualTo(cell.top - 0.01));
            expect(rect.bottom, lessThanOrEqualTo(cell.bottom + 0.01));
          }
          expect(
            label.height,
            lessThanOrEqualTo(12.01),
            reason: '$name：今字仍须收在 12dp 顶栏内',
          );
          expect(
            topBar.contains(label.center),
            isTrue,
            reason: '$name：今字完整落在顶栏里，不放大的同时也不被裁切',
          );
          expect(
            _todayLabelBackdrops(tester),
            0,
            reason: '$name：今字不再有胶囊底衬，量到的就是字形本身',
          );
          expect(
            label.overlaps(markerRect),
            isFalse,
            reason: '$name：今字与右上角标记不得重叠',
          );
          expect(
            label.right,
            lessThanOrEqualTo(markerRect.left + 0.01),
            reason: '$name：今字必须整体位于标记左侧',
          );
        }

        // 只有今字、没有标记：整格宽度都归它，同样不得溢出。
        await pumpCell(width: width, today: true, marker: null, textScale: 2.0);
        expect(tester.takeException(), isNull);
        final bareCell = tester.getRect(
          find.byKey(const ValueKey('guard-cell')),
        );
        final bareBadge = _todayBadgeRect(tester);
        expect(bareBadge.left, greaterThanOrEqualTo(bareCell.left - 0.01));
        expect(bareBadge.right, lessThanOrEqualTo(bareCell.right + 0.01));
      }

      // 1.0 字号下四种组合的视觉位置完全不变：今字贴左内边距，标记贴右。
      for (final today in <bool>[true, false]) {
        for (final (name, marker) in <(String, Widget?)>[
          ...markers,
          ('none', null),
        ]) {
          await pumpCell(
            width: 38,
            today: today,
            marker: marker,
            textScale: 1.0,
          );
          expect(tester.takeException(), isNull);
          final row = tester.getRect(
            find
                .descendant(
                  of: find.byKey(const ValueKey('guard-cell')),
                  matching: find.byType(Row),
                )
                .first,
          );
          if (today) {
            expect(
              _todayBadgeRect(tester).left,
              closeTo(row.left, 0.01),
              reason: 'today=$today/$name：今字仍贴顶栏左端',
            );
          } else {
            expect(find.text('今'), findsNothing);
          }
          if (marker == null) {
            expect(find.byKey(ValueKey('guard-marker-$name')), findsNothing);
          } else {
            expect(
              tester.getRect(find.byKey(ValueKey('guard-marker-$name'))).right,
              closeTo(row.right, 0.01),
              reason: 'today=$today/$name：右上角标记仍贴顶栏右端',
            );
          }
        }
      }
    });

    testWidgets('320dp 七列 38dp 紧凑网格行在 2.0 字号下零溢出', (tester) async {
      useTestView(tester, const Size(320, 568));
      final colors = PactaCalendarColors.light;
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Scaffold(
            body: Center(
              child: KeyedSubtree(
                key: const ValueKey('guard-grid-row'),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var day = 1; day <= 7; day++)
                      SizedBox(
                        width: 38,
                        child: PactaCalendarDayBox(
                          cellKey: ValueKey('guard-grid-day-$day'),
                          dayNumber: '$day',
                          today: day == 4,
                          foregroundColor: colors.heat2Foreground,
                          topRightMarker: day == 4
                              ? ExcludeSemantics(
                                  child: Container(
                                    key: const ValueKey('guard-grid-marker'),
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: colors.heat2Foreground,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '七列密集行在 2.0 字号下不得溢出');
      final row = tester.getRect(find.byKey(const ValueKey('guard-grid-row')));
      expect(row.width, closeTo(7 * 38, 0.01));
      Rect? previous;
      for (var day = 1; day <= 7; day++) {
        final rect = tester.getRect(
          find.byKey(ValueKey('guard-grid-day-$day')),
        );
        expect(rect.width, closeTo(38, 0.01));
        expect(rect.left, greaterThanOrEqualTo(row.left - 0.01));
        expect(rect.right, lessThanOrEqualTo(row.right + 0.01));
        if (previous != null) {
          expect(rect.left, closeTo(previous.right, 0.01), reason: '格子之间不重叠');
        }
        previous = rect;
      }
      final todayCell = tester.getRect(
        find.byKey(const ValueKey('guard-grid-day-4')),
      );
      final label = _todayBadgeRect(tester);
      final marker = tester.getRect(
        find.byKey(const ValueKey('guard-grid-marker')),
      );
      for (final rect in <Rect>[label, marker]) {
        expect(rect.left, greaterThanOrEqualTo(todayCell.left - 0.01));
        expect(rect.right, lessThanOrEqualTo(todayCell.right + 0.01));
      }
      final topBar = tester.getRect(
        find
            .descendant(
              of: find.byKey(const ValueKey('guard-grid-day-4')),
              matching: find.byType(Row),
            )
            .first,
      );
      expect(topBar.contains(label.center), isTrue);
      expect(_todayLabelBackdrops(tester), 0);
      expect(label.overlaps(marker), isFalse, reason: '今字与圆点不得重叠');
      expect(label.right, lessThanOrEqualTo(marker.left + 0.01));
    });

    testWidgets('暗色 0 档图例与卡片面可辨识，五档色块带 1dp 细描边', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.dark),
          home: const Scaffold(body: Center(child: PactaFocusHeatLegend())),
        ),
      );
      await tester.pumpAndSettle();

      final theme = Theme.of(tester.element(find.byType(PactaFocusHeatLegend)));
      final dark = PactaCalendarColors.dark;
      expect(
        (dark.heat0Background.computeLuminance() -
                PactaSurfaces.dark.card.computeLuminance())
            .abs(),
        greaterThanOrEqualTo(0.012),
        reason: '暗色 0 档格底必须比卡片面亮一个可感知档位',
      );
      for (var level = 0; level <= 4; level++) {
        final swatch = tester.widget<Container>(
          find.byKey(ValueKey('pacta-heat-legend-$level')),
        );
        final decoration = swatch.decoration! as BoxDecoration;
        final border = decoration.border! as Border;
        expect(border.top.width, 1);
        expect(
          border.top.color,
          theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
          reason: '第 $level 档色块靠细描边从图例底色上分离',
        );
      }
    });
  });

  group('去胶囊今字与底部固定指示轨', () {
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

    Schedule scheduleOn(String id, String title, DateTime startsAt) => Schedule(
      id: id,
      title: title,
      startsAt: startsAt,
      endsAt: startsAt.add(const Duration(hours: 1)),
      createdAt: DateTime.utc(2026, 9, 1),
      updatedAt: DateTime.utc(2026, 9, 1),
      isCompleted: false,
    );

    // 5 种格态同屏：12 深绿+失败、14 灰蓝+失败、16 双态、18 今天+专注+安排、
    // 19 纯安排；17 是无状态对照日。16..20 同行，14 在上一行。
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
                    failureOn(DateTime.utc(2026, 11, 14, 4), 'f14'),
                    failureOn(DateTime.utc(2026, 11, 16, 4), 'f16'),
                    failureOn(DateTime.utc(2026, 11, 20, 4), 'f20'),
                  ],
                ),
                schedules: _ReadOnlyScheduleRepository([
                  scheduleOn('s16', '周会', DateTime.utc(2026, 11, 16, 4)),
                  scheduleOn('s18', '与设计评审', DateTime.utc(2026, 11, 18, 3)),
                  scheduleOn('s19', '复盘', DateTime.utc(2026, 11, 19, 3)),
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

    testWidgets('看板热力月历与计划日历的今字都不再有填充胶囊', (tester) async {
      useTestView(tester, const Size(360, 1400));
      await tester.pumpWidget(board());
      await tester.pumpAndSettle();
      expect(find.text('今'), findsOneWidget);
      expect(
        _todayLabelBackdrops(tester),
        0,
        reason: '看板热力月历：今字之上不得出现带填充色的 Container/DecoratedBox',
      );
      expect(
        tester.widget<Text>(find.text('今')).style?.color,
        colors.heat3Foreground,
        reason: '深绿 heat3 上的今字用白色业务前景，而不是蓝字配绿底',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: PlanCalendarView(
              repository: _ReadOnlyScheduleRepository([
                scheduleOn('plan-s15', '今日安排', DateTime.utc(2026, 11, 15, 3)),
              ]),
              goals: const <Goal>[],
              displayTimeZoneId: zone,
              now: () => DateTime.utc(2026, 11, 15, 2),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('今'), findsOneWidget);
      expect(
        _todayLabelBackdrops(tester),
        0,
        reason: '计划日历：今字之上不得出现带填充色的 Container/DecoratedBox',
      );
      expect(
        tester.widget<Text>(find.text('今')).style?.color,
        colors.hasPlansForeground,
        reason: '柔和黄有安排底上的今字用该底色的高对比前景',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('同行四种格态的日期数字垂直中心严格对齐，没有上下跳动', (tester) async {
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

      // 16..20 在同一行：16 双态、17 无状态、18 今天、19 纯安排、20 纯失败。
      final centers = {
        for (final day in [16, 17, 18, 19, 20]) day: numberCenterDy(day),
      };
      final lowest = centers.values.reduce((a, b) => a < b ? a : b);
      final highest = centers.values.reduce((a, b) => a > b ? a : b);
      expect(
        highest - lowest,
        lessThanOrEqualTo(0.5),
        reason: '四种格态的数字中心必须严格齐平：$centers',
      );

      // 底部轨道恒定存在：无状态日的格子高度与双态日完全一致。
      final heights = {
        for (final day in [16, 17, 18, 19, 20])
          day: tester
              .getRect(find.byKey(ValueKey('board-focus-day-$day')))
              .height,
      };
      final staticHeights = {
        for (final day in [16, 17, 19, 20]) heights[day]!,
      };
      expect(
        staticHeights.length,
        1,
        reason:
            '指示轨恒定保留，无状态/纯安排/纯失败/双态格子高度不得随状态变化：'
            '$heights',
      );
      expect(
        (heights[18]! - staticHeights.first).abs(),
        lessThanOrEqualTo(4.5),
        reason: '今天只多出 1.5dp 外框的 4dp 内缩，不额外撑高内容：$heights',
      );
    });

    testWidgets('双态日微点与细杠同轨并排、互不重叠且仍只有一层描边', (tester) async {
      useTestView(tester, const Size(360, 1400));
      await tester.pumpWidget(board());
      await tester.pumpAndSettle();

      final cell = find.byKey(const ValueKey('board-focus-day-16'));
      await tester.tap(cell);
      await tester.pumpAndSettle();
      final number = tester.getRect(
        find.descendant(of: cell, matching: find.text('16')),
      );
      final dot = tester.getRect(
        find.byKey(const ValueKey('board-focus-schedule-dot-16')),
      );
      final bar = tester.getRect(
        find.byKey(const ValueKey('board-focus-failure-dot-16')),
      );
      expect(dot.width, closeTo(dot.height, 0.01), reason: '安排点是等宽高微点');
      expect(bar.width, greaterThan(bar.height), reason: '国策失败是横向细短杠');
      expect(dot.overlaps(bar), isFalse, reason: '微点与细杠不得重叠');
      expect(dot.right, lessThanOrEqualTo(bar.left + 0.01));
      for (final rect in [dot, bar]) {
        expect(
          rect.top,
          greaterThanOrEqualTo(number.bottom - 0.01),
          reason: '所有底部标记都在日期数字下方',
        );
      }
      expect(_borderLayers(tester, cell), 1, reason: '双态日仍只有一层等大外框');
      expect(_todayLabelBackdrops(tester), 0, reason: '底部标记不得把今字包回胶囊');

      // 14 在 heat0 上不需要托底；12 在 heat3 上必须有半透托底。
      expect(
        find.byKey(const ValueKey('board-focus-failure-halo-14')),
        findsNothing,
      );
      final halo = find.byKey(const ValueKey('board-focus-failure-halo-12'));
      expect(halo, findsOneWidget, reason: '深绿底上的珊瑚红细杠需要隔离托底');
      final haloDecoration =
          tester.widget<Container>(halo).decoration! as BoxDecoration;
      expect(
        haloDecoration.border,
        isNull,
        reason: '托底只能填充：加 border 会打破单层描边守卫',
      );
      expect(
        _borderLayers(tester, find.byKey(const ValueKey('board-focus-day-12'))),
        0,
        reason: '光晕托底不得带回第二层描边',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('今字按底色自适应取色：heat0/无底色用 todayLabelColor，业务底用前景', (tester) async {
      final cases = <(String, Color?, Color, Color)>[
        ('无底色', null, colors.heat0Foreground, colors.todayLabelColor),
        (
          'heat0',
          colors.heat0Background,
          colors.heat0Foreground,
          colors.todayLabelColor,
        ),
        (
          'heat3',
          colors.heat3Background,
          colors.heat3Foreground,
          colors.heat3Foreground,
        ),
        (
          'hasPlans',
          colors.hasPlansBackground,
          colors.hasPlansForeground,
          colors.hasPlansForeground,
        ),
      ];
      for (final (name, background, foreground, expected) in cases) {
        await tester.pumpWidget(
          MaterialApp(
            theme: pactaTheme(Brightness.light),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 64,
                  child: PactaCalendarDayBox(
                    cellKey: ValueKey('phase4-cell-$name'),
                    dayNumber: '15',
                    today: true,
                    backgroundColor: background,
                    foregroundColor: foreground,
                    centerTodayLabel: true,
                    reserveBottomSlot: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.text('今')).style?.color,
          expected,
          reason: '$name：今字颜色必须自适应底色',
        );
        expect(
          _borderLayers(tester, find.byKey(ValueKey('phase4-cell-$name'))),
          1,
        );
        expect(_todayLabelBackdrops(tester), 0, reason: '$name：今字不带胶囊');
      }
    });
  });

  group('计划日历与看板热力月历共用日格几何', () {
    testWidgets('计划日历所有日格启用居中今字与底部指示轨，普通日取 heat0 中性底块', (tester) async {
      useTestView(tester, const Size(360, 1200));
      final colors = PactaCalendarColors.light;
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: PlanCalendarView(
              // 无任何安排：整月都必须是普通日，才量得到「今天也不覆写底块」。
              repository: _ReadOnlyScheduleRepository(const <Schedule>[]),
              goals: const <Goal>[],
              displayTimeZoneId: 'Asia/Shanghai',
              now: () => DateTime.utc(2026, 11, 18, 2),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final boxes = tester
          .widgetList<PactaCalendarDayBox>(find.byType(PactaCalendarDayBox))
          .toList();
      expect(boxes, isNotEmpty, reason: '11 月网格必须渲染出日格');
      for (final box in boxes) {
        expect(
          box.centerTodayLabel,
          isTrue,
          reason: '每个日格的「今」都居中置顶，与看板热力月历同一套几何',
        );
        expect(
          box.reserveBottomSlot,
          isTrue,
          reason: '底部 8dp 指示轨恒定保留，日期数字不会因状态上下跳动',
        );
      }
      final neutral = boxes.firstWhere((box) => box.dayNumber == '17');
      expect(neutral.backgroundColor, colors.heat0Background);
      final today = boxes.firstWhere((box) => box.dayNumber == '18');
      expect(today.today, isTrue);
      expect(today.backgroundColor, colors.heat0Background);
      expect(tester.takeException(), isNull);
    });
  });
}

/// 统计一个作用域里所有携带描边的装饰层数量（Ink / DecoratedBox / Container）。
int _borderLayers(WidgetTester tester, Finder scope) {
  final everything = find.descendant(
    of: scope,
    matching: find.byWidgetPredicate((_) => true),
  );
  var count = 0;
  for (final element in everything.evaluate()) {
    final widget = element.widget;
    Decoration? decoration;
    if (widget is Ink) {
      decoration = widget.decoration;
    } else if (widget is DecoratedBox) {
      decoration = widget.decoration;
    } else if (widget is Container) {
      decoration = widget.decoration;
    }
    if (decoration is BoxDecoration && decoration.border != null) count += 1;
  }
  return count;
}

/// 取出 '今' 微字的视觉矩形，用于窄格边界断言。
Rect _todayBadgeRect(WidgetTester tester) => tester.getRect(find.text('今'));

/// 整棵树里是否存在包含指定片段的 Key（例如已废弃的 plan-day-selected-ring-*）。
bool _hasKeyContaining(WidgetTester tester, String fragment) {
  for (final element in find.byWidgetPredicate((_) => true).evaluate()) {
    final key = element.widget.key;
    if (key == null) continue;
    if (key.toString().contains(fragment)) return true;
  }
  return false;
}

/// '今' 与格子之间带填充色的 Container / DecoratedBox 数量（去胶囊守卫）。
int _todayLabelBackdrops(WidgetTester tester) {
  final filled = find.ancestor(
    of: find.text('今'),
    matching: find.byWidgetPredicate((widget) {
      if (widget is Container) {
        if (widget.color != null) return true;
        final decoration = widget.decoration;
        return decoration is BoxDecoration && decoration.color != null;
      }
      if (widget is DecoratedBox) {
        final decoration = widget.decoration;
        return decoration is BoxDecoration && decoration.color != null;
      }
      return false;
    }),
  );
  return filled.evaluate().length;
}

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

class _ReadOnlyScheduleRepository extends UnavailableScheduleRepository {
  _ReadOnlyScheduleRepository(this.rows);

  final List<Schedule> rows;

  @override
  Stream<List<Schedule>> watchSchedules({DateTime? from, DateTime? to}) =>
      Stream.value(rows);
}
