import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/profile/profile_models.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_database.dart' show PactaDatabase;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/theme/pacta_spacing.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';
import 'package:pacta/src/ui/pacta_page_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';
import '../support/test_database.dart';

/// 看板 360dp 七列零裁切、日期详情分区与置顶目标卡槽对称性守卫。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  NationalFocusCard boardCard(
    String id,
    String name,
    NationalFocusCardState state,
  ) => NationalFocusCard(
    id: id,
    name: name,
    triggerCondition: '打开待办清单',
    action: '坐到书桌前先写下今天的第一步。',
    isInTree: true,
    state: state,
    createdAt: DateTime.utc(2026, 11, 18, 1),
    updatedAt: DateTime.utc(2026, 11, 18, 1),
    currentConsecutiveDays: 0,
    bestConsecutiveDays: 0,
  );

  List<NationalFocusCard> treeCards() => [
    boardCard('board-lit', '根国策', NationalFocusCardState.lit),
    boardCard(
      'board-pending',
      '开始前写第一步',
      NationalFocusCardState.pendingTodayConfirmation,
    ),
    boardCard('board-out', '清理桌面', NationalFocusCardState.extinguished),
  ];

  testWidgets('360x800 下七列零裁切、无置顶区块、唯一月份与安排内联', (tester) async {
    useTestView(tester, const Size(360, 800));
    final fixture = await _BoardLayoutFixture.create(cards: treeCards());
    try {
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();

      final cardFinder = find.byKey(
        const ValueKey('board-focus-national-card'),
      );
      expect(cardFinder, findsOneWidget);
      final cardRect = tester.getRect(cardFinder);
      final headerRect = tester.getRect(find.byType(PactaPageHeader));

      expect(cardRect.left, greaterThanOrEqualTo(0));
      expect(cardRect.right, lessThanOrEqualTo(360));
      expect(cardRect.width, greaterThan(300));

      // 无置顶目标：整块「置顶目标」与空置顶文案都不渲染，融合卡紧贴页头。
      expect(find.text('置顶目标'), findsNothing);
      expect(find.text('还没有置顶目标'), findsNothing);
      expect(cardRect.top, greaterThanOrEqualTo(headerRect.bottom - 0.01));
      expect(
        cardRect.top - headerRect.bottom,
        lessThanOrEqualTo(24),
        reason: '无置顶目标时融合卡直接位于 PactaPageHeader 下方',
      );

      // 星期表头「一..日」7 个文字矩形都在卡片左右边界内。
      for (final label in ['一', '二', '三', '四', '五', '六', '日']) {
        final rect = tester.getRect(
          find.descendant(of: cardFinder, matching: find.text(label)),
        );
        expect(
          rect.left,
          greaterThanOrEqualTo(cardRect.left),
          reason: '星期 $label 左缘不越界',
        );
        expect(
          rect.right,
          lessThanOrEqualTo(cardRect.right),
          reason: '星期 $label 右缘不越界',
        );
      }

      // 1..30 全部日格与每个周日（第 7 列）都完整落在卡片内。
      for (var day = 1; day <= 30; day++) {
        final cell = find.byKey(ValueKey('board-focus-day-$day'));
        expect(cell, findsOneWidget, reason: '11 月 $day 日格必须渲染');
        final rect = tester.getRect(cell);
        expect(
          rect.left,
          greaterThanOrEqualTo(cardRect.left),
          reason: '$day 日左缘不越界',
        );
        expect(
          rect.right,
          lessThanOrEqualTo(cardRect.right),
          reason: '$day 日右缘不越界',
        );
        expect(rect.width, greaterThanOrEqualTo(36), reason: '$day 日命中区不被压窄');
      }
      for (final sunday in [1, 8, 15, 22, 29]) {
        final rect = tester.getRect(
          find.byKey(ValueKey('board-focus-day-$sunday')),
        );
        expect(
          rect.right,
          greaterThan(cardRect.right - 48),
          reason: '周日 $sunday 贴着卡片右缘，而不是被挤到左边留白',
        );
        expect(find.text('$sunday'), findsOneWidget);
      }

      // 卡片内部不存在横向 Scrollable。
      expect(
        find.descendant(
          of: cardFinder,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                (widget.axisDirection == AxisDirection.right ||
                    widget.axisDirection == AxisDirection.left),
          ),
        ),
        findsNothing,
        reason: '热力月历内部不允许出现横向滚动条',
      );

      // 年月只在唯一的热力月历切换器里出现一次。
      expect(
        find.byKey(const ValueKey('board-focus-month-entry')),
        findsNothing,
        reason: '卡片顶部不再保留独立月份入口',
      );
      expect(find.text('2026年11月'), findsOneWidget);
      expect(find.textContaining('2026年11月'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('board-focus-previous-month')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('board-focus-next-month')),
        findsOneWidget,
      );

      // 今天已选中：顶部汇总给出三类计数，日期详情不再复述。
      final todayFocus = find.byKey(
        const ValueKey('board-today-national-focus'),
      );
      expect(todayFocus, findsOneWidget);
      for (final label in ['点亮 1', '待确认 1', '熄灭 1']) {
        expect(
          find.descendant(of: todayFocus, matching: find.text(label)),
          findsOneWidget,
          reason: '今日国策状态必须给出 $label',
        );
      }
      final heatTitle = tester.getRect(
        find.descendant(of: cardFinder, matching: find.text('专注热力月历')),
      );
      expect(
        tester.getRect(todayFocus).bottom,
        lessThanOrEqualTo(heatTitle.top),
        reason: '今日国策状态位于热力月历之上',
      );
      for (final duplicated in ['国策记录', '存在已熄灭', '存在待确认', '全点亮', '暂无国策']) {
        expect(
          find.text(duplicated),
          findsNothing,
          reason: '日期详情不再重复输出：$duplicated',
        );
      }
      expect(find.textContaining('点亮 1 · 待确认'), findsNothing);
      expect(find.textContaining('待确认 1 · 熄灭 1'), findsNothing);

      // 今天与今天的热力、安排都直接长在融合卡里。
      expect(find.text('11月18日（今日）'), findsOneWidget);
      expect(find.text('13 分钟'), findsOneWidget);
      expect(find.text('今日安排（1 项）'), findsOneWidget);
      expect(
        find.descendant(of: cardFinder, matching: find.text('与设计评审对齐专注链层级')),
        findsOneWidget,
        reason: '今日安排标题直接呈现在融合卡内',
      );
      expect(
        find.textContaining('项安排'),
        findsNothing,
        reason: '不再有独立的「今天 · X 项安排」顶卡',
      );
      expect(find.textContaining('今天 · '), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      await fixture.dispose(tester);
    }
  });

  testWidgets('日期详情用 PactaSectionHeader 与两块 surfaceContainerLow 容器分区', (
    tester,
  ) async {
    useTestView(tester, const Size(360, 1200));
    final fixture = await _BoardLayoutFixture.create(cards: treeCards());
    try {
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();

      final cardFinder = find.byKey(
        const ValueKey('board-focus-national-card'),
      );
      final header = find.descendant(
        of: cardFinder,
        matching: find.byType(PactaSectionHeader),
      );
      expect(header, findsOneWidget, reason: '日期详情使用共享分区标题组件');
      final headerTitle = find.descendant(
        of: header,
        matching: find.text('日期详情'),
      );
      expect(headerTitle, findsOneWidget);
      final colors = Theme.of(tester.element(headerTitle)).colorScheme;
      expect(
        tester.widget<Text>(headerTitle).style?.color,
        colors.onSurface,
        reason: '融合卡内部标题取中性 onSurface，不与顶栏蓝色动作争抢',
      );

      // 日期副文本在标题右侧同一行，贴右缘但不越过卡片。
      final cardRect = tester.getRect(cardFinder);
      final titleRect = tester.getRect(headerTitle);
      final dateRect = tester.getRect(find.text('11月18日（今日）'));
      expect(dateRect.left, greaterThanOrEqualTo(titleRect.right));
      expect(dateRect.right, lessThanOrEqualTo(cardRect.right));
      expect(dateRect.top, lessThan(titleRect.bottom), reason: '日期与标题同一行');
      expect(dateRect.bottom, greaterThan(titleRect.top));

      // 两块柔和 tonal 容器：底色统一 surfaceContainerLow，各自承担一组内容。
      final durationPanel = find.byKey(
        const ValueKey('board-focus-day-duration-panel'),
      );
      final schedulePanel = find.byKey(
        const ValueKey('board-focus-schedule-panel'),
      );
      for (final panel in [durationPanel, schedulePanel]) {
        expect(panel, findsOneWidget);
        final material = tester.widget<Material>(panel);
        expect(material.color, colors.surfaceContainerLow);
        expect(material.borderRadius, BorderRadius.circular(PactaSpacing.md));
      }
      final durationLabel = find.descendant(
        of: durationPanel,
        matching: find.text('有效专注'),
      );
      expect(durationLabel, findsOneWidget);
      expect(
        find.descendant(
          of: durationPanel,
          matching: find.byKey(const ValueKey('board-focus-day-duration')),
        ),
        findsOneWidget,
      );
      final durationLabelRect = tester.getRect(durationLabel);
      final durationRect = tester.getRect(
        find.byKey(const ValueKey('board-focus-day-duration')),
      );
      expect(
        durationRect.top,
        greaterThan(durationLabelRect.bottom),
        reason: '标签与时长各自成行，不挤成一团',
      );
      expect(durationRect.left, closeTo(durationLabelRect.left, 0.01));

      expect(
        find.descendant(of: schedulePanel, matching: find.text('今日安排（1 项）')),
        findsOneWidget,
      );
      final scheduleTitleRect = tester.getRect(find.text('今日安排（1 项）'));
      final scheduleRowRect = tester.getRect(find.text('与设计评审对齐专注链层级'));
      expect(
        scheduleRowRect.top - scheduleTitleRect.bottom,
        greaterThanOrEqualTo(PactaSpacing.sm - 0.01),
        reason: '标题与日程列表之间留出 8dp 呼吸',
      );
      expect(tester.takeException(), isNull);
    } finally {
      await fixture.dispose(tester);
    }
  });

  testWidgets('有置顶目标时并进融合卡顶槽，热力月历仍在其下', (tester) async {
    useTestView(tester, const Size(360, 1200));
    final fixture = await _BoardLayoutFixture.create(
      cards: treeCards(),
      pinned: true,
    );
    try {
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();

      expect(find.text('还没有置顶目标'), findsNothing);
      expect(find.text('置顶目标（1）'), findsOneWidget);
      expect(
        find.byKey(ValueKey('board-pinned-goal-${fixture.goalId}')),
        findsNothing,
      );
      final pinnedTab = find.byKey(const ValueKey('board-top-slot-pinned'));
      await tester.tap(pinnedTab);
      await tester.pumpAndSettle();

      final pinnedCard = find.byKey(
        ValueKey('board-pinned-goal-${fixture.goalId}'),
      );
      expect(pinnedCard, findsOneWidget);

      final cardRect = tester.getRect(
        find.byKey(const ValueKey('board-focus-national-card')),
      );
      final heatTitle = tester.getRect(
        find.descendant(
          of: find.byKey(const ValueKey('board-focus-national-card')),
          matching: find.text('专注热力月历'),
        ),
      );
      expect(
        tester.getRect(pinnedCard).top,
        greaterThan(cardRect.top),
        reason: '置顶目标在融合卡顶槽内，而不是卡外上方的独立区块',
      );
      expect(
        tester.getRect(pinnedCard).bottom,
        lessThanOrEqualTo(heatTitle.top),
        reason: '顶槽仍在热力月历之上，月历保持首屏主角',
      );
      expect(find.text('2026年11月'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('board-focus-month-entry')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    } finally {
      await fixture.dispose(tester);
    }
  });

  testWidgets('看板置顶目标卡槽上下内边距对称，差值不超过 0.5dp', (tester) async {
    useTestView(tester, const Size(360, 1200));
    final fixture = await _BoardLayoutFixture.create(
      cards: [boardCard('phase6-lit', '根国策', NationalFocusCardState.lit)],
      pinned: true,
      pinnedGoalCount: 2,
    );
    try {
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('board-top-slot-pinned')));
      await tester.pumpAndSettle();

      final surface = tester.getRect(
        find.byKey(const ValueKey('board-top-slot-pinned-surface')),
      );
      final first = tester.getRect(
        find.byKey(
          ValueKey('board-pinned-goal-${fixture.pinnedGoalIds.first}'),
        ),
      );
      final last = tester.getRect(
        find.byKey(ValueKey('board-pinned-goal-${fixture.pinnedGoalIds.last}')),
      );
      final topGap = first.top - surface.top;
      final bottomGap = surface.bottom - last.bottom;
      expect(topGap, greaterThan(0), reason: '首张置顶卡顶部必须留白');
      expect(bottomGap, greaterThan(0), reason: '末张置顶卡底部必须留白');
      expect(
        (topGap - bottomGap).abs(),
        lessThanOrEqualTo(0.5),
        reason: '置顶卡槽上下内边距必须对称（首卡顶距 $topGap、末卡底距 $bottomGap）',
      );
      expect(tester.takeException(), isNull);
    } finally {
      await fixture.dispose(tester);
    }
  });
}

/// 看板布局守卫夹具：真实本地仓储 + 固定上海账号时区 + 国策树夹具。
///
/// 时钟固定为 2026-11-18 02:00Z（上海 10:00），11月1日是周日，因此
/// 1..30 日全部落在同一屏月历内，今天与有安排的周日同时存在。
class _BoardLayoutFixture {
  _BoardLayoutFixture._({
    required this.database,
    required this.tasks,
    required this.focus,
    required this.schedules,
    required this.nationalFocus,
    required this.now,
    required this.goalId,
    required this.pinnedGoalIds,
  });

  static const String user = 'guard-board-layout';

  final PactaDatabase database;
  final LocalTaskRepository tasks;
  final LocalFocusRepository focus;
  final LocalScheduleRepository schedules;
  final _FocusTreeFixtureRepository nationalFocus;
  final DateTime now;
  final String goalId;
  final List<String> pinnedGoalIds;

  static Future<_BoardLayoutFixture> create({
    required List<NationalFocusCard> cards,
    bool pinned = false,
    int pinnedGoalCount = 1,
  }) async {
    final database = openTestDatabase();
    var now = DateTime.utc(2026, 11, 18, 2);
    final tasks = LocalTaskRepository(
      database: database,
      userId: user,
      remote: InMemoryTaskRemote(),
      cloudSyncEnabled: false,
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: user,
      remote: InMemoryFocusRemote(),
      cloudSyncEnabled: false,
      now: () => now,
    );
    final schedules = LocalScheduleRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    final nationalFocus = _FocusTreeFixtureRepository(cards);
    final goals = <Goal>[];
    for (var index = 0; index < pinnedGoalCount; index++) {
      goals.add(
        await tasks.createGoal(
          GoalDraft(
            title: index == 0 ? '把重要的事情向前推进' : '第二个置顶目标',
            classification: TaskClassification.both,
          ),
        ),
      );
    }
    final goal = goals.first;
    final task = await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '写 13 分钟',
        classification: TaskClassification.both,
      ),
    );
    final session = await focus.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 13),
    );
    now = session.endsAt;
    await focus.settleDueSessions();
    if (pinned) {
      for (final pinnedGoal in goals) {
        await tasks.setGoalPinned(pinnedGoal.id, isPinned: true);
      }
    }
    await schedules.createSchedule(
      ScheduleDraft(
        title: '与设计评审对齐专注链层级',
        window: ScheduleWindow.timed(
          startsAt: DateTime.utc(2026, 11, 18, 3),
          endsAt: DateTime.utc(2026, 11, 18, 4),
        ),
        taskId: task.id,
      ),
    );
    await schedules.createSchedule(
      ScheduleDraft(
        title: '周日整理与复盘',
        window: ScheduleWindow.timed(
          startsAt: DateTime.utc(2026, 11, 29, 3),
          endsAt: DateTime.utc(2026, 11, 29, 4),
        ),
      ),
    );
    return _BoardLayoutFixture._(
      database: database,
      tasks: tasks,
      focus: focus,
      schedules: schedules,
      nationalFocus: nationalFocus,
      now: now,
      goalId: goal.id,
      pinnedGoalIds: [for (final pinnedGoal in goals) pinnedGoal.id],
    );
  }

  Widget app() => PactaApp(
    authRepository: FakeAuthRepository()..signedInUser = user,
    taskRepositoryFactory: (_) => tasks,
    focusRepositoryFactory: (_) => focus,
    scheduleRepositoryFactory: (_) => schedules,
    nationalFocusRepositoryFactory: (_) => nationalFocus,
    profileRepositoryFactory: (_) =>
        const _FixedZoneProfileRepository('Asia/Shanghai'),
    displayClock: () => now,
    cloudCheckClock: () => now,
  );

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await nationalFocus.dispose();
    await schedules.dispose();
    await focus.dispose();
    await tasks.dispose();
    await database.close();
  }
}

class _FixedZoneProfileRepository extends UnavailableProfileRepository {
  const _FixedZoneProfileRepository(this.timeZoneId);

  final String? timeZoneId;

  @override
  Stream<ProfileAccount> watchProfile() => Stream.value(
    ProfileAccount(
      userId: _BoardLayoutFixture.user,
      displayTimeZoneId: timeZoneId,
    ),
  );

  @override
  Future<ProfileAccount> getProfile() async => ProfileAccount(
    userId: _BoardLayoutFixture.user,
    displayTimeZoneId: timeZoneId,
  );
}

class _FocusTreeFixtureRepository extends UnavailableNationalFocusRepository {
  _FocusTreeFixtureRepository(this.cards);

  final List<NationalFocusCard> cards;

  @override
  Stream<List<NationalFocusCard>> watchTreeCards() => Stream.value(cards);

  @override
  Stream<List<NationalFocusCard>> watchLibraryCards() =>
      Stream.value(const <NationalFocusCard>[]);
}
