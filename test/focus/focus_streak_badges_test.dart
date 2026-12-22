import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/app/app_providers.dart';
import 'package:pacta/src/focus/chain_signals_card.dart'
    show FocusChainOverview;
import 'package:pacta/src/focus/focus_chain_page.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/focus/focus_session_pages.dart';
import 'package:pacta/src/focus/focus_setup_dialog.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';

/// 工单 03 C1：当前连续编号在全链路以状态胶囊呈现。
///
/// 覆盖四处：专注链概览右侧、选择任务页的分段选项、开始专注弹窗的模式
/// 选择器，以及执行页与预约准备页的状态胶囊行。
void main() {
  group('专注链概览', () {
    testWidgets('右侧当前连续是状态胶囊，历史最高退成副文本且三链等高', (tester) async {
      await _pumpOverview(
        tester,
        records: [
          _record(FocusChainMode.elite, current: 7, best: 12),
          _record(FocusChainMode.regular, current: 0, best: 4),
        ],
        appointmentRecord: _appointmentRecord(current: 3, best: 3),
      );

      expect(find.text('#7'), findsOneWidget);
      expect(find.text('#0'), findsOneWidget);
      expect(find.text('#3'), findsOneWidget);
      for (final value in ['最高 12', '最高 4', '最高 3']) {
        expect(find.text(value), findsOneWidget);
      }

      // 断链用中性语气，有连击用主色：状态不只靠文字表达。
      expect(_toneOf(tester, '精锐链'), PactaStatusBadgeTone.primary);
      expect(_toneOf(tester, '普通链'), PactaStatusBadgeTone.neutral);
      expect(_toneOf(tester, '预约链'), PactaStatusBadgeTone.primary);

      // 三张卡仍等高：胶囊只替换了右侧第一行，没有改变行数。
      final segments = find.descendant(
        of: find.byKey(const ValueKey('focus-chain-table')),
        matching: find.byType(Material),
      );
      final heights = [
        for (var index = 0; index < segments.evaluate().length; index++)
          tester.getSize(segments.at(index)).height,
      ];
      expect(heights, hasLength(3));
      for (final height in heights) {
        expect(height, moreOrLessEquals(heights.first, epsilon: 1));
      }

      // 数字等宽：最高值那行带 tabularFigures。
      final bestText = tester.widget<Text>(find.text('最高 12'));
      expect(
        bestText.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      // 读屏语义仍是一句完整事实，胶囊本身不再重复读出。
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey('focus-chain-streak-精锐链')),
        ),
        matchesSemantics(label: '当前连续 7 次'),
      );
      await _dispose(tester);
    });

    testWidgets('360dp 两倍字号下胶囊不溢出、三链仍同宽', (tester) async {
      await _pumpOverview(
        tester,
        width: 360,
        scale: 2,
        records: [
          _record(FocusChainMode.elite, current: 12345, best: 123456),
          _record(FocusChainMode.regular, current: 0, best: 0),
        ],
        appointmentRecord: _appointmentRecord(current: 9, best: 9),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('#12345'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('focus-chain-table'))).width,
        lessThanOrEqualTo(360),
      );
      await _dispose(tester);
    });
  });

  group('选择任务页分段', () {
    testWidgets('精锐与普通分段带出当前连续，全部段不带数字', (tester) async {
      await _pumpPicker(
        tester,
        streaks: const {FocusChainMode.elite: 12, FocusChainMode.regular: 3},
      );

      final segmented = find.byType(SegmentedButton<TaskClassification?>);
      expect(segmented, findsOneWidget);
      expect(
        find.descendant(of: segmented, matching: find.text('#12')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: segmented, matching: find.text('#3')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: segmented, matching: find.text('全部')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: segmented, matching: find.textContaining('·')),
        findsNothing,
      );
      // 缩放兜底：分段整体套在 FittedBox 里，窄屏只等比收缩。
      expect(
        find.ancestor(of: segmented, matching: find.byType(FittedBox)),
        findsWidgets,
      );
      await _dispose(tester);
    });

    testWidgets('360dp 两倍字号下分段不横向溢出', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpPicker(
        tester,
        streaks: const {FocusChainMode.elite: 128, FocusChainMode.regular: 99},
        textScale: 2,
        keepViewSize: true,
      );
      expect(tester.takeException(), isNull);
      final rect = tester.getRect(
        find.byType(SegmentedButton<TaskClassification?>),
      );
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(360));
      await _dispose(tester);
    });

    testWidgets('未传连续时按 0 显示，不伪造连胜', (tester) async {
      await _pumpPicker(tester, streaks: null, repositoryStreaks: const {});
      final segmented = find.byType(SegmentedButton<TaskClassification?>);
      expect(
        find.descendant(of: segmented, matching: find.text('#0')),
        findsNWidgets(2),
      );
      await _dispose(tester);
    });

    testWidgets('读链记录失败时退回 0，不阻塞任务列表', (tester) async {
      await _pumpPicker(tester, streaks: null, repositoryStreaks: null);
      expect(find.text('可开始任务'), findsOneWidget);
      final segmented = find.byType(SegmentedButton<TaskClassification?>);
      expect(
        find.descendant(of: segmented, matching: find.text('#0')),
        findsNWidgets(2),
      );
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    });

    testWidgets('未选中段的连胜胶囊退到中性，只有选中段保留主色', (tester) async {
      await _pumpPicker(
        tester,
        streaks: const {FocusChainMode.elite: 12, FocusChainMode.regular: 3},
      );

      PactaStatusBadge badgeOf(String label) => tester.widget<PactaStatusBadge>(
        find.ancestor(
          of: find.text(label),
          matching: find.byType(PactaStatusBadge),
        ),
      );

      // 默认停在「全部」：两档都未选中，数字只表达数量。
      expect(badgeOf('#12').tone, PactaStatusBadgeTone.neutral);
      expect(badgeOf('#3').tone, PactaStatusBadgeTone.neutral);

      await tester.tap(find.text('普通'));
      await tester.pumpAndSettle();
      // 选中「普通」后只有这一档保留主色，另一档退到中性。
      expect(badgeOf('#3').tone, PactaStatusBadgeTone.primary);
      expect(badgeOf('#12').tone, PactaStatusBadgeTone.neutral);
      await _dispose(tester);
    });
  });

  group('开始专注弹窗', () {
    testWidgets('锁定链徽标只展示当前链与连续胶囊，不再呈现禁用分段', (tester) async {
      await _pumpDialog(
        tester,
        streaks: const {FocusChainMode.elite: 8, FocusChainMode.regular: 0},
      );

      final lockedChain = find.byKey(
        const ValueKey('focus-setup-locked-chain'),
      );
      expect(lockedChain, findsOneWidget);
      expect(find.byType(SegmentedButton<FocusChainMode>), findsNothing);
      expect(
        find.byType(DropdownButtonFormField<FocusChainMode>),
        findsNothing,
      );
      expect(
        find.descendant(of: lockedChain, matching: find.text('普通链')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: lockedChain, matching: find.text('#0')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: lockedChain, matching: find.text('精锐链')),
        findsNothing,
      );
      expect(
        find.descendant(of: lockedChain, matching: find.text('#8')),
        findsNothing,
      );
      await _dispose(tester);
    });

    testWidgets('360dp 布局契约不变：输入框在上、提示两行、三档单排', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpDialog(tester, keepViewSize: true);

      const helper = '1–60 分钟；超出范围或非整数不会开始预约。';
      final helperParagraph = tester.renderObject<RenderParagraph>(
        find.text(helper),
      );
      expect(helperParagraph.didExceedMaxLines, isFalse, reason: '提示不被省略号截断');
      expect(
        helperParagraph.size.height,
        greaterThanOrEqualTo(helperParagraph.preferredLineHeight * 1.8),
        reason: '提示排成两行',
      );

      final viewport = tester.getRect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      final prepField = tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText == '预约准备时长（分钟）',
        ),
      );
      final chips = [
        for (var index = 0; index < 3; index++)
          tester.getRect(find.byType(ChoiceChip).at(index)),
      ];
      final modeSwitch = tester.getRect(
        find.byKey(const ValueKey('focus-setup-locked-chain')),
      );

      expect(modeSwitch.bottom, lessThanOrEqualTo(prepField.top));
      expect(prepField.bottom, lessThanOrEqualTo(chips.first.top));
      expect(
        chips.map((rect) => rect.top).toSet(),
        hasLength(1),
        reason: '5/10/15 三个档位严格单排',
      );
      expect(chips.map((rect) => rect.width).toSet(), hasLength(1));
      for (final rect in [modeSwitch, prepField, ...chips]) {
        expect(rect.top, greaterThanOrEqualTo(viewport.top - 0.01));
        expect(rect.bottom, lessThanOrEqualTo(viewport.bottom + 0.01));
        expect(rect.left, greaterThanOrEqualTo(viewport.left - 0.01));
        expect(rect.right, lessThanOrEqualTo(viewport.right + 0.01));
      }
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    });

    testWidgets('外部调用方不传连续时自读链记录，读不到按 0 降级', (tester) async {
      await _pumpDialog(tester, streaks: null, repositoryStreaks: null);
      final lockedChain = find.byKey(
        const ValueKey('focus-setup-locked-chain'),
      );
      expect(lockedChain, findsOneWidget);
      expect(
        find.descendant(of: lockedChain, matching: find.text('#0')),
        findsOneWidget,
      );
      expect(find.text('开始倒计时'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    });
  });

  group('执行页与预约准备页', () {
    testWidgets('专注执行页状态胶囊行带出本链当前连续', (tester) async {
      await _pumpSessionPage(
        tester,
        streaks: const {FocusChainMode.elite: 6, FocusChainMode.regular: 2},
      );
      final badge = find.byKey(const ValueKey('focus-session-streak-badge'));
      expect(badge, findsOneWidget);
      expect(
        find.descendant(of: badge, matching: find.text('#6')),
        findsOneWidget,
      );
      await _dispose(tester);
    });

    testWidgets('预约准备页状态胶囊行与模式切换都带出当前连续', (tester) async {
      await _pumpAppointmentPage(
        tester,
        streaks: const {FocusChainMode.elite: 4, FocusChainMode.regular: 1},
      );
      final badge = find.byKey(const ValueKey('appointment-streak-badge'));
      expect(badge, findsOneWidget);
      expect(
        find.descendant(of: badge, matching: find.text('#1')),
        findsOneWidget,
      );

      final lockedChain = find.byKey(
        const ValueKey('appointment-locked-chain'),
      );
      expect(lockedChain, findsOneWidget);
      expect(
        find.byType(DropdownButtonFormField<FocusChainMode>),
        findsNothing,
      );
      expect(
        find.descendant(of: lockedChain, matching: find.text('普通链')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: lockedChain, matching: find.text('#1')),
        findsOneWidget,
      );
      await _dispose(tester);
    });
  });
}

FocusChainRecord _record(
  FocusChainMode mode, {
  required int current,
  required int best,
}) => FocusChainRecord(
  mode: mode,
  currentConsecutive: current,
  bestConsecutive: best,
  updatedAt: DateTime.utc(2026, 11, 20),
);

AppointmentChainRecord _appointmentRecord({
  required int current,
  required int best,
}) => AppointmentChainRecord(
  currentConsecutive: current,
  bestConsecutive: best,
  updatedAt: DateTime.utc(2026, 11, 20),
);

PactaStatusBadgeTone _toneOf(WidgetTester tester, String label) => tester
    .widget<PactaStatusBadge>(
      find.descendant(
        of: find.byKey(ValueKey('focus-chain-streak-$label')),
        matching: find.byType(PactaStatusBadge),
      ),
    )
    .tone;

Future<void> _pumpOverview(
  WidgetTester tester, {
  required List<FocusChainRecord> records,
  AppointmentChainRecord? appointmentRecord,
  double width = 700,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 2400);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff385a52),
          brightness: Brightness.light,
        ),
        extensions: const [PactaSurfaces.light],
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: SizedBox(
              width: width,
              child: SingleChildScrollView(
                child: FocusChainOverview(
                  records: records,
                  appointmentRecord: appointmentRecord,
                  statistics: const {},
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpPicker(
  WidgetTester tester, {
  required Map<FocusChainMode, int>? streaks,
  Map<FocusChainMode, int>? repositoryStreaks = const {},
  double textScale = 1,
  bool keepViewSize = false,
}) async {
  if (!keepViewSize) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 900);
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        taskRepositoryProvider.overrideWithValue(const _PickerTaskRepository()),
        focusRepositoryProvider.overrideWithValue(
          _StreakFocusRepository(repositoryStreaks),
        ),
      ],
      child: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: FocusTaskPickerPage(streaks: streaks),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpDialog(
  WidgetTester tester, {
  Map<FocusChainMode, int>? streaks,
  Map<FocusChainMode, int>? repositoryStreaks = const {},
  bool keepViewSize = false,
}) async {
  if (!keepViewSize) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 900);
    addTearDown(tester.view.reset);
  }
  final repository = _StreakFocusRepository(repositoryStreaks);
  addTearDown(repository.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [focusRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showDialog<Object>(
                  context: context,
                  builder: (_) => FocusSetupDialog(
                    task: _task(title: '写一段足够长的任务名称以覆盖折行风险'),
                    streaks: streaks,
                  ),
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('打开'));
  await tester.pumpAndSettle();
}

Future<void> _pumpSessionPage(
  WidgetTester tester, {
  required Map<FocusChainMode, int> streaks,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(420, 900);
  addTearDown(tester.view.reset);
  final now = DateTime.utc(2026, 11, 20, 9);
  final startedAt = now.subtract(const Duration(minutes: 5));
  final session = FocusSession(
    id: 'session-streak',
    taskId: 'task-streak',
    mode: FocusChainMode.elite,
    durationSeconds: 25 * 60,
    startedAt: startedAt,
    endsAt: startedAt.add(const Duration(minutes: 25)),
    status: FocusSessionStatus.active,
    completedAt: null,
    effectiveSeconds: 0,
  );
  final repository = _StreakFocusRepository(streaks, session: session);
  addTearDown(repository.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        focusRepositoryProvider.overrideWithValue(repository),
        displayClockProvider.overrideWithValue(() => now),
      ],
      child: MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: FocusSessionPage(session: session, taskTitle: '专注执行验收'),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _pumpAppointmentPage(
  WidgetTester tester, {
  required Map<FocusChainMode, int> streaks,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(420, 900);
  addTearDown(tester.view.reset);
  final now = DateTime.utc(2026, 11, 20, 9);
  final startedAt = now.subtract(const Duration(minutes: 3));
  final appointment = AppointmentPreparation(
    id: 'appointment-streak',
    taskId: 'task-streak',
    mode: FocusChainMode.regular,
    durationSeconds: 25 * 60,
    startedAt: startedAt,
    endsAt: startedAt.add(const Duration(minutes: 10)),
    status: AppointmentPreparationStatus.active,
    settledAt: null,
    updatedAt: startedAt,
    preparationSeconds: 10 * 60,
  );
  final repository = _StreakFocusRepository(streaks, appointment: appointment);
  addTearDown(repository.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        focusRepositoryProvider.overrideWithValue(repository),
        taskRepositoryProvider.overrideWithValue(const _PickerTaskRepository()),
        displayClockProvider.overrideWithValue(() => now),
      ],
      child: MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: AppointmentPreparationPage(
          appointment: appointment,
          taskTitle: '预约准备验收',
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 300));
}

Task _task({required String title}) => Task(
  id: 'task-streak',
  goalId: 'goal-streak',
  title: title,
  classification: TaskClassification.regular,
  estimatedMinutes: 25,
  deadline: null,
  isComplete: false,
  createdAt: DateTime.utc(2026, 11, 1),
  updatedAt: DateTime.utc(2026, 11, 1),
);

Goal _goal({required String id, required String title}) => Goal(
  id: id,
  title: title,
  classification: TaskClassification.regular,
  createdAt: DateTime.utc(2026, 11, 1),
  updatedAt: DateTime.utc(2026, 11, 1),
  tasks: [
    Task(
      id: '$id-task',
      goalId: id,
      title: '可开始任务',
      classification: TaskClassification.regular,
      estimatedMinutes: 25,
      deadline: null,
      isComplete: false,
      createdAt: DateTime.utc(2026, 11, 1),
      updatedAt: DateTime.utc(2026, 11, 1),
    ),
  ],
);

class _PickerTaskRepository extends UnavailableTaskRepository {
  const _PickerTaskRepository();

  @override
  Stream<List<Goal>> watchGoals({bool includeDeleted = false}) =>
      Stream.value([_goal(id: 'goal-streak', title: '验收目标')]);
}

/// 链记录读取替身：为 null 表示读取失败。
class _StreakFocusRepository extends UnavailableFocusRepository {
  _StreakFocusRepository(this.streaks, {this.session, this.appointment});

  final Map<FocusChainMode, int>? streaks;
  final FocusSession? session;
  final AppointmentPreparation? appointment;

  @override
  Future<List<FocusChainRecord>> getChainRecords() async {
    final values = streaks;
    if (values == null) throw StateError('Fixture chain record failure');
    return [
      for (final entry in values.entries)
        _record(entry.key, current: entry.value, best: entry.value),
    ];
  }

  @override
  Future<FocusSession?> getSession(String sessionId) async => session;

  @override
  Future<AppointmentPreparation?> getAppointment(String appointmentId) async =>
      appointment;

  @override
  Future<List<AppointmentPreparation>> getAppointments() async => const [];

  @override
  Future<List<PrecedentRule>> getPrecedentRules() async => const [];
}
