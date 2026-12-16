import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_strengthening_page.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/notifications/focus_notification_settings_page.dart';
import 'package:pacta/src/profile/avatar_picker.dart';
import 'package:pacta/src/profile/profile_edit_page.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';
import 'package:pacta/src/ui/pacta_page_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/disabled_notifications.dart';
import '../support/fake_auth_repository.dart';
import '../support/national_focus_toolbar.dart';
import '../support/plan_navigation.dart';
import '../support/test_database.dart';

/// 跨页 chrome 与视口布局守卫：
/// 1. 设置与我的页去冗余文案与内嵌按钮；
/// 2. 下必为例管理页唯一标题与溢出菜单；
/// 3. 国策树画布填满视口且悬浮「适应屏幕」不压住节点；
/// 4. 计划页分区小标题对齐与 2.0x 字号零溢出；
/// 5. 20:9 长屏正文顶对齐，紧贴 AppBar。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('设置与我的页去冗余', () {
    testWidgets('通知与设备权限页不再内嵌跳转按钮，全部使用分组列表', (tester) async {
      useTestView(tester, const Size(800, 2000));
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: FocusNotificationSettingsPage(
            service: DisabledFocusNotificationService(),
            isAndroid: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PactaSectionHeader), findsNWidgets(3));
      expect(find.byType(PactaGroupedList), findsNWidgets(3));
      expect(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.byType(TextButton),
        ),
        findsNothing,
        reason: '整行可点后，ListTile 副标题里不得再塞跳转按钮',
      );
      for (final section in ['后台运行与系统权限', '后台倒计时与专注通知', '定时提醒']) {
        expect(find.text(section), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('我的与数据不再出现 MiSans 声明、专注记录核对与仅本机生效', (tester) async {
      final removed = ['本应用使用 MiSans 字体', '专注记录核对', '仅本机生效'];
      await tester.pumpWidget(
        PactaApp(
          authRepository: FakeAuthRepository()..signedInUser = 'guard-my',
        ),
      );
      await tester.pumpAndSettle();
      // 默认启动页是计划；数据承接原看板的只读分析面。
      expect(find.byType(PlanPage), findsOneWidget);
      await openData(tester);
      expect(find.byType(DataPage), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PactaPageHeader),
          matching: find.text('数据'),
        ),
        findsOneWidget,
      );
      for (final text in removed) {
        expect(
          find.textContaining(text),
          findsNothing,
          reason: '数据不再出现已移除声明：$text',
        );
      }

      await openProfile(tester);
      expect(find.byType(MyPage), findsOneWidget);
      for (final text in removed) {
        expect(
          find.textContaining(text),
          findsNothing,
          reason: '我的页不再出现已移除声明：$text',
        );
      }
      expect(find.text('通知与设备权限'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('下必为例管理页标题与菜单', () {
    testWidgets('下必为例管理页只有 AppBar 一个标题，卡片不再重复', (tester) async {
      useTestView(tester, const Size(360, 800));
      final database = openTestDatabase();
      const user = 'guard-precedent-page';
      final focus = LocalFocusRepository(database: database, userId: user);
      try {
        await focus.createPrecedentRule(text: '允许短暂起身接水');
        await tester.pumpWidget(
          ProviderScope(
            overrides: [focusRepositoryProvider.overrideWithValue(focus)],
            child: MaterialApp(
              theme: pactaTheme(Brightness.light),
              home: const PrecedentRulesPage(),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PrecedentRulesPage), findsOneWidget);
        expect(
          find.text('下必为例'),
          findsOneWidget,
          reason: '同屏只允许 AppBar 标题一处「下必为例」',
        );
        expect(
          find.descendant(of: find.byType(AppBar), matching: find.text('下必为例')),
          findsOneWidget,
        );
        expect(find.text('专注中断时可直接选择或新建；规则含义由你自己判断。'), findsNothing);
        final infoTooltip = tester.widget<Tooltip>(
          find.ancestor(
            of: find.byKey(const ValueKey('precedent-rules-info')),
            matching: find.byType(Tooltip),
          ),
        );
        expect(infoTooltip.message, '专注中断时可直接选择或新建；规则含义由你自己判断。');

        expect(
          find.byKey(const ValueKey('precedent-rules-list')),
          findsOneWidget,
        );
        expect(find.byType(PactaSectionHeader), findsOneWidget);
        expect(find.text('共享规则'), findsOneWidget);
        expect(
          find.widgetWithText(FloatingActionButton, '新建规则'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('precedent-rules-create')),
          findsOneWidget,
        );
        expect(find.text('允许短暂起身接水'), findsOneWidget);

        await tester.tap(find.byTooltip('规则操作'));
        await tester.pumpAndSettle();
        expect(find.text('编辑'), findsOneWidget);
        final deleteItem = tester.widget<MenuItemButton>(
          find.ancestor(
            of: find.text('删除'),
            matching: find.byType(MenuItemButton),
          ),
        );
        expect(
          deleteItem.style?.foregroundColor?.resolve({}),
          Theme.of(tester.element(find.text('删除'))).colorScheme.error,
        );
        final deleteText = tester.widget<Text>(find.text('删除'));
        expect(deleteText.style?.fontSize, isNull, reason: '危险项不改字阶');
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 1));
        await focus.dispose();
        await database.close();
      }
    });
  });

  group('国策树主树画布视口与适应屏幕按钮', () {
    final createdAt = DateTime.utc(2026, 11, 20, 9);

    NationalFocusCard card(
      String id,
      String name, {
      required NationalFocusCardState state,
    }) => NationalFocusCard(
      id: id,
      name: name,
      triggerCondition: '触发条件',
      action: '坐到书桌前先写下今天的第一步，再核对昨天的落实情况。',
      isInTree: true,
      state: state,
      createdAt: createdAt,
      updatedAt: createdAt,
    );

    Future<void> pumpTree(
      WidgetTester tester,
      NationalFocusRepository repository, {
      required Size size,
    }) async {
      useTestView(tester, size);
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(body: NationalFocusTreePage(repository: repository)),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }

    Future<void> switchToDetailed(WidgetTester tester) =>
        selectNationalFocusDetailed(tester);

    testWidgets('主树画布铺满视口，右侧工具坞的适应屏幕在三种宽度都不压住节点', (tester) async {
      final lit = card('lit', '点亮卡', state: NationalFocusCardState.lit);
      final pending = card(
        'pending',
        '待确认卡',
        state: NationalFocusCardState.pendingTodayConfirmation,
      );
      final out = card(
        'out',
        '熄灭卡',
        state: NationalFocusCardState.extinguished,
      );
      final repository = _FocusTreeFixtureRepository([lit, pending, out]);
      addTearDown(repository.dispose);
      try {
        for (final size in const <Size>[
          Size(360, 800),
          Size(393, 873),
          Size(1280, 800),
        ]) {
          await pumpTree(tester, repository, size: size);
          await switchToDetailed(tester);

          final surface = find
              .ancestor(
                of: find.byKey(const ValueKey('national-focus-canvas')),
                matching: find.byType(RawGestureDetector),
              )
              .first;
          final canvasRect = tester.getRect(surface);
          expect(
            canvasRect.height,
            greaterThanOrEqualTo(360),
            reason: '${size.width}：画布不得低于 360dp',
          );
          expect(
            canvasRect.top,
            closeTo(0, 0.5),
            reason: '${size.width}：画布从视口上缘开始',
          );
          expect(
            canvasRect.bottom,
            closeTo(size.height, 0.5),
            reason: '${size.width}：画布铺到页面底缘，不再保留 16dp 内缩',
          );
          expect(
            canvasRect.width,
            closeTo(size.width, 0.5),
            reason: '${size.width}：画布全幅铺满',
          );

          final dockFinder = find.byKey(
            const ValueKey('national-focus-tool-dock'),
          );
          expect(dockFinder, findsOneWidget);
          final dockRect = tester.getRect(dockFinder);
          if (size.width >= PactaSpacing.navigationRailBreakpoint) {
            final fit = find.byKey(nationalFocusFitKey);
            expect(fit, findsOneWidget);
            final fitRect = tester.getRect(fit);
            expect(
              fitRect.width,
              greaterThanOrEqualTo(44),
              reason: '${size.width}：工具按钮保持 44dp 命中区',
            );
            expect(fitRect.height, greaterThanOrEqualTo(44));
            final gutter = PactaSpacing.gutterFor(size.width);
            expect(
              canvasRect.right - dockRect.right,
              closeTo(gutter, 0.5),
              reason: '${size.width}：工具坞胶囊贴右缘 gutter',
            );
            expect(
              fitRect.right,
              lessThanOrEqualTo(canvasRect.right - gutter + 0.5),
              reason: '${size.width}：按钮不越出工具坞胶囊',
            );
            expect(
              dockRect.center.dy,
              closeTo(canvasRect.center.dy, 1),
              reason: '${size.width}：工具坞纵向居中',
            );
          } else {
            expect(
              dockRect.center.dx,
              closeTo(canvasRect.center.dx, 0.5),
              reason: '${size.width}：工具胶囊水平居中',
            );
            expect(
              dockRect.bottom,
              closeTo(size.height - PactaSpacing.md, 0.5),
              reason: '${size.width}：工具胶囊悬浮在底缘上方',
            );
            for (final key in const [
              'national-focus-more-menu',
              'national-focus-dock-fit',
              'national-focus-library-entry',
              'national-focus-create-menu',
            ]) {
              final control = find.byKey(ValueKey(key));
              expect(control, findsOneWidget);
              final rect = tester.getRect(control);
              expect(
                rect.width,
                greaterThanOrEqualTo(44),
                reason: '${size.width}：$key 保持 44dp 命中区',
              );
              expect(rect.height, greaterThanOrEqualTo(44));
            }
          }

          for (final entry in [lit, pending, out]) {
            final node = find.byKey(
              ValueKey('national-focus-card-${entry.id}'),
            );
            expect(node, findsOneWidget, reason: '${size.width}：详细视图节点可见');
          }
          expect(tester.takeException(), isNull);
        }
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    });
  });

  group('计划页分区小标题与 20:9 长屏顶对齐', () {
    testWidgets('计划页分区小标题统一为谷歌蓝 PactaSectionHeader', (tester) async {
      useTestView(tester, const Size(360, 1200));
      final database = openTestDatabase();
      const user = 'guard-plan-section-header';
      final now = DateTime.utc(2026, 11, 18, 2);
      final tasks = LocalTaskRepository(
        database: database,
        userId: user,
        now: () => now,
      );
      final focus = LocalFocusRepository(
        database: database,
        userId: user,
        now: () => now,
      );
      final pinnedGoal = await tasks.createGoal(
        const GoalDraft(
          title: '把重要的事情向前推进',
          classification: TaskClassification.regular,
        ),
      );
      await tasks.setGoalPinned(pinnedGoal.id, isPinned: true);
      await tasks.createGoal(
        const GoalDraft(
          title: '未置顶目标',
          classification: TaskClassification.regular,
        ),
      );
      try {
        await tester.pumpWidget(
          PactaApp(
            authRepository: FakeAuthRepository()..signedInUser = user,
            taskRepositoryFactory: (_) => tasks,
            focusRepositoryFactory: (_) => focus,
            displayClock: () => now,
          ),
        );
        await tester.pumpAndSettle();
        await openPlan(tester);

        final pinnedHeader = find.widgetWithText(PactaSectionHeader, '置顶目标');
        final othersHeader = find.widgetWithText(PactaSectionHeader, '其他目标');
        expect(pinnedHeader, findsOneWidget);
        expect(othersHeader, findsOneWidget);

        final pinnedTitle = find.descendant(
          of: pinnedHeader,
          matching: find.text('置顶目标'),
        );
        final colors = Theme.of(tester.element(pinnedTitle)).colorScheme;
        expect(
          tester.widget<Text>(pinnedTitle).style?.color,
          colors.primary,
          reason: '分区小标题与全站谷歌蓝分组标题一致，不再用灰色小字',
        );
        final headerRect = tester.getRect(pinnedTitle);
        final cardRect = tester.getRect(
          find.byKey(ValueKey('pinned-goal-${pinnedGoal.id}')),
        );
        expect(
          headerRect.left,
          moreOrLessEquals(cardRect.left, epsilon: 0.5),
          reason: '分区标题水平归零，与卡片外缘同一视觉线',
        );
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.descendant(of: pinnedHeader, matching: find.text('置顶目标')),
          findsOneWidget,
        );
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 1));
        await focus.dispose();
        await tasks.dispose();
        await database.close();
      }
    });

    testWidgets('20:9 长屏（393×873dp）正文顶部紧贴 AppBar', (tester) async {
      useTestView(tester, const Size(393, 873));
      final database = openTestDatabase();
      final repository = LocalNationalFocusRepository(
        database: database,
        userId: 'guard-long-screen',
        now: () => DateTime.utc(2026, 11, 25, 9),
      );
      try {
        final card = await repository.createCard(
          const NationalFocusCardDraft(name: '晨光校准', action: '闹钟第一次响起时打开床边灯。'),
        );
        await repository.placeCard(cardId: card.id, parentId: null);

        await tester.pumpWidget(
          MaterialApp(
            theme: pactaTheme(Brightness.light),
            home: NationalFocusStrengtheningPage(
              repository: repository,
              cardId: card.id,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final appBar = tester.getRect(find.byType(AppBar));
        final section = tester.getRect(
          find.widgetWithText(PactaSectionHeader, '可用要求'),
        );
        expect(
          section.top - appBar.bottom,
          lessThanOrEqualTo(40),
          reason: '国策强化要求正文必须从 AppBar 下方起排，不能被垂直居中压到中部',
        );
        expect(section.height, greaterThan(0));

        await tester.pumpWidget(
          MaterialApp(
            theme: pactaTheme(Brightness.light),
            home: const ProfileEditPage(
              repository: UnavailableProfileRepository(),
              avatarPicker: _NullAvatarPicker(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final editAppBar = tester.getRect(find.byType(AppBar));
        final avatar = tester.getRect(find.byKey(const Key('profile-avatar')));
        expect(
          avatar.top - editAppBar.bottom,
          lessThanOrEqualTo(40),
          reason: '编辑资料的头像必须紧贴 AppBar 底缘，长屏不留下大块空顶',
        );
        expect(find.text('编辑资料'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 1));
        await repository.dispose();
        await database.close();
      }
    });
  });
}

class _NullAvatarPicker implements AvatarPicker {
  const _NullAvatarPicker();

  @override
  Future<Uint8List?> pickSingleImage() async => null;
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
