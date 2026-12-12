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
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_database.dart' hide FocusSession;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/disabled_notifications.dart';
import '../support/focus_session_seed.dart';
import '../support/test_database.dart';

/// 无头截图：四目的地外壳在 360×800 与 1280×800 下的底栏留白、启动提醒
/// 与只读 `数据`。默认跳过，运行：
///
/// ```
/// flutter test test/tool/v07_wave1_screenshots_test.dart \
///   --dart-define=PACTA_SCREENSHOTS=true
/// ```
///
/// 输出到 `.scratch/v07-t04/`，由多模态读图复核。
const _enabled = bool.fromEnvironment('PACTA_SCREENSHOTS', defaultValue: false);
const _outDir = '.scratch/v07-t06';
const _user = 'shot-user';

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
  final clock = DateTime.utc(2026, 12, 10, 6); // 上海 14:00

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
          id: 'shot-day-$day',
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
    // 一张已点亮、跨过下一结算点的卡片：启动页为践行时出现待确认提醒。
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: _user,
      now: () => clock,
      lifecycleAccess: access,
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
    final child = await tree.createCard(
      const NationalFocusCardDraft(
        name: '早起 30 分不刷流',
        triggerCondition: '闹钟响后先坐起来',
        action: '把手机放到房间另一侧',
      ),
    );
    await tree.placeCard(cardId: child.id, parentId: card.id);
    await tree.lightCard(child.id);
    final dark = await tree.createCard(
      const NationalFocusCardDraft(
        name: '运动 20 分钟',
        triggerCondition: '晚饭后',
        action: '下楼快走一圈',
      ),
    );
    await tree.placeCard(cardId: dark.id, parentId: null);
    await tree.extinguishCard(cardId: dark.id, failureReason: '连续加班');
    final tomorrow = LocalNationalFocusRepository(
      database: database,
      userId: _user,
      now: () => clock.add(const Duration(days: 1)),
      lifecycleAccess: access,
    );
    await tomorrow.settleDueCheckpoints();
    await tomorrow.dispose();
    await tree.dispose();
    final schedules = LocalScheduleRepository(
      database: database,
      userId: _user,
      now: () => clock,
      lifecycleAccess: access,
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
    await schedules.dispose();
    await tasks.dispose();
  }

  Widget buildShell({
    Brightness brightness = Brightness.light,
    TargetPlatform? platform,
  }) {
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
        theme: platform == null
            ? pactaTheme(brightness)
            : pactaTheme(brightness).copyWith(platform: platform),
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
    String name, {
    Brightness brightness = Brightness.light,
    TargetPlatform? platform,
    bool focusChain = false,
    bool immersive = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: buildShell(brightness: brightness, platform: platform),
      ),
    );
    await settle(tester);
    final inRail = find.descendant(
      of: find.byType(NavigationRail),
      matching: find.text('践行'),
    );
    final target = size.width >= 840
        ? inRail
        : find.descendant(
            of: find.byType(PactaFloatingNavBar),
            matching: find.text('践行'),
          );
    await tester.tap(target);
    await settle(tester);
    if (focusChain) {
      await tester.tap(find.byKey(const ValueKey('practice-switcher-focus')));
      await settle(tester);
    }
    if (immersive) {
      await tester.tap(
        find.byKey(const ValueKey('national-focus-immersive-toggle')),
      );
      await settle(tester);
    }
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
    // 真实 MiSans 参与排版：截图里的中文可读，才能用肉眼核对留白与胶囊。
    final fontLoader = FontLoader('MiSans')
      ..addFont(rootBundle.load('assets/fonts/MiSans-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/MiSans-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/MiSans-Semibold.ttf'));
    await fontLoader.load();
    await tester.runAsync(_loadMaterialIcons);
    await seed();
    for (final brightness in Brightness.values) {
      final suffix = brightness.name;
      await capture(
        tester,
        const Size(360, 800),
        '360-tree-$suffix',
        brightness: brightness,
      );
      await capture(
        tester,
        const Size(360, 800),
        '360-focus-$suffix',
        brightness: brightness,
        focusChain: true,
      );
      await capture(
        tester,
        const Size(1280, 800),
        '1280-tree-$suffix',
        brightness: brightness,
        platform: TargetPlatform.windows,
      );
      await capture(
        tester,
        const Size(1280, 800),
        '1280-focus-$suffix',
        brightness: brightness,
        platform: TargetPlatform.windows,
        focusChain: true,
      );
    }
    await capture(
      tester,
      const Size(360, 800),
      '360-tree-immersive',
      immersive: true,
    );
  });
}

/// 图标字体不在测试 asset bundle 内：从 Flutter SDK 缓存直接注册，避免
/// 截图里所有图标都退化成方框。
Future<void> _loadMaterialIcons() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final file = File(
    '$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  );
  if (!file.existsSync()) return;
  final bytes = await file.readAsBytes();
  final loader = FontLoader('MaterialIcons')
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
}
