import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/app/pacta_locales.dart';
import 'package:pacta/src/auth/auth_repository.dart';
import 'package:pacta/src/auth/user_lifecycle.dart';
import 'package:pacta/src/auth/user_lifecycle_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/notifications/focus_notification_service.dart';
import 'package:pacta/src/plan/plan_calendar_view.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/sync/cloud_auto_upload_queue.dart';
import 'package:pacta/src/tasks/task_database.dart' show PactaDatabase;
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/theme/pacta_spacing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_database.dart';

class _SwitchableAuthRepository implements AuthRepository {
  _SwitchableAuthRepository(String? initialUserId) : _userId = initialUserId {
    _controller.add(initialUserId);
  }

  String? _userId;
  UserLifecycleStatus? lifecycleStatus;
  final _controller = StreamController<String?>.broadcast();

  void switchUser(String? nextUserId) {
    _userId = nextUserId;
    _controller.add(nextUserId);
  }

  void dispose() => unawaited(_controller.close());

  @override
  Stream<String?> get authState async* {
    yield _userId;
    yield* _controller.stream;
  }

  @override
  String? get currentUserIdentifier => _userId;

  @override
  String? get currentUserId => _userId;

  @override
  Future<void> signIn({required String email, required String password}) async {
    switchUser(email);
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    switchUser(email);
  }

  @override
  Future<void> signOut() async => switchUser(null);

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<UserLifecycleStatus> getCurrentUserLifecycle() async =>
      lifecycleStatus ??
      UserLifecycleStatus(isSuspended: false, checkedAt: DateTime.utc(2026, 9));

  @override
  Future<UserPurgeReceipt?> lookupPurgeReceipt(String oldUserId) async => null;
}

class _RecordingNotificationService extends DisabledFocusNotificationService {
  final setUserIdCalls = <String?>[];
  final releaseUserCalls = <String?>[];

  @override
  Future<void> setUserId(String? userId) async {
    setUserIdCalls.add(userId);
  }

  @override
  Future<void> releaseUser(String? userId) async {
    releaseUserCalls.add(userId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PactaDatabase database;
  late _SwitchableAuthRepository authRepository;
  late _RecordingNotificationService notificationService;
  final clock = DateTime.utc(2026, 9, 25, 10);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
    database = openTestDatabase();
    authRepository = _SwitchableAuthRepository('shell-user-a');
    notificationService = _RecordingNotificationService();
  });

  tearDown(() async {
    authRepository.dispose();
    await database.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          null,
        );
  });

  Widget buildShell({CloudAutoUploadQueueStore? queueStore}) {
    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepository),
        focusNotificationServiceProvider.overrideWithValue(notificationService),
        displayClockProvider.overrideWithValue(() => clock),
        deviceTimeZoneIdReaderProvider.overrideWithValue(
          () async => 'Asia/Shanghai',
        ),
        if (queueStore != null)
          cloudAutoUploadQueueStoreProvider.overrideWithValue(queueStore),
        taskRepositoryFactoryProvider.overrideWithValue(
          (userId) => LocalTaskRepository(
            database: database,
            userId: userId,
            remote: InMemoryTaskRemote(),
            cloudSyncEnabled: false,
            now: () => clock,
            lifecycleAccess: LocalUserLifecycleAccess(
              database: database,
              userId: userId,
            ),
          ),
        ),
        focusRepositoryFactoryProvider.overrideWithValue(
          (userId) => LocalFocusRepository(
            database: database,
            userId: userId,
            remote: InMemoryFocusRemote(),
            cloudSyncEnabled: false,
            now: () => clock,
            lifecycleAccess: LocalUserLifecycleAccess(
              database: database,
              userId: userId,
            ),
          ),
        ),
        nationalFocusRepositoryFactoryProvider.overrideWithValue(
          (userId) => LocalNationalFocusRepository(
            database: database,
            userId: userId,
            cloudSyncEnabled: false,
            now: () => clock,
            lifecycleAccess: LocalUserLifecycleAccess(
              database: database,
              userId: userId,
            ),
          ),
        ),
        scheduleRepositoryFactoryProvider.overrideWithValue(
          (userId) => LocalScheduleRepository(
            database: database,
            userId: userId,
            now: () => clock,
            lifecycleAccess: LocalUserLifecycleAccess(
              database: database,
              userId: userId,
            ),
          ),
        ),
        profileRepositoryFactoryProvider.overrideWithValue(
          (userId) => LocalProfileRepository(
            database: database,
            userId: userId,
            now: () => clock,
          ),
        ),
        userLifecycleRepositoryFactoryProvider.overrideWithValue(
          (userId) => UserLifecycleRepository(
            authRepository: authRepository,
            localAccess: LocalUserLifecycleAccess(
              database: database,
              userId: userId,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: pactaLocalizationsDelegates,
        supportedLocales: pactaSupportedLocales,
        theme: pactaTheme(Brightness.light),
        home: const AppShell(),
      ),
    );
  }

  Future<void> pumpShell(WidgetTester tester, {int frames = 10}) async {
    await tester.pump();
    for (var i = 0; i < frames; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  Future<void> unmountShell(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('窄屏使用底部 NavigationBar 呈现五目的地并支持逐一路由切换', (tester) async {
    tester.view.physicalSize = const Size(420, 840);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(
      navBar.labelBehavior,
      NavigationDestinationLabelBehavior.onlyShowSelected,
    );
    expect(navBar.selectedIndex, 0);

    const labels = ['看板', '计划', '国策树', '专注链', '我的'];
    for (var index = 0; index < labels.length; index++) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(labels[index]),
        ),
      );
      await pumpShell(tester, frames: 6);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        index,
      );
      expect(
        tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
        index,
      );
    }

    await unmountShell(tester);
  });

  testWidgets('宽屏使用侧边 NavigationRail 且计划/国策树放开最大阅读线约束', (tester) async {
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.labelType, NavigationRailLabelType.all);
    expect(rail.destinations, hasLength(5));

    double contentMaxWidth() {
      final box = tester.widget<ConstrainedBox>(
        find
            .ancestor(
              of: find.byType(IndexedStack),
              matching: find.byType(ConstrainedBox),
            )
            .first,
      );
      return box.constraints.maxWidth;
    }

    // 看板（index 0）受 maxContentWidth 约束。
    expect(contentMaxWidth(), PactaSpacing.maxContentWidth);

    // 切到计划（index 1）与国策树（index 2）放开为 double.infinity。
    for (final (index, label) in const [(1, '计划'), (2, '国策树')]) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text(label),
        ),
      );
      await pumpShell(tester, frames: 6);
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        index,
      );
      expect(contentMaxWidth(), double.infinity);
    }

    // 切到专注链（index 3）与我的（index 4）恢复 maxContentWidth。
    for (final (index, label) in const [(3, '专注链'), (4, '我的')]) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text(label),
        ),
      );
      await pumpShell(tester, frames: 6);
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        index,
      );
      expect(contentMaxWidth(), PactaSpacing.maxContentWidth);
    }

    await unmountShell(tester);
  });

  testWidgets('跨目的地切换通过 IndexedStack 保留原目的地内部视图状态', (tester) async {
    tester.view.physicalSize = const Size(420, 840);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    // 进入「计划」，从默认「目标」视图切换到「日历」视图。
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('计划'),
      ),
    );
    await pumpShell(tester, frames: 6);
    expect(find.byType(PlanPage), findsOneWidget);

    await tester.tap(
      find.descendant(of: find.byType(PlanPage), matching: find.text('日历')),
    );
    await pumpShell(tester, frames: 10);
    expect(find.byType(PlanCalendarView), findsOneWidget);

    // 切到「我的」再切到「看板」，随后回到「计划」。
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('我的'),
      ),
    );
    await pumpShell(tester, frames: 6);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('看板'),
      ),
    );
    await pumpShell(tester, frames: 6);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('计划'),
      ),
    );
    await pumpShell(tester, frames: 6);

    // 计划页依然停留在刚才选中的「日历」视图而非被重置回「目标」。
    expect(find.byType(PlanCalendarView), findsOneWidget);
    final calendarRect = tester.getRect(find.byType(PlanCalendarView));
    expect(calendarRect.left, greaterThanOrEqualTo(0));
    expect(calendarRect.left, lessThan(420));

    await unmountShell(tester);
  });

  testWidgets('停用账号展示全局停用横幅并在切换目的地时保持可见，恢复后横幅消失', (tester) async {
    const suspendedText = '此用户已停用。新业务操作和同步已暂停；本机保留的流程仍按原时间线继续，恢复后再同步。';
    authRepository.lifecycleStatus = UserLifecycleStatus(
      isSuspended: true,
      suspendedAt: DateTime.utc(2026, 9, 24),
      checkedAt: clock,
    );

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);
    expect(find.text(suspendedText), findsOneWidget);

    // 切换到「我的」后横幅依旧展示在内容区顶部。
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('我的'),
      ),
    );
    await pumpShell(tester, frames: 6);
    expect(find.text(suspendedText), findsOneWidget);

    // 账号恢复正常并写入本地生命周期状态后，横幅应自动消失。
    await tester.runAsync(
      () => LocalUserLifecycleAccess(
        database: database,
        userId: 'shell-user-a',
      ).saveStatus(UserLifecycleStatus(isSuspended: false, checkedAt: clock)),
    );
    await pumpShell(tester, frames: 6);
    expect(find.text(suspendedText), findsNothing);
    expect(find.byIcon(Icons.pause_circle_outline), findsNothing);

    await unmountShell(tester);
  });

  testWidgets('切换账号时清理旧用户的待上传队列、释放旧用户提醒并重建国策树归属键', (tester) async {
    const queueStore = SharedPreferencesCloudAutoUploadQueueStore();
    await tester.runAsync(
      () => queueStore.save(
        'shell-user-a',
        CloudAutoUploadQueue.empty.recordIntent(clock),
      ),
    );
    expect(
      (await tester.runAsync(() => queueStore.load('shell-user-a')))!.hasWork,
      isTrue,
    );

    await tester.pumpWidget(buildShell(queueStore: queueStore));
    await pumpShell(tester);

    expect(notificationService.setUserIdCalls, contains('shell-user-a'));
    final treeBefore = tester.widget<NationalFocusTreePage>(
      find.byType(NationalFocusTreePage, skipOffstage: false),
    );
    expect(treeBefore.key, const ValueKey<String?>('shell-user-a'));
    expect(treeBefore.userId, 'shell-user-a');

    // 切换登录账号为 shell-user-b。
    authRepository.switchUser('shell-user-b');
    await pumpShell(tester, frames: 10);

    expect(notificationService.releaseUserCalls, contains('shell-user-a'));
    final queueAfterSwitch = await tester.runAsync(
      () => queueStore.load('shell-user-a'),
    );
    expect(queueAfterSwitch!.hasWork, isFalse);

    final treeAfter = tester.widget<NationalFocusTreePage>(
      find.byType(NationalFocusTreePage, skipOffstage: false),
    );
    expect(treeAfter.key, const ValueKey<String?>('shell-user-b'));
    expect(treeAfter.userId, 'shell-user-b');

    await unmountShell(tester);
  });
}
