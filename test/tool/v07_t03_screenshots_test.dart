import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/app/pacta_floating_nav_bar.dart';
import 'package:pacta/src/app/pacta_locales.dart';
import 'package:pacta/src/auth/auth_repository.dart';
import 'package:pacta/src/auth/user_lifecycle.dart';
import 'package:pacta/src/auth/user_lifecycle_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_database.dart' hide FocusSession;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/disabled_notifications.dart';
import '../support/test_database.dart';

/// 无头截图：T03 锁定分类后的计划页目标卡与任务行在 360×800 与 1280×800、
/// 亮色与暗色下的最终呈现。默认跳过，运行：
///
/// ```
/// flutter test test/tool/v07_t03_screenshots_test.dart \
///   --dart-define=PACTA_SCREENSHOTS=true
/// ```
///
/// 输出到 `.scratch/v07-t03/`，由多模态读图复核：零分类徽章、零锁图标、
/// 任务行行尾独立 ▶。
const _enabled = bool.fromEnvironment('PACTA_SCREENSHOTS', defaultValue: false);
const _outDir = '.scratch/v07-t03';
const _user = 'shot-t03';

class _FixedAuthRepository implements AuthRepository {
  _FixedAuthRepository(this._userId) {
    _controller.add(_userId);
  }

  final String? _userId;
  final _controller = StreamController<String?>.broadcast();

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
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> signUp({
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<UserLifecycleStatus> getCurrentUserLifecycle() async =>
      UserLifecycleStatus(
        isSuspended: false,
        checkedAt: DateTime.utc(2026, 12),
      );

  @override
  Future<UserPurgeReceipt?> lookupPurgeReceipt(String oldUserId) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!_enabled) return;

  late PactaDatabase database;
  late _FixedAuthRepository authRepository;
  final clock = DateTime.utc(2026, 12, 13, 6);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
    database = openTestDatabase();
    authRepository = _FixedAuthRepository(_user);
  });

  tearDown(() async {
    authRepository.dispose();
    await database.close();
  });

  Future<void> seed() async {
    final access = LocalUserLifecycleAccess(database: database, userId: _user);
    final tasks = LocalTaskRepository(
      database: database,
      userId: _user,
      now: () => clock,
      lifecycleAccess: access,
    );
    final eliteGoal = await tasks.createGoal(
      const GoalDraft(
        title: '完成 v0.7 交付',
        description: '把调研结论落成交付物',
        classification: TaskClassification.elite,
      ),
    );
    await tasks.createTask(
      eliteGoal.id,
      TaskDraft(
        title: '整理本季度的复盘数据',
        classification: TaskClassification.elite,
        estimatedMinutes: 90,
        deadline: DateTime.utc(2026, 12, 15),
      ),
    );
    await tasks.createTask(
      eliteGoal.id,
      const TaskDraft(
        title: '写一版对外说明',
        classification: TaskClassification.elite,
        estimatedMinutes: 45,
      ),
    );
    await tasks.setGoalPinned(eliteGoal.id, isPinned: true);
    final regularGoal = await tasks.createGoal(
      const GoalDraft(
        title: '日常维护',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.createTask(
      regularGoal.id,
      const TaskDraft(
        title: '清空收件箱',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.createTask(
      regularGoal.id,
      const TaskDraft(
        title: '整理会议纪要',
        classification: TaskClassification.regular,
        estimatedMinutes: 30,
      ),
    );
    await tasks.dispose();
  }

  Widget buildShell(Brightness brightness) {
    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepository),
        focusNotificationServiceProvider.overrideWithValue(
          DisabledFocusNotificationService(),
        ),
        displayClockProvider.overrideWithValue(() => clock),
        deviceTimeZoneIdReaderProvider.overrideWithValue(
          () async => 'Asia/Shanghai',
        ),
        taskRepositoryFactoryProvider.overrideWithValue(
          (userId) => LocalTaskRepository(
            database: database,
            userId: userId,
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
        debugShowCheckedModeBanner: false,
        localizationsDelegates: pactaLocalizationsDelegates,
        supportedLocales: pactaSupportedLocales,
        theme: pactaTheme(brightness),
        home: const AppShell(),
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

  Future<void> capture(
    WidgetTester tester,
    Size size,
    Brightness brightness,
    String name,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: buildShell(brightness)),
    );
    await settle(tester);
    // 360dp 下目标卡较多：截取滚动上限以内的首屏，任务行跟随目标卡展开。
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(_outDir).createSync(recursive: true);
      File('$_outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    debugPrint('captured $_outDir/$name.png');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('capture', (tester) async {
    final fontLoader = FontLoader('MiSans')
      ..addFont(rootBundle.load('assets/fonts/MiSans-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/MiSans-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/MiSans-Semibold.ttf'));
    await fontLoader.load();
    await seed();
    await capture(
      tester,
      const Size(360, 800),
      Brightness.light,
      '360-plan-light',
    );
    await capture(
      tester,
      const Size(360, 800),
      Brightness.dark,
      '360-plan-dark',
    );
    await capture(
      tester,
      const Size(1280, 800),
      Brightness.light,
      '1280-plan-light',
    );
    await capture(
      tester,
      const Size(1280, 800),
      Brightness.dark,
      '1280-plan-dark',
    );
  });
}
