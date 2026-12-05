import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart' show PactaDatabase;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_check_circle.dart';
import 'package:pacta/src/ui/pacta_page_header.dart';

import 'support/fake_auth_repository.dart';

void main() {
  testWidgets('未登录用户看到登录入口而不是伪造业务数据', (tester) async {
    await tester.pumpWidget(PactaApp(authRepository: FakeAuthRepository()));
    await tester.pumpAndSettle();

    expect(find.text('进入 Pacta'), findsOneWidget);
    expect(find.text('受邀注册'), findsOneWidget);
    expect(find.text('示例任务'), findsNothing);
  });

  testWidgets('登录后默认进入看板并可访问五个目的地', (tester) async {
    final repository = FakeAuthRepository()..signedInUser = 'user@example.com';
    await tester.pumpWidget(PactaApp(authRepository: repository));
    await tester.pumpAndSettle();

    expect(find.text('看板'), findsWidgets);
    // 页头标题与底部导航同名：只认页头里的那一处。
    expect(
      find.descendant(
        of: find.byType(PactaPageHeader),
        matching: find.text('看板'),
      ),
      findsOneWidget,
    );
    expect(find.text('专注与国策'), findsOneWidget);
    // 没有置顶目标时整套「置顶目标」区块与空卡片都不渲染；
    // 零安排的日期详情只保留计数标题，不再渲染旧的空态句。
    expect(find.text('置顶目标'), findsNothing);
    expect(find.text('还没有置顶目标'), findsNothing);
    expect(find.text('今日安排（0 项）'), findsOneWidget);
    expect(find.text('今天还没有安排。'), findsNothing);
    // 融合卡直接贴着页头：上方没有残留的空区块死空间。
    expect(
      tester
          .getRect(find.byKey(const ValueKey('board-focus-national-card')))
          .top,
      moreOrLessEquals(
        tester.getRect(find.byType(PactaPageHeader)).bottom,
        epsilon: 0.5,
      ),
      reason: '无置顶目标时融合卡直接位于页头下方',
    );

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();
    expect(find.text('目标与任务'), findsOneWidget);
    expect(find.text('新建目标'), findsOneWidget);

    await tester.tap(find.text('国策树'));
    await tester.pumpAndSettle();
    expect(find.text('先在卡片库创建国策卡，再回到这里选择顶层或父节点。'), findsOneWidget);

    await tester.tap(find.text('专注链'));
    await tester.pumpAndSettle();
    expect(find.text('可选任务 0 个'), findsOneWidget);

    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    expect(find.text('user@example.com'), findsOneWidget);
  });

  testWidgets('计划可以维护目标、任务并明确完成任务', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = LocalTaskRepository(
      database: database,
      userId: 'user@example.com',
      remote: InMemoryTaskRemote(),
    );
    final auth = FakeAuthRepository()..signedInUser = 'user@example.com';

    await tester.pumpWidget(
      PactaApp(authRepository: auth, taskRepositoryFactory: (_) => repository),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('新建目标'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '发布版本');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('发布版本'), findsOneWidget);

    // 「添加任务」已移入目标长按菜单；0 任务目标用可点的空态引导行起手。
    await tester.tap(find.text('暂无任务，点击添加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '检查构建');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('检查构建'), findsOneWidget);

    await tester.tap(find.byType(PactaCheckCircle).first);
    await tester.pumpAndSettle();
    // 卡片底部同时出现“隐藏已完成 (1)”入口，这里锁定统计摘要本身。
    expect(find.text('1 项任务，已完成'), findsOneWidget);
  });

  testWidgets('删除目标保留活动专注历史并阻止新开始', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final taskRepository = LocalTaskRepository(
      database: database,
      userId: 'user@example.com',
      remote: InMemoryTaskRemote(),
    );
    final focusRepository = LocalFocusRepository(
      database: database,
      userId: 'user@example.com',
      remote: InMemoryFocusRemote(),
    );
    final goal = await taskRepository.createGoal(
      const GoalDraft(
        title: '可删除目标',
        classification: TaskClassification.regular,
      ),
    );
    final task = await taskRepository.createTask(
      goal.id,
      const TaskDraft(title: '保留名称的专注', classification: null),
    );
    final session = await focusRepository.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 25),
    );
    final auth = FakeAuthRepository()..signedInUser = 'user@example.com';

    await tester.pumpWidget(
      PactaApp(
        authRepository: auth,
        taskRepositoryFactory: (_) => taskRepository,
        focusRepositoryFactory: (_) => focusRepository,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();
    // 删除目标移入长按操作面板；点按标题仍只负责展开/折叠。
    await tester.longPress(find.text('可删除目标'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除目标'));
    await tester.pumpAndSettle();
    expect(find.text('删除目标和任务？'), findsOneWidget);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    expect(find.text('可删除目标'), findsNothing);
    expect(await focusRepository.getActiveSession(), isNotNull);
    expect(
      (await taskRepository.getGoals(includeDeleted: true))
          .single
          .tasks
          .single
          .isDeleted,
      isTrue,
    );

    await tester.tap(find.text('专注链').last);
    await tester.pumpAndSettle();
    expect(find.text('可选任务 0 个'), findsOneWidget);
    expect(find.text('保留名称的专注（已删除）'), findsOneWidget);
    expect(find.text('保留名称的专注'), findsNothing);

    await tester.tap(find.text('返回专注'));
    await tester.pumpAndSettle();
    expect(find.text('专注进行中'), findsOneWidget);
    expect(find.text('保留名称的专注（已删除）'), findsOneWidget);
    expect((await focusRepository.getActiveSession())?.id, session.id);
  });

  testWidgets('云端 UTC 截止时间按设备本地时间显示', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = LocalTaskRepository(
      database: database,
      userId: 'user@example.com',
      remote: InMemoryTaskRemote(),
    );
    final goal = await repository.createGoal(
      const GoalDraft(
        title: '跨端目标',
        classification: TaskClassification.regular,
      ),
    );
    final deadline = DateTime.utc(2030, 1, 2, 3, 4);
    await repository.createTask(
      goal.id,
      TaskDraft(title: '云端截止任务', classification: null, deadline: deadline),
    );
    final auth = FakeAuthRepository()..signedInUser = 'user@example.com';

    await tester.pumpWidget(
      PactaApp(authRepository: auth, taskRepositoryFactory: (_) => repository),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();

    String twoDigits(int number) => number.toString().padLeft(2, '0');
    final localDeadline = deadline.toLocal();
    final expected =
        '截止 ${localDeadline.year}-${twoDigits(localDeadline.month)}-'
        '${twoDigits(localDeadline.day)} ${twoDigits(localDeadline.hour)}:'
        '${twoDigits(localDeadline.minute)}';
    expect(find.textContaining(expected), findsOneWidget);
  });

  testWidgets('专注设置界面选择模式和时长后启动会话', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final focusRemote = InMemoryFocusRemote();
    final taskRepository = LocalTaskRepository(
      database: database,
      userId: 'user@example.com',
      remote: InMemoryTaskRemote(),
    );
    final focusRepository = LocalFocusRepository(
      database: database,
      userId: 'user@example.com',
      remote: focusRemote,
    );
    final goal = await taskRepository.createGoal(
      const GoalDraft(title: '交付', classification: TaskClassification.regular),
    );
    final task = await taskRepository.createTask(
      goal.id,
      const TaskDraft(title: '写报告', classification: TaskClassification.regular),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [focusRepositoryProvider.overrideWithValue(focusRepository)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => showDialog<FocusSession>(
                  context: context,
                  builder: (_) => FocusSetupDialog(
                    task: task,
                    initialMode: FocusChainMode.regular,
                  ),
                ),
                child: const Text('打开专注设置'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开专注设置'));
    await tester.pumpAndSettle();
    expect(find.text('开始专注'), findsOneWidget);
    await tester.tap(find.text('开始倒计时'));
    await tester.pumpAndSettle();
    expect(await focusRepository.getActiveSession(), isNotNull);
    expect(find.text('打开专注设置'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await focusRepository.dispose();
  });

  testWidgets('专注设置可启动预约准备，准备页改配置不重置时间并可提前进入', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    var now = DateTime.utc(2026, 9, 22, 8);
    final taskRepository = LocalTaskRepository(
      database: database,
      userId: 'user@example.com',
      remote: InMemoryTaskRemote(),
      now: () => now,
    );
    final focusRepository = LocalFocusRepository(
      database: database,
      userId: 'user@example.com',
      remote: InMemoryFocusRemote(),
      now: () => now,
    );
    addTearDown(focusRepository.dispose);
    addTearDown(taskRepository.dispose);
    final goal = await taskRepository.createGoal(
      const GoalDraft(title: '交付', classification: TaskClassification.regular),
    );
    final task = await taskRepository.createTask(
      goal.id,
      const TaskDraft(
        title: '预约任务',
        classification: TaskClassification.regular,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [focusRepositoryProvider.overrideWithValue(focusRepository)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => showDialog<Object>(
                  context: context,
                  builder: (_) => FocusSetupDialog(
                    task: task,
                    initialMode: FocusChainMode.regular,
                  ),
                ),
                child: const Text('打开预约设置'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开预约设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始准备（15分钟）'));
    await tester.pumpAndSettle();

    final appointment = await focusRepository.getActiveAppointment();
    expect(appointment, isNotNull);
    final preparationEndsAt = appointment!.endsAt;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [focusRepositoryProvider.overrideWithValue(focusRepository)],
        child: MaterialApp(
          key: UniqueKey(),
          home: AppointmentPreparationPage(
            appointment: appointment,
            taskTitle: task.title,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('预约准备'), findsOneWidget);
    expect(find.text('保存配置（不重置准备时间）'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '45');
    await tester.tap(find.text('保存配置（不重置准备时间）'));
    await tester.pump(const Duration(seconds: 1));
    final updated = await focusRepository.getActiveAppointment();
    expect(updated?.durationSeconds, 45 * 60);
    expect(updated?.endsAt.isAtSameMomentAs(preparationEndsAt), isTrue);

    now = now.add(const Duration(minutes: 5));
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pump();
    await tester.tap(find.text('提前进入专注'));
    await tester.pump(const Duration(seconds: 1));
    expect(await focusRepository.getActiveSession(), isNotNull);
    expect(find.text('专注进行中', skipOffstage: false), findsOneWidget);
    expect(
      (await focusRepository.getActiveSession())?.durationSeconds,
      45 * 60,
    );
  });

  testWidgets('我的集中管理共享下必为例规则并可修正删除', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final focusRepository = LocalFocusRepository(
      database: database,
      userId: 'user@example.com',
      remote: InMemoryFocusRemote(),
    );
    addTearDown(focusRepository.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [focusRepositoryProvider.overrideWithValue(focusRepository)],
        child: const MaterialApp(home: Scaffold(body: PrecedentRulesCard())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('下必为例'), findsOneWidget);
    await tester.tap(find.text('新建规则'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '需要喝水时允许离开');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('需要喝水时允许离开'), findsOneWidget);

    // 行右侧只留一颗溢出菜单：先点「规则操作」，再选「编辑」。
    await tester.tap(find.byTooltip('规则操作').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '需要喝水时允许短暂离开');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('需要喝水时允许短暂离开'), findsOneWidget);
    expect(find.text('需要喝水时允许离开'), findsNothing);

    await tester.tap(find.byTooltip('规则操作').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('确认删除下必为例？'), findsOneWidget);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('需要喝水时允许短暂离开'), findsNothing);
  });

  testWidgets('专注中可选择共享规则暂停继续并依据规则提前完成', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    var now = DateTime.utc(2026, 9, 22, 8);
    final taskRepository = LocalTaskRepository(
      database: database,
      userId: 'user@example.com',
      remote: InMemoryTaskRemote(),
      now: () => now,
    );
    final focusRepository = LocalFocusRepository(
      database: database,
      userId: 'user@example.com',
      remote: InMemoryFocusRemote(),
      now: () => now,
    );
    addTearDown(focusRepository.dispose);
    addTearDown(taskRepository.dispose);
    final goal = await taskRepository.createGoal(
      const GoalDraft(title: '交付', classification: TaskClassification.regular),
    );
    final task = await taskRepository.createTask(
      goal.id,
      const TaskDraft(
        title: '整理材料',
        classification: TaskClassification.regular,
      ),
    );
    await focusRepository.createPrecedentRule(text: '需要喝水时允许短暂离开');
    expect(await focusRepository.getPrecedentRules(), hasLength(1));
    final session = await focusRepository.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 40),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [focusRepositoryProvider.overrideWithValue(focusRepository)],
        child: MaterialApp(
          home: FocusSessionPage(session: session, taskTitle: task.title),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(await focusRepository.getPrecedentRules(), hasLength(1));

    now = now.add(const Duration(minutes: 10));
    await tester.tap(find.text('暂停'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('选择下必为例'), findsOneWidget);
    expect(find.text('需要喝水时允许短暂离开'), findsOneWidget);
    await tester.tap(find.byType(RadioListTile<String>));
    await tester.pump();
    await tester.tap(find.text('确认暂停'));
    await tester.pump(const Duration(seconds: 1));
    expect((await focusRepository.getSession(session.id))?.isPaused, isTrue);

    now = now.add(const Duration(minutes: 5));
    await tester.tap(find.text('继续'));
    await tester.pump(const Duration(seconds: 1));
    expect((await focusRepository.getSession(session.id))?.isActive, isTrue);

    now = now.add(const Duration(minutes: 10));
    await tester.tap(find.text('提前完成'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(RadioListTile<String>));
    await tester.pump();
    await tester.tap(find.text('选择依据'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('确认提前完成？'), findsOneWidget);
    // 页面按钮也叫「提前完成」：确认必须在弹窗内点，不能靠文本唯一性。
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('提前完成'),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    final completed = await focusRepository.getSession(session.id);
    expect(completed?.isEarlyCompleted, isTrue);
    expect(completed?.effectiveSeconds, 20 * 60);
    expect(await focusRepository.getNodes(), hasLength(1));
  });
}
