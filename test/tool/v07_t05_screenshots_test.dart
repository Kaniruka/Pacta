import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_lighting_log_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/quick_notes/quick_note_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_database.dart' hide FocusSession;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/disabled_notifications.dart';
import '../support/fake_auth_repository.dart';
import '../support/focus_session_seed.dart';
import '../support/plan_navigation.dart';
import '../support/test_database.dart';

/// T05 无头截图：计划日历随手记区与数据页在 360×800 / 1280×800、
/// 亮暗主题下的画面。默认跳过，运行：
///
/// ```
/// flutter test test/tool/v07_t05_screenshots_test.dart \
///   --dart-define=PACTA_SCREENSHOTS=true
/// ```
const _enabled = bool.fromEnvironment('PACTA_SCREENSHOTS', defaultValue: false);
const _outDir = '.scratch/v07-t05';
const _user = 't05-shot-user';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!_enabled) return;

  late PactaDatabase database;
  final clock = DateTime.utc(2026, 12, 10, 6); // 上海 14:00

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
    database = openTestDatabase();
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> seed() async {
    await database
        .into(database.localProfileAccounts)
        .insert(
          LocalProfileAccountsCompanion.insert(
            userId: _user,
            displayName: const Value('林舟'),
            timeZoneId: const Value('Asia/Shanghai'),
            updatedAt: clock,
          ),
        );
    final tasks = LocalTaskRepository(
      database: database,
      userId: _user,
      now: () => clock,
    );
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: '把季度复盘写完',
        classification: TaskClassification.regular,
      ),
    );
    final task = await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '整理数据与结论',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.setGoalPinned(goal.id, isPinned: true);

    final sessions = <FocusSession>[];
    for (var day = 0; day < 6; day++) {
      final start = clock.subtract(Duration(days: day, hours: 4));
      final end = start.add(Duration(minutes: 25 + day * 10));
      sessions.add(
        FocusSession(
          id: 't05-day-$day',
          taskId: task.id,
          mode: FocusChainMode.regular,
          durationSeconds: 1500 + day * 600,
          startedAt: start,
          endsAt: end,
          completedAt: end,
          status: FocusSessionStatus.completed,
          effectiveSeconds: 1500 + day * 600,
          effectiveIntervals: [
            FocusTimeInterval(startedAt: start, endedAt: end),
          ],
          reviewDisposition: FocusRecordDisposition.accepted,
        ),
      );
    }
    await seedFocusSessions(database, userId: _user, sessions: sessions);

    final schedules = LocalScheduleRepository(
      database: database,
      userId: _user,
      now: () => clock,
    );
    await schedules.createSchedule(
      ScheduleDraft(
        title: '与设计评审对齐专注链层级',
        window: ScheduleWindow.timed(
          startsAt: clock.add(const Duration(minutes: 30)),
          endsAt: clock.add(const Duration(minutes: 90)),
        ),
      ),
    );
    await schedules.createSchedule(
      ScheduleDraft(
        title: '整理季度复盘的三个结论',
        window: ScheduleWindow.timed(
          startsAt: clock.add(const Duration(hours: 2)),
          endsAt: clock.add(const Duration(hours: 3)),
        ),
      ),
    );

    final tree = LocalNationalFocusRepository(
      database: database,
      userId: _user,
      now: () => clock,
    );
    final card = await tree.createCard(
      const NationalFocusCardDraft(
        name: '坐到书桌前',
        triggerCondition: '坐到书桌前',
        action: '先写下今天的第一步',
      ),
    );
    await tree.placeCard(cardId: card.id, parentId: null);
    await tree.lightCard(card.id);
    final lighting = LocalNationalFocusLightingLogRepository(
      database: database,
      userId: _user,
      now: () => clock,
    );
    await lighting.append(cardId: card.id, litAt: clock);

    final notes = LocalQuickNoteRepository(
      database: database,
      userId: _user,
      now: () => clock,
    );
    await notes.create(
      dateKey: '2026-12-10',
      text: '下午的状态比上午稳，先把最难的一段写完。',
      tag: QuickNoteTag.mood,
    );
    await notes.create(
      dateKey: '2026-12-08',
      text: '想到一个更简单的开头，明天试试。',
      tag: QuickNoteTag.idea,
    );

    await schedules.dispose();
    await tree.dispose();
    await tasks.dispose();
  }

  Widget buildApp() {
    return PactaApp(
      authRepository: FakeAuthRepository()..signedInUser = _user,
      focusNotificationService: DisabledFocusNotificationService(),
      displayClock: () => clock,
      cloudCheckClock: () => clock,
      deviceTimeZoneIdReader: () async => 'Asia/Shanghai',
      taskRepositoryFactory: (userId) => LocalTaskRepository(
        database: database,
        userId: userId,
        now: () => clock,
      ),
      focusRepositoryFactory: (userId) => LocalFocusRepository(
        database: database,
        userId: userId,
        now: () => clock,
      ),
      nationalFocusRepositoryFactory: (userId) => LocalNationalFocusRepository(
        database: database,
        userId: userId,
        now: () => clock,
      ),
      scheduleRepositoryFactory: (userId) => LocalScheduleRepository(
        database: database,
        userId: userId,
        now: () => clock,
      ),
      quickNoteRepositoryFactory: (userId) => LocalQuickNoteRepository(
        database: database,
        userId: userId,
        now: () => clock,
      ),
      lightingLogRepositoryFactory: (userId) =>
          LocalNationalFocusLightingLogRepository(
            database: database,
            userId: userId,
            now: () => clock,
          ),
      profileRepositoryFactory: (userId) => LocalProfileRepository(
        database: database,
        userId: userId,
        now: () => clock,
      ),
    );
  }

  Future<void> settle(WidgetTester tester, {int frames = 14}) async {
    await tester.pump();
    for (var i = 0; i < frames; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> openCalendar(WidgetTester tester) async {
    await tester.tap(
      find.descendant(of: destinationHost(), matching: find.text('计划')),
    );
    await settle(tester);
    await tester.tap(find.text('日历'));
    await settle(tester);
    await tester.ensureVisible(
      find.byKey(const ValueKey('plan-quick-note-pill')),
    );
    await settle(tester, frames: 4);
  }

  Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
    await settle(tester, frames: 4);
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(_outDir).createSync(recursive: true);
      File('$_outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    debugPrint('captured $_outDir/$name.png');
  }

  testWidgets('capture', (tester) async {
    // 真实 MiSans 参与排版：截图里的中文可读，才能用肉眼核对留白与文案。
    final fontLoader = FontLoader('MiSans')
      ..addFont(rootBundle.load('assets/fonts/MiSans-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/MiSans-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/MiSans-Semibold.ttf'));
    await fontLoader.load();
    await seed();

    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final key = GlobalKey();

    // 每个案例都重建整棵树：主题在首帧就应用，截图不会落在切换动画中间。
    Future<void> pumpCase(Size size, Brightness brightness) async {
      tester.view.physicalSize = size;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpWidget(RepaintBoundary(key: key, child: buildApp()));
      await settle(tester);
    }

    Future<void> planTop(String name) async {
      await openCalendar(tester);
      await tester.ensureVisible(
        find.byKey(const ValueKey('plan-month-label')),
      );
      await capture(tester, key, name);
    }

    Future<void> planNotes(String name) async {
      await openCalendar(tester);
      await tester.ensureVisible(
        find.byKey(const ValueKey('plan-quick-note-pill')),
      );
      await capture(tester, key, name);
    }

    Future<void> dataTop(Size size, Brightness brightness, String name) async {
      await pumpCase(size, brightness);
      await openData(tester);
      await capture(tester, key, name);
    }

    await pumpCase(const Size(360, 800), Brightness.light);
    await planTop('360-plan-calendar-light');
    await pumpCase(const Size(360, 800), Brightness.dark);
    await planTop('360-plan-calendar-dark');
    await pumpCase(const Size(360, 800), Brightness.light);
    await planNotes('360-plan-quick-notes-light');
    await pumpCase(const Size(360, 800), Brightness.dark);
    await planNotes('360-plan-quick-notes-dark');

    await pumpCase(const Size(1280, 800), Brightness.light);
    await planTop('1280-plan-calendar-light');
    await pumpCase(const Size(1280, 800), Brightness.dark);
    await planTop('1280-plan-calendar-dark');

    await dataTop(const Size(1280, 800), Brightness.light, '1280-data-light');
    await dataTop(const Size(1280, 800), Brightness.dark, '1280-data-dark');
    await dataTop(const Size(360, 800), Brightness.light, '360-data-light');
    await dataTop(const Size(360, 800), Brightness.dark, '360-data-dark');

    await pumpCase(const Size(360, 800), Brightness.light);
    await openData(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('data-trend-card')));
    await capture(tester, key, '360-data-lower-light');
    await pumpCase(const Size(360, 800), Brightness.dark);
    await openData(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('data-trend-card')));
    await capture(tester, key, '360-data-lower-dark');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
