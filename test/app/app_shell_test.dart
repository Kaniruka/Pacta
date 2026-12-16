import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/app/pacta_destinations.dart';
import 'package:pacta/src/app/pacta_floating_nav_bar.dart';
import 'package:pacta/src/app/pacta_locales.dart';
import 'package:pacta/src/auth/auth_repository.dart';
import 'package:pacta/src/auth/user_lifecycle.dart';
import 'package:pacta/src/auth/user_lifecycle_models.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/plan/plan_calendar_view.dart';
import 'package:pacta/src/practice/practice_page.dart';
import 'package:pacta/src/profile/avatar_image.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/sync/cloud_auto_upload_queue.dart';
import 'package:pacta/src/sync/cloud_auto_upload_signal.dart';
import 'package:pacta/src/tasks/task_database.dart' show PactaDatabase;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_page_header.dart';
import 'package:pacta/src/update/compatibility_policy.dart';
import 'package:pacta/src/update/forced_update_gate.dart';
import 'package:pacta/src/update/update_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/disabled_notifications.dart';
import '../support/national_focus_toolbar.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PactaDatabase database;
  late _SwitchableAuthRepository authRepository;
  late OwnerTrackingNotificationService notificationService;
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
    notificationService = OwnerTrackingNotificationService();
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

  Widget buildShell({
    CloudAutoUploadQueueStore? queueStore,
    UpdateController? updateController,
  }) {
    return ProviderScope(
      overrides: [
        if (updateController != null)
          updateControllerProvider.overrideWithValue(updateController),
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

  void useView(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Finder floatingDestination(String label) => find.descendant(
    of: find.byType(PactaFloatingNavBar),
    matching: find.text(label),
  );

  int shellIndex(WidgetTester tester) => tester
      .widget<IndexedStack>(
        find.byKey(const ValueKey('app-shell-destinations')),
      )
      .index!;

  double navOpacity(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find
            .ancestor(
              of: find.byType(PactaFloatingNavBar),
              matching: find.byType(AnimatedOpacity),
            )
            .first,
      )
      .opacity;

  test('四个目的地共用同一枚 Lucide 线性图标', () {
    for (final destination in pactaDestinations) {
      expect(destination.selectedIcon, destination.icon);
      expect(destination.icon.fontFamily, 'Lucide');
      expect(destination.icon.fontPackage, 'lucide_icons_flutter');
    }
  });

  testWidgets('360×800 使用悬浮胶囊底栏，恰有四个目的地且选中项图文同包', (tester) async {
    useView(tester, const Size(360, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    // 移动端不再有 Material NavigationBar，也没有侧栏。
    expect(find.byType(PactaFloatingNavBar), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsNothing);

    // 恰好四个一级目的地，按固定顺序。
    const labels = ['计划', '践行', '数据', '我的'];
    for (final label in labels) {
      expect(floatingDestination(label), findsOneWidget);
    }
    expect(
      find.descendant(
        of: find.byType(PactaFloatingNavBar),
        matching: find.text('看板'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(PactaFloatingNavBar),
        matching: find.text('国策树'),
      ),
      findsNothing,
      reason: '国策树只是践行内部的二级视图',
    );

    // 选中项是一整枚胶囊：图标与标题都在同一枚内层胶囊里。
    final activeCapsule = find.byKey(
      const ValueKey('floating-nav-active-capsule'),
    );
    expect(activeCapsule, findsOneWidget);
    expect(
      find.descendant(of: activeCapsule, matching: find.text('计划')),
      findsOneWidget,
      reason: '选中标题必须包在胶囊内，而不是悬在胶囊外',
    );
    expect(
      find.descendant(
        of: activeCapsule,
        matching: find.byIcon(LucideIcons.calendarDays),
      ),
      findsOneWidget,
      reason: '选中图标与标题同包',
    );
    // 胶囊高度容纳图标 + 标题两行，不再只包图标。
    expect(
      tester.getSize(activeCapsule).height,
      greaterThanOrEqualTo(48),
      reason: '内层胶囊包住整列图标与标题',
    );

    // 逐一切换目的地：外壳 IndexedStack 跟随，胶囊选中项跟随。
    for (var index = 0; index < labels.length; index++) {
      await tester.tap(floatingDestination(labels[index]));
      await pumpShell(tester, frames: 6);
      expect(shellIndex(tester), index, reason: '点击「${labels[index]}」');
      final capsule = find.byKey(const ValueKey('floating-nav-active-capsule'));
      expect(
        find.descendant(of: capsule, matching: find.text(labels[index])),
        findsOneWidget,
      );
    }

    await unmountShell(tester);
  });

  testWidgets('悬浮底栏为 60dp 磨砂双层轻影胶囊，选中胶囊饱满同心且动效取统一令牌', (tester) async {
    useView(tester, const Size(360, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    expect(PactaFloatingNavBar.height, 60);
    expect(PactaFloatingNavBar.horizontalMargin, PactaSpacing.lg);
    expect(PactaFloatingNavBar.bottomMargin, PactaSpacing.md);
    expect(PactaFloatingNavBar.contentPadding, PactaSpacing.xs);

    final surface = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('floating-nav-surface')),
    );
    final shellDecoration = surface.decoration as BoxDecoration;
    expect(shellDecoration.color, isNull, reason: '阴影层不铺底色，避免挡住磨砂');
    expect(shellDecoration.boxShadow, hasLength(2), reason: '远影 + 近影两层柔和阴影');
    expect(
      shellDecoration.boxShadow![0].color,
      PactaSurfaces.glassShadowFarLight,
    );
    expect(shellDecoration.boxShadow![0].blurRadius, 20);
    expect(shellDecoration.boxShadow![0].offset, const Offset(0, 6));
    expect(
      shellDecoration.boxShadow![1].color,
      PactaSurfaces.glassShadowNearLight,
    );
    expect(shellDecoration.boxShadow![1].blurRadius, 4);
    expect(shellDecoration.boxShadow![1].offset, const Offset(0, 2));

    final backdrop = find.descendant(
      of: find.byType(PactaFloatingNavBar),
      matching: find.byType(BackdropFilter),
    );
    expect(backdrop, findsOneWidget);
    expect(
      tester.widget<BackdropFilter>(backdrop).filter,
      isA<ui.ImageFilter>(),
    );

    final glass = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('floating-nav-glass')),
    );
    final glassDecoration = glass.decoration as BoxDecoration;
    expect(glassDecoration.color, PactaSurfaces.glassBarFillLight);
    final glassBorder = glassDecoration.border! as Border;
    expect(glassBorder.top.color, PactaSurfaces.glassBarEdgeLight);
    expect(glassBorder.top.width, 1);

    final capsuleFinder = find.byKey(
      const ValueKey('floating-nav-active-capsule'),
    );
    final capsule = tester.widget<AnimatedContainer>(capsuleFinder);
    final capsuleDecoration = capsule.decoration! as BoxDecoration;
    expect(capsuleDecoration.gradient, isA<LinearGradient>());
    expect(capsuleDecoration.color, isNull);
    final capsuleBorder = capsuleDecoration.border! as Border;
    expect(capsuleBorder.top.color, PactaSurfaces.glassCapsuleEdgeLight);
    expect(capsuleDecoration.boxShadow, hasLength(1));
    expect(
      capsuleDecoration.boxShadow!.single.color,
      PactaSurfaces.glassShadowNearLight,
    );
    expect(capsule.duration, PactaMotion.selectionDuration);
    expect(capsule.curve, PactaMotion.curve);

    // 外胶囊与选中胶囊同心：上下各留 4dp，胶囊内部文字不顶边。
    final barRect = tester.getRect(
      find.byKey(const ValueKey('floating-nav-surface')),
    );
    final capsuleRect = tester.getRect(capsuleFinder);
    expect(barRect.height, 60);
    expect(capsuleRect.height, closeTo(60 - PactaSpacing.xs * 2, 0.5));
    expect(capsuleRect.top - barRect.top, closeTo(PactaSpacing.xs, 0.5));
    expect(barRect.bottom - capsuleRect.bottom, closeTo(PactaSpacing.xs, 0.5));
    final capsuleIconRect = tester.getRect(
      find.descendant(
        of: capsuleFinder,
        matching: find.byIcon(LucideIcons.calendarDays),
      ),
    );
    final capsuleLabelRect = tester.getRect(
      find.descendant(of: capsuleFinder, matching: find.text('计划')),
    );
    expect(capsuleIconRect.top - capsuleRect.top, greaterThanOrEqualTo(3));
    expect(
      capsuleRect.bottom - capsuleLabelRect.bottom,
      greaterThanOrEqualTo(3),
    );
    expect(
      capsuleIconRect.center.dx,
      closeTo(capsuleLabelRect.center.dx, 0.5),
      reason: '图标与标题同轴居中',
    );

    expect(
      find.descendant(
        of: find.byType(PactaFloatingNavBar),
        matching: find.byIcon(LucideIcons.user),
      ),
      findsOneWidget,
      reason: '无头像时「我的」回退到线性 person 图标',
    );

    await unmountShell(tester);
  });

  testWidgets('深色悬浮底栏使用暗色磨砂填充与高光描边', (tester) async {
    useView(tester, const Size(360, 800));
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.dark),
        home: Scaffold(
          bottomNavigationBar: PactaFloatingNavBar(
            selected: PactaDestination.plan,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final glass = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('floating-nav-glass')),
    );
    final decoration = glass.decoration as BoxDecoration;
    expect(decoration.color, PactaSurfaces.glassBarFillDark);
    expect(
      (decoration.border! as Border).top.color,
      PactaSurfaces.glassBarEdgeDark,
    );
    final capsule = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('floating-nav-active-capsule')),
    );
    final capsuleDecoration = capsule.decoration! as BoxDecoration;
    expect(
      (capsuleDecoration.border! as Border).top.color,
      PactaSurfaces.glassCapsuleEdgeDark,
    );
    expect(
      capsuleDecoration.boxShadow!.single.color,
      PactaSurfaces.glassShadowNearDark,
    );
  });

  testWidgets('滚动页面底部铺渐隐遮罩，国策树全幅画布不铺遮罩', (tester) async {
    useView(tester, const Size(360, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    final scrim = find.byKey(const ValueKey('bottom-nav-scrim'));
    expect(scrim, findsOneWidget);
    final scrimPointer = find
        .ancestor(of: scrim, matching: find.byType(IgnorePointer))
        .first;
    expect(tester.widget<IgnorePointer>(scrimPointer).ignoring, isTrue);
    final gradient =
        (tester.widget<DecoratedBox>(scrim).decoration as BoxDecoration)
                .gradient!
            as LinearGradient;
    final pageColor = PactaSurfaces.of(tester.element(scrim)).page;
    expect(gradient.colors.first.a, 0);
    expect(gradient.colors.last, pageColor);

    await tester.tap(floatingDestination('践行'));
    await pumpShell(tester, frames: 6);
    expect(
      find.byKey(const ValueKey('bottom-nav-scrim')),
      findsNothing,
      reason: '国策树全幅画布保持通到底缘',
    );

    await unmountShell(tester);
  });

  testWidgets('我的页滚到底时末项停在悬浮底栏上方并保留底部留白', (tester) async {
    useView(tester, const Size(360, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);
    await tester.tap(floatingDestination('我的'));
    await pumpShell(tester, frames: 6);

    final scrollable = find
        .descendant(
          of: find.byKey(const ValueKey('my-page')),
          matching: find.byType(Scrollable),
        )
        .first;
    final state = tester.state<ScrollableState>(scrollable);
    state.position.jumpTo(state.position.maxScrollExtent);
    await pumpShell(tester, frames: 4);

    final lastTile = find.byKey(const ValueKey('my-about-entry'));
    expect(lastTile, findsOneWidget);
    final barTop = tester
        .getRect(find.byKey(const ValueKey('floating-nav-surface')))
        .top;
    final lastBottom = tester.getRect(lastTile).bottom;
    expect(
      lastBottom,
      lessThanOrEqualTo(barTop - PactaSpacing.bottomBarClearance + 0.5),
      reason: '末项不被胶囊压盖，且与底栏保持一档留白',
    );

    await unmountShell(tester);
  });

  testWidgets('「我的」Tab 使用 24dp 圆形账号头像，选中时在槽内绘制主蓝圆环', (tester) async {
    useView(tester, const Size(360, 800));
    final avatarBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
    );
    final profileRepository = LocalProfileRepository(
      database: database,
      userId: 'shell-user-a',
      now: () => clock,
    );
    await profileRepository.saveProfile(
      displayName: '测试账号',
      avatar: ProfileAvatar(bytes: avatarBytes, mimeType: 'image/png'),
    );
    await profileRepository.dispose();

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    final avatar = find.descendant(
      of: find.byType(PactaFloatingNavBar),
      matching: find.byType(PactaNavAvatar),
    );
    expect(avatar, findsOneWidget);
    expect(tester.getSize(avatar), const Size.square(24));
    expect(
      find.descendant(
        of: avatar,
        matching: find.byWidgetPredicate(
          (widget) => widget is Image && widget.image is MemoryImage,
          description: 'MemoryImage 账号头像',
        ),
      ),
      findsOneWidget,
      reason: '有头像时渲染账号头像而不是 person 图标',
    );

    await tester.tap(floatingDestination('我的'));
    await pumpShell(tester, frames: 6);
    expect(shellIndex(tester), 3);

    final ring = tester.widget<DecoratedBox>(
      find.descendant(of: avatar, matching: find.byType(DecoratedBox)).first,
    );
    final decoration = ring.decoration as BoxDecoration;
    expect(decoration.shape, BoxShape.circle);
    final border = decoration.border! as Border;
    expect(border.top.width, PactaNavAvatar.ringWidth);
    expect(
      border.top.color,
      pactaTheme(Brightness.light).colorScheme.primary,
      reason: '选中时圆环取品牌主蓝',
    );

    await unmountShell(tester);
  });

  testWidgets('践行内部切换国策树与专注链，IndexedStack 保留两页状态', (tester) async {
    useView(tester, const Size(360, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);
    await tester.tap(floatingDestination('践行'));
    await pumpShell(tester, frames: 6);

    expect(find.byType(PracticePage), findsOneWidget);
    final views = find.byKey(const ValueKey('practice-views'));
    expect(tester.widget<IndexedStack>(views).index, PracticeView.tree.index);
    expect(find.byType(NationalFocusTreePage), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('practice-switcher-focus')));
    await pumpShell(tester, frames: 6);
    expect(tester.widget<IndexedStack>(views).index, PracticeView.focus.index);

    await tester.tap(find.byKey(const ValueKey('practice-switcher-tree')));
    await pumpShell(tester, frames: 6);
    expect(tester.widget<IndexedStack>(views).index, PracticeView.tree.index);
    expect(
      find.byType(NationalFocusTreePage),
      findsOneWidget,
      reason: '两页常驻，切回不重建',
    );

    await unmountShell(tester);
  });

  testWidgets('1280×800 使用侧边 NavigationRail：四目的地垂直居中且无悬浮底栏', (tester) async {
    useView(tester, const Size(1280, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(PactaFloatingNavBar), findsNothing);

    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.labelType, NavigationRailLabelType.all);
    expect(rail.groupAlignment, 0.0, reason: '四个目的地垂直居中');
    expect(rail.destinations, hasLength(4));
    expect(
      [for (final item in pactaDestinations) item.label],
      ['计划', '践行', '数据', '我的'],
    );

    double contentMaxWidth() {
      final box = tester.widget<ConstrainedBox>(
        find
            .ancestor(
              of: find.byKey(const ValueKey('app-shell-destinations')),
              matching: find.byType(ConstrainedBox),
            )
            .first,
      );
      return box.constraints.maxWidth;
    }

    // 计划与践行自己按阅读线排版：外壳放开为全幅。
    for (final (index, label) in const [(0, '计划'), (1, '践行')]) {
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

    // 数据沿用原看板的 960dp 阅读线，我的同样收在阅读线内。
    for (final (index, label) in const [(2, '数据'), (3, '我的')]) {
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

  testWidgets('四个目的地分别承载计划、践行、数据与我的页面', (tester) async {
    useView(tester, const Size(360, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);
    // 计划是默认启动页。
    expect(find.byType(PlanPage), findsOneWidget);
    expect(shellIndex(tester), PactaDestination.plan.index);

    await tester.tap(floatingDestination('数据'));
    await pumpShell(tester, frames: 6);
    expect(find.byType(DataPage), findsOneWidget);

    await tester.tap(floatingDestination('我的'));
    await pumpShell(tester, frames: 6);
    expect(find.byType(MyPage), findsOneWidget);

    await unmountShell(tester);
  });

  testWidgets('设备偏好里的启动页决定冷启动落点', (tester) async {
    SharedPreferences.setMockInitialValues({
      'pacta.device.startup_destination.v1': 'data',
    });
    useView(tester, const Size(360, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    expect(shellIndex(tester), PactaDestination.data.index);
    expect(find.byType(DataPage), findsOneWidget);

    await unmountShell(tester);
  });

  testWidgets('践行切换器浮在国策树画布之上，沉浸画布随开关收起', (tester) async {
    useView(tester, const Size(360, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);
    await tester.tap(floatingDestination('践行'));
    await pumpShell(tester, frames: 6);

    expect(find.byType(NationalFocusTreePage), findsOneWidget);
    final surface = find
        .ancestor(
          of: find.byKey(const ValueKey('national-focus-canvas')),
          matching: find.byType(RawGestureDetector),
        )
        .first;
    final canvasRect = tester.getRect(surface);
    expect(canvasRect.top, 0, reason: '画布铺到视口上缘');
    expect(canvasRect.height, 800, reason: '切换器是浮层，不占画布高度');

    final switcher = find.byType(PracticeSwitcher);
    expect(switcher, findsOneWidget);
    expect(
      tester.getRect(switcher).bottom,
      greaterThan(canvasRect.top),
      reason: '切换器叠在画布上，而不是单独占一行',
    );

    await tapNationalFocusTool(
      tester,
      nationalFocusImmersiveKey,
      settle: () => pumpShell(tester, frames: 10),
    );
    final animatedOpacity = tester.widget<AnimatedOpacity>(
      find.ancestor(of: switcher, matching: find.byType(AnimatedOpacity)),
    );
    expect(animatedOpacity.opacity, 0, reason: '沉浸画布同时收起切换器');
    expect(
      tester
          .widget<IgnorePointer>(
            find
                .ancestor(of: switcher, matching: find.byType(IgnorePointer))
                .first,
          )
          .ignoring,
      isTrue,
    );
    expect(
      find.byKey(const ValueKey('national-focus-immersive-restore')),
      findsOneWidget,
    );
    expect(navOpacity(tester), 0, reason: '沉浸画布同时隐藏底部导航栏');
    expect(
      tester
          .widget<IgnorePointer>(
            find
                .ancestor(
                  of: find.byType(PactaFloatingNavBar),
                  matching: find.byType(IgnorePointer),
                )
                .first,
          )
          .ignoring,
      isTrue,
      reason: '隐藏中的底栏不能拦截画布手势',
    );

    await tester.tap(
      find.byKey(const ValueKey('national-focus-immersive-restore')),
    );
    await pumpShell(tester, frames: 6);
    expect(
      tester
          .widget<AnimatedOpacity>(
            find.ancestor(of: switcher, matching: find.byType(AnimatedOpacity)),
          )
          .opacity,
      1,
    );
    expect(navOpacity(tester), 1, reason: '恢复控件后底部导航栏滑回');

    await unmountShell(tester);
  });

  testWidgets('1280×800 沉浸画布保留右下角恢复浮钮，侧栏不随沉浸隐藏', (tester) async {
    useView(tester, const Size(1280, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('践行'),
      ),
    );
    await pumpShell(tester, frames: 6);
    expect(find.byType(NationalFocusTreePage), findsOneWidget);

    await tapNationalFocusTool(
      tester,
      nationalFocusImmersiveKey,
      settle: () => pumpShell(tester, frames: 10),
    );
    expect(
      find.byKey(const ValueKey('national-focus-tool-dock')),
      findsNothing,
      reason: '沉浸隐藏工具坞',
    );
    final restore = find.byKey(
      const ValueKey('national-focus-immersive-restore'),
    );
    expect(restore, findsOneWidget, reason: '宽屏同样保留恢复出口');
    final restoreRect = tester.getRect(restore);
    expect(restoreRect.right, closeTo(1280 - 24, 0.5), reason: '停靠宽屏页边距');
    expect(restoreRect.bottom, closeTo(800 - 16, 0.5), reason: '停靠右下角');
    expect(
      find.byType(NavigationRail),
      findsOneWidget,
      reason: '宽屏侧栏常驻，切换目的地本身也能复位沉浸',
    );

    await tester.tap(restore);
    await pumpShell(tester, frames: 6);
    expect(
      find.byKey(const ValueKey('national-focus-tool-dock')),
      findsOneWidget,
    );

    await unmountShell(tester);
  });

  testWidgets('国策树画布铺到状态栏下方，其他目的地保留顶部安全区', (tester) async {
    useView(tester, const Size(360, 800));
    tester.view.padding = const FakeViewPadding(top: 24);
    tester.view.viewPadding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);
    final stack = find.byKey(const ValueKey('app-shell-destinations'));
    expect(tester.getRect(stack).top, 24, reason: '普通目的地仍从状态栏下方开始');

    await tester.tap(floatingDestination('践行'));
    await pumpShell(tester, frames: 6);
    expect(tester.getRect(stack).top, 0, reason: '画出目的地放开顶部安全区，画布可铺到状态栏下方');
    final surface = find
        .ancestor(
          of: find.byKey(const ValueKey('national-focus-canvas')),
          matching: find.byType(RawGestureDetector),
        )
        .first;
    expect(tester.getRect(surface).top, 0, reason: '画布从视口上缘铺起');
    final header = find.descendant(
      of: find.byType(PracticePage),
      matching: find.byType(PactaPageHeader),
    );
    expect(
      tester.getRect(header).top,
      24 + PactaSpacing.lg,
      reason: '浮层页头自己让出状态栏高度，与画布取景同源',
    );

    // 专注链不是全幅画布，回到普通安全区布局，页头落在同一阅读线。
    await tester.tap(find.byKey(const ValueKey('practice-switcher-focus')));
    await pumpShell(tester, frames: 6);
    expect(tester.getRect(header).top, 24 + PactaSpacing.lg);

    await unmountShell(tester);
  });

  testWidgets('沉浸状态下切到专注链或切换目的地都会恢复底部导航栏', (tester) async {
    useView(tester, const Size(360, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);
    await tester.tap(floatingDestination('践行'));
    await pumpShell(tester, frames: 6);
    await tapNationalFocusTool(
      tester,
      nationalFocusImmersiveKey,
      settle: () => pumpShell(tester, frames: 10),
    );
    expect(navOpacity(tester), 0);

    // 沉浸时切换器被淡出且不接收点击，用同一回调模拟内部视图切换。
    final switcher = tester.widget<SegmentedButton<PracticeView>>(
      find.byKey(const ValueKey('practice-switcher')),
    );
    switcher.onSelectionChanged!({PracticeView.focus});
    await pumpShell(tester, frames: 6);
    expect(shellIndex(tester), PactaDestination.practice.index);
    expect(find.byType(FocusChainPage), findsOneWidget);
    expect(navOpacity(tester), 1, reason: '切到专注链必须复位沉浸态');

    // 回到国策树时沉浸已复位，工具坞与底栏同时可见。
    await tester.tap(find.byKey(const ValueKey('practice-switcher-tree')));
    await pumpShell(tester, frames: 6);
    expect(
      find.byKey(const ValueKey('national-focus-tool-dock')),
      findsOneWidget,
    );
    expect(navOpacity(tester), 1);

    // 再次进入沉浸后切换一级目的地，也要恢复底栏。
    await tapNationalFocusTool(
      tester,
      nationalFocusImmersiveKey,
      settle: () => pumpShell(tester, frames: 10),
    );
    expect(navOpacity(tester), 0);
    tester
        .widget<PactaFloatingNavBar>(find.byType(PactaFloatingNavBar))
        .onSelected(PactaDestination.plan);
    await pumpShell(tester, frames: 6);
    expect(shellIndex(tester), PactaDestination.plan.index);
    expect(find.byType(PlanPage), findsOneWidget);
    expect(navOpacity(tester), 1, reason: '切换目的地必须复位沉浸态');

    await unmountShell(tester);
  });

  testWidgets('启动页为践行时，国策树视图顶部也显示待确认提醒', (tester) async {
    SharedPreferences.setMockInitialValues({
      'pacta.device.startup_destination.v1': 'practice',
    });
    useView(tester, const Size(360, 800));

    // 一张已点亮、跨过下一结算点的卡片：树页打开时会被结算为待今日确认。
    final nationalFocus = LocalNationalFocusRepository(
      database: database,
      userId: 'shell-user-a',
      now: () => clock,
      lifecycleAccess: LocalUserLifecycleAccess(
        database: database,
        userId: 'shell-user-a',
      ),
    );
    final card = await nationalFocus.createCard(
      const NationalFocusCardDraft(
        name: '坐到书桌前',
        triggerCondition: '坐到书桌前',
        action: '先写下今天的第一步',
      ),
    );
    await nationalFocus.placeCard(cardId: card.id, parentId: null);
    await nationalFocus.lightCard(card.id);
    // 用同一张表上的「明天」仓储结算一次：卡片进入待今日确认，外壳里
    // 固定时钟的仓储读到的是已落库的状态。
    final tomorrow = LocalNationalFocusRepository(
      database: database,
      userId: 'shell-user-a',
      now: () => clock.add(const Duration(days: 1)),
      lifecycleAccess: LocalUserLifecycleAccess(
        database: database,
        userId: 'shell-user-a',
      ),
    );
    await tomorrow.settleDueCheckpoints();
    await tomorrow.dispose();
    await nationalFocus.dispose();

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    // 践行默认落在国策树：待确认提醒现在由树页自身的确认横幅承载，
    // 不再额外叠加一条只负责跳转的启动提醒。
    expect(shellIndex(tester), PactaDestination.practice.index);
    expect(find.byType(NationalFocusTreePage), findsOneWidget);
    expect(
      find.byKey(const ValueKey('national-focus-confirm-banner')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('pacta-startup-alert-daily-confirmation')),
      findsNothing,
    );
    expect(find.text('今日有 1 个国策节点待确认'), findsOneWidget);

    await unmountShell(tester);
  });

  testWidgets('跨目的地切换通过 IndexedStack 保留原目的地内部视图状态', (tester) async {
    useView(tester, const Size(360, 800));

    await tester.pumpWidget(buildShell());
    await pumpShell(tester);

    // 计划默认落在「目标」视图，切到「日历」。
    expect(find.byType(PlanPage), findsOneWidget);
    await tester.tap(
      find.descendant(of: find.byType(PlanPage), matching: find.text('日历')),
    );
    await pumpShell(tester, frames: 10);
    expect(find.byType(PlanCalendarView), findsOneWidget);

    // 切到「我的」再切到「数据」，随后回到「计划」。
    await tester.tap(floatingDestination('我的'));
    await pumpShell(tester, frames: 6);
    await tester.tap(floatingDestination('数据'));
    await pumpShell(tester, frames: 6);
    await tester.tap(floatingDestination('计划'));
    await pumpShell(tester, frames: 6);

    // 计划页依然停留在刚才选中的「日历」视图而非被重置回「目标」。
    expect(find.byType(PlanCalendarView), findsOneWidget);
    final calendarRect = tester.getRect(find.byType(PlanCalendarView));
    expect(calendarRect.left, greaterThanOrEqualTo(0));
    expect(calendarRect.left, lessThan(360));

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
    await tester.tap(floatingDestination('我的'));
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
        CloudAutoUploadQueue.empty.recordIntent(
          CloudAutoUploadScope.planScheduleNotes,
          clock,
        ),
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

  testWidgets('专注在应用内结算后，等待中的强制更新立即锁定', (tester) async {
    useView(tester, const Size(390, 844));
    final update = UpdateController(
      currentVersion: '0.6.1+8',
      platformKey: 'android-arm64',
      localSnapshotSchemaVersion: 7,
    );
    addTearDown(update.dispose);

    await tester.pumpWidget(buildShell(updateController: update));
    await pumpShell(tester);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(AppShell)),
    );
    final focusRepository = container.read(focusRepositoryProvider);
    final taskRepository = container.read(taskRepositoryProvider);
    final goal = await taskRepository.createGoal(
      const GoalDraft(title: '目标', classification: TaskClassification.regular),
    );
    final task = await taskRepository.createTask(
      goal.id,
      const TaskDraft(title: '任务', classification: TaskClassification.regular),
    );
    final session = await focusRepository.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 10),
    );
    await pumpShell(tester);

    // 专注进行中收到强制信号：先只冻结同步，界面不被覆盖。
    update.applyCloudPolicy(
      const CompatibilityPolicy(
        source: CompatibilitySource.cloud,
        minSnapshotSchemaVersion: 8,
      ),
    );
    await pumpShell(tester);
    expect(update.gate.phase, ForcedUpdatePhase.deferred);

    // 会话在应用内结算：状态流立刻把门从等待升级为锁定。
    await focusRepository.markSessionFailed(
      sessionId: session.id,
      failureReason: '分心',
    );
    await pumpShell(tester);
    expect(update.isForcedLocked, isTrue);
    expect(update.gate.trigger, ForcedUpdateTrigger.focusSettled);

    await unmountShell(tester);
  });

  testWidgets('预约进行中收到强制信号时不覆盖当前预约，取消后立即锁定', (tester) async {
    useView(tester, const Size(390, 844));
    final update = UpdateController(
      currentVersion: '0.6.1+8',
      platformKey: 'android-arm64',
      localSnapshotSchemaVersion: 7,
    );
    addTearDown(update.dispose);

    await tester.pumpWidget(buildShell(updateController: update));
    await pumpShell(tester);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(AppShell)),
    );
    final focusRepository = container.read(focusRepositoryProvider);
    final taskRepository = container.read(taskRepositoryProvider);
    final goal = await taskRepository.createGoal(
      const GoalDraft(title: '目标', classification: TaskClassification.regular),
    );
    final task = await taskRepository.createTask(
      goal.id,
      const TaskDraft(title: '任务', classification: TaskClassification.regular),
    );
    final appointment = await focusRepository.startAppointment(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 10),
    );
    await pumpShell(tester);

    // 预约进行中收到强制信号：先冻结同步、保持 deferred；取消预约后流立刻升级为锁定。
    update.applyCloudPolicy(
      const CompatibilityPolicy(
        source: CompatibilitySource.cloud,
        minSnapshotSchemaVersion: 8,
      ),
    );
    await pumpShell(tester);
    expect(update.isForcedDeferred, isTrue);
    expect(update.isForcedLocked, isFalse);

    await focusRepository.cancelAppointment(
      appointmentId: appointment.id,
      failureReason: '临时调整',
    );
    await pumpShell(tester);
    expect(update.isForcedLocked, isTrue);

    await unmountShell(tester);
  });
}
