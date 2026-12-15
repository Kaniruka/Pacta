import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_library_page.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_shared_widgets.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_card_header.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';

/// 国策卡片库页面的 chrome、头部几何、卡片排版与多输入分页守卫。
const _pagerKey = ValueKey('national-focus-library-pager');
const _deletedListKey = ValueKey('national-focus-deleted-list');
const _deletedNoteKey = ValueKey('national-focus-deleted-note');
const _createEntryKey = ValueKey('national-focus-library-create');
const _deletedNote = '恢复后会回到卡片库；树位置和点亮状态需要重新选择。';
const _restoredSnackBar = '已恢复到卡片库；树位置和点亮状态需要重新选择。';

const _shiftWheelDelta = Offset(0, 100);
const _horizontalWheelDelta = Offset(100, 0);
const _shiftWheelUpDelta = Offset(0, -100);

class _FakeNationalFocusRepository extends UnavailableNationalFocusRepository {
  _FakeNationalFocusRepository({
    this.libraryCards = const [],
    this.deletedCards = const [],
  });

  final List<NationalFocusCard> libraryCards;
  final List<NationalFocusCard> deletedCards;
  final List<String> restoredIds = [];

  @override
  Stream<List<NationalFocusCard>> watchLibraryCards() =>
      Stream.value(libraryCards);

  @override
  Stream<List<NationalFocusCard>> watchTreeCards() => Stream.value(const []);

  @override
  Stream<List<NationalFocusCard>> watchDeletedCards() =>
      Stream.value(deletedCards);

  @override
  Future<List<NationalFocusCard>> getLibraryCards() async => libraryCards;

  @override
  Future<List<NationalFocusCard>> getTreeCards() async => const [];

  @override
  Future<List<NationalFocusCard>> getDeletedCards() async => deletedCards;

  @override
  Future<void> restoreDeletedCard(String cardId) async {
    restoredIds.add(cardId);
  }
}

NationalFocusCard _card(
  String id,
  String name, {
  String? exceptionNotes,
  int? strengtheningLevel,
}) {
  final now = DateTime.utc(2026, 12, 4);
  return NationalFocusCard(
    id: id,
    name: name,
    triggerCondition: '开始前',
    action: '开机后先垫步十分钟',
    exceptionNotes: exceptionNotes,
    isInTree: false,
    state: NationalFocusCardState.extinguished,
    activeStrengtheningLevel: strengtheningLevel,
    createdAt: now,
    updatedAt: now,
  );
}

Future<_FakeNationalFocusRepository> _pumpLibrary(
  WidgetTester tester, {
  Size size = const Size(800, 600),
  Brightness brightness = Brightness.light,
  FakeViewPadding? padding,
  List<NationalFocusCard> libraryCards = const [],
  List<NationalFocusCard> deletedCards = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  if (padding != null) {
    tester.view.padding = padding;
  }
  addTearDown(tester.view.reset);
  final repository = _FakeNationalFocusRepository(
    libraryCards: libraryCards,
    deletedCards: deletedCards,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: pactaTheme(brightness),
      home: NationalFocusCardLibraryPage(repository: repository),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

Future<void> _openDeletedTab(WidgetTester tester) async {
  await tester.tap(find.text('已删除'));
  await tester.pumpAndSettle();
}

PageController _pageController(WidgetTester tester) =>
    tester.widget<PageView>(find.byKey(_pagerKey)).controller!;

TabController _tabController(WidgetTester tester) =>
    tester.widget<TabBar>(find.byType(TabBar)).controller!;

Future<void> _scroll(
  WidgetTester tester,
  Offset delta, {
  Offset? position,
}) async {
  await tester.sendEventToBinding(
    PointerScrollEvent(
      position: position ?? tester.getCenter(find.byKey(_pagerKey)),
      scrollDelta: delta,
      kind: PointerDeviceKind.mouse,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('页面 Chrome 与已删除页恢复流', () {
    testWidgets('新建入口位于 AppBar 且页面无浮层 FAB，卡片内动作保持 tonal', (tester) async {
      await _pumpLibrary(tester, libraryCards: [_card('c1', '隔夜下单')]);

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byKey(_createEntryKey), findsOneWidget);
      expect(find.byTooltip('新建国策卡'), findsOneWidget);

      final inCard = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '放入国策树').first,
      );
      final context = tester.element(
        find.widgetWithText(FilledButton, '放入国策树').first,
      );
      final scheme = Theme.of(context).colorScheme;
      expect(
        inCard.style?.backgroundColor,
        isNot(anyOf(equals(scheme.primary))),
        reason: '卡片内动作保持 tonal，不与页面级入口同色',
      );
    });

    testWidgets('已删除页恢复说明只出现一次，恢复成功后的 SnackBar 保留', (tester) async {
      final repository = await _pumpLibrary(
        tester,
        deletedCards: [_card('d1', '旧卡一'), _card('d2', '旧卡二')],
      );
      await _openDeletedTab(tester);

      expect(
        find.text(_deletedNote),
        findsOneWidget,
        reason: '恢复说明只留列表上方固定区一份，卡片不再重复',
      );
      expect(find.byKey(_deletedNoteKey), findsOneWidget);
      expect(find.text('旧卡一'), findsOneWidget);
      expect(find.text('旧卡二'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '恢复到卡片库'), findsNWidgets(2));

      await tester.tap(find.widgetWithText(FilledButton, '恢复到卡片库').first);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(repository.restoredIds, ['d1']);
      expect(
        find.text(_restoredSnackBar),
        findsOneWidget,
        reason: '恢复动作仍以 SnackBar 确认结果',
      );
    });

    testWidgets('恢复说明固定在列表上方，滚动列表时不移出视口', (tester) async {
      await _pumpLibrary(
        tester,
        size: const Size(411, 360),
        deletedCards: [_card('d1', '旧卡一'), _card('d2', '旧卡二')],
      );
      await _openDeletedTab(tester);

      final noteFinder = find.byKey(_deletedNoteKey);
      final noteRectBefore = tester.getRect(noteFinder);
      final scrollable = find.descendant(
        of: find.byKey(_deletedListKey),
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(
        position.maxScrollExtent,
        greaterThan(0),
        reason: '小视口下两卡列表可滚动，才能验证说明不随列表移动',
      );

      await tester.drag(find.byKey(_deletedListKey), const Offset(0, -160));
      await tester.pumpAndSettle();

      expect(position.pixels, greaterThan(0), reason: '列表确实发生了滚动');
      expect(find.text(_deletedNote), findsOneWidget, reason: '滚动后说明仍在');
      expect(
        tester.getRect(noteFinder),
        noteRectBefore,
        reason: '说明固定在列表上方，不随滚动位移',
      );
    });

    testWidgets('卡片库与已删除列表底距均为普通页底距 + 手势条安全区，不再为 FAB 预留', (tester) async {
      await _pumpLibrary(
        tester,
        size: const Size(393, 873),
        padding: const FakeViewPadding(bottom: 34),
        libraryCards: [_card('c1', '隔夜下单'), _card('c2', '开机垫步')],
        deletedCards: [_card('d1', '旧卡一')],
      );

      final libraryListFinder = find.byType(ListView).first;
      final libraryList = tester.widget<ListView>(libraryListFinder);
      final libraryContext = tester.element(libraryListFinder);
      final pageInsets = PactaSpacing.pageInsets(libraryContext);
      expect(MediaQuery.paddingOf(libraryContext).bottom, 34);
      expect(
        pageInsets.bottom,
        PactaSpacing.bottomBarClearance + 34,
        reason: 'pageInsets 底距已含普通页底距 + 手势条安全区',
      );
      expect(
        (libraryList.padding! as EdgeInsets).bottom,
        pageInsets.bottom,
        reason: '卡片库列表底距 = 普通页底距 + 手势条安全区',
      );

      await _openDeletedTab(tester);
      final deletedListFinder = find.byKey(_deletedListKey);
      final deletedList = tester.widget<ListView>(deletedListFinder);
      expect(
        (deletedList.padding! as EdgeInsets).bottom,
        pageInsets.bottom,
        reason: '已删除列表底距 = 普通页底距 + 手势条安全区（不重复叠加）',
      );
      expect(find.byKey(_createEntryKey), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('393×873 深色与 360×800 浅色主题：新建入口与固定说明状态正确', (tester) async {
      for (final (size, brightness) in const [
        (Size(393, 873), Brightness.dark),
        (Size(360, 800), Brightness.light),
      ]) {
        await _pumpLibrary(
          tester,
          size: size,
          brightness: brightness,
          libraryCards: [_card('lib', '库卡')],
          deletedCards: [_card('d1', '旧卡一')],
        );

        expect(find.byKey(_createEntryKey), findsOneWidget);
        expect(tester.takeException(), isNull);

        await _openDeletedTab(tester);
        expect(find.byKey(_createEntryKey), findsNothing);
        expect(find.byKey(_deletedNoteKey), findsOneWidget);
        expect(find.text(_deletedNote), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('卡片库'));
        await tester.pumpAndSettle();
        expect(find.byKey(_createEntryKey), findsOneWidget);
      }
    });
  });

  group('卡片头部几何与元数据胶囊排版', () {
    testWidgets('有胶囊时标题与胶囊紧邻（≤ xs），胶囊与规则保持呼吸（≥ sm），亮暗双主题成立', (tester) async {
      for (final (size, brightness) in const [
        (Size(800, 600), Brightness.light),
        (Size(393, 873), Brightness.dark),
      ]) {
        await _pumpLibrary(
          tester,
          size: size,
          brightness: brightness,
          libraryCards: [_card('c1', '隔夜下单', exceptionNotes: '加班日不算')],
        );

        final badge = find.widgetWithText(PactaStatusBadge, '含判例');
        expect(badge, findsOneWidget);
        final titleRect = tester.getRect(find.text('隔夜下单'));
        final badgeRect = tester.getRect(badge);
        final ruleRect = tester.getRect(find.text('开机后先垫步十分钟'));

        expect(
          badgeRect.top - titleRect.bottom,
          lessThanOrEqualTo(PactaSpacing.xs),
          reason: '$brightness：标题与胶囊同属一个视觉块',
        );
        expect(
          ruleRect.top - badgeRect.bottom,
          greaterThanOrEqualTo(PactaSpacing.sm),
          reason: '$brightness：胶囊组与规则正文至少留 ${PactaSpacing.sm}dp 呼吸',
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('无胶囊时标题、图标井与右上操作共享水平中线（亮暗双主题 + 独立组件）', (tester) async {
      for (final (size, brightness) in const [
        (Size(800, 600), Brightness.light),
        (Size(393, 873), Brightness.dark),
      ]) {
        await _pumpLibrary(
          tester,
          size: size,
          brightness: brightness,
          libraryCards: [_card('c1', '隔夜下单')],
        );

        final titleCenter = tester.getCenter(find.text('隔夜下单')).dy;
        final iconWellCenter = tester
            .getCenter(find.byType(NationalFocusCardIconWell))
            .dy;
        final trailingCenter = tester.getCenter(find.byTooltip('卡片操作')).dy;

        expect(iconWellCenter, closeTo(titleCenter, 1.0));
        expect(trailingCenter, closeTo(titleCenter, 1.0));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('只有「含判例」时并入标题列不占整行，三项胶囊齐全时正常排布', (tester) async {
      await _pumpLibrary(
        tester,
        libraryCards: [_card('c1', '隔夜下单', exceptionNotes: '加班日不算')],
      );

      final headerRect = tester.getRect(find.byType(PactaCardHeader).first);
      final badgeRect = tester.getRect(find.text('含判例'));
      expect(headerRect.contains(badgeRect.center), isTrue);
      final taggedCardHeight = tester.getRect(find.byType(Card).first).height;

      await _pumpLibrary(tester, libraryCards: [_card('c2', '隔夜下单')]);
      final plainCardHeight = tester.getRect(find.byType(Card).first).height;
      expect(
        taggedCardHeight - plainCardHeight,
        lessThan(32),
        reason: '单枚短标签只增加胶囊自身高度与 ${PactaSpacing.xs}dp 间距',
      );

      await _pumpLibrary(
        tester,
        libraryCards: [
          _card('c3', '低噪过渡', exceptionNotes: '周末例外', strengtheningLevel: 3),
        ],
      );
      expect(find.text('强化 3 级'), findsOneWidget);
      expect(find.text('含判例'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('360dp 窄屏底栏保持单排，进度与动作共享同一水平中线', (tester) async {
      await _pumpLibrary(
        tester,
        size: const Size(360, 800),
        libraryCards: [_card('c1', '隔夜下单')],
      );

      final progress = find.textContaining('成功日');
      final action = find.widgetWithText(FilledButton, '放入国策树');
      expect(progress, findsOneWidget);
      expect(action, findsOneWidget);

      final progressRect = tester.getRect(progress);
      final actionRect = tester.getRect(action);
      expect(
        (progressRect.center.dy - actionRect.center.dy).abs(),
        lessThanOrEqualTo(8),
        reason: '360dp 内容宽低于 300dp 时仍单排，动作收成无图标紧凑版',
      );
      expect(actionRect.left, greaterThan(progressRect.left));
      expect(tester.takeException(), isNull);
    });
  });

  group('多输入分页与新建入口跟随', () {
    testWidgets('点按页签双向联动，指示条、页码与新建入口同步切换', (tester) async {
      await _pumpLibrary(
        tester,
        size: const Size(1280, 800),
        libraryCards: [_card('a', '库卡')],
      );
      expect(_pageController(tester).page, 0.0);
      expect(find.byKey(_createEntryKey), findsOneWidget);

      await _openDeletedTab(tester);
      expect(_pageController(tester).page, 1.0);
      expect(_tabController(tester).index, 1);
      expect(find.text('没有可恢复的卡片'), findsOneWidget);
      expect(
        find.byKey(_createEntryKey),
        findsNothing,
        reason: '「已删除」页签没有任何页面级新建入口',
      );

      await tester.tap(find.text('卡片库'));
      await tester.pumpAndSettle();
      expect(_pageController(tester).page, 0.0);
      expect(_tabController(tester).index, 0);
      expect(find.text('库卡'), findsOneWidget);
      expect(find.byKey(_createEntryKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('1280x800 鼠标横拖切页：拖动中指示条跟手，落点新建入口跟随出现与消失', (tester) async {
      await _pumpLibrary(
        tester,
        size: const Size(1280, 800),
        libraryCards: [_card('a', '库卡')],
        deletedCards: [_card('b', '旧卡')],
      );
      final pagerRect = tester.getRect(find.byKey(_pagerKey));

      final toDeleted = await tester.startGesture(
        Offset(pagerRect.left + 4, pagerRect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 16));
      for (var step = 0; step < 6; step++) {
        await toDeleted.moveBy(const Offset(-40, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(
        _tabController(tester).offset,
        greaterThan(0.05),
        reason: '拖动中 Tab 指示条 1:1 跟手',
      );
      expect(_pageController(tester).page, lessThan(1.0));
      await tester.pump(const Duration(milliseconds: 200));
      await toDeleted.up();
      await tester.pumpAndSettle();

      expect(_pageController(tester).page, 1.0);
      expect(_tabController(tester).index, 1);
      expect(find.text('旧卡'), findsOneWidget);
      expect(find.byKey(_createEntryKey), findsNothing);

      final backToLibrary = await tester.startGesture(
        Offset(pagerRect.right - 4, pagerRect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 16));
      for (var step = 0; step < 6; step++) {
        await backToLibrary.moveBy(const Offset(40, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 200));
      await backToLibrary.up();
      await tester.pumpAndSettle();

      expect(_tabController(tester).index, 0);
      expect(find.text('库卡'), findsOneWidget);
      expect(find.byKey(_createEntryKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('精确触控板双指横滑切页，反向滑回卡片库', (tester) async {
      await _pumpLibrary(
        tester,
        size: const Size(1280, 800),
        libraryCards: [_card('a', '库卡')],
        deletedCards: [_card('b', '旧卡')],
      );
      final center = tester.getCenter(find.byKey(_pagerKey));

      var gesture = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );
      await gesture.panZoomStart(center);
      for (var step = 1; step <= 4; step++) {
        await gesture.panZoomUpdate(center, pan: Offset(-60.0 * step, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.panZoomEnd();
      await tester.pumpAndSettle();
      expect(_tabController(tester).index, 1);
      expect(find.text('旧卡'), findsOneWidget);

      gesture = await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await gesture.panZoomStart(center);
      for (var step = 1; step <= 4; step++) {
        await gesture.panZoomUpdate(center, pan: Offset(60.0 * step, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.panZoomEnd();
      await tester.pumpAndSettle();
      expect(_tabController(tester).index, 0);
      expect(find.text('库卡'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Shift+滚轮与横向滚轮切换页签，两端不循环', (tester) async {
      await _pumpLibrary(
        tester,
        size: const Size(1280, 800),
        libraryCards: [_card('a', '库卡')],
        deletedCards: [_card('b', '旧卡')],
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await _scroll(tester, _shiftWheelUpDelta);
      expect(_tabController(tester).index, 0);

      await tester.pump(const Duration(milliseconds: 400));
      await _scroll(tester, _shiftWheelDelta);
      expect(_tabController(tester).index, 1);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      await tester.pump(const Duration(milliseconds: 400));
      await _scroll(tester, -_horizontalWheelDelta);
      expect(_tabController(tester).index, 0);

      await tester.pump(const Duration(milliseconds: 400));
      await _scroll(tester, -_horizontalWheelDelta);
      expect(_tabController(tester).index, 0, reason: '首端不回绕');
      expect(tester.takeException(), isNull);
    });

    testWidgets('方向键与 Ctrl+Tab 切换页签，两端钳位且新建入口跟随', (tester) async {
      await _pumpLibrary(
        tester,
        size: const Size(1280, 800),
        libraryCards: [_card('a', '库卡')],
        deletedCards: [_card('b', '旧卡')],
      );
      expect(find.byKey(_createEntryKey), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_tabController(tester).index, 1);
      expect(find.text('旧卡'), findsOneWidget);
      expect(find.byKey(_createEntryKey), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(_tabController(tester).index, 0);
      expect(find.byKey(_createEntryKey), findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(_tabController(tester).index, 1);
      expect(find.byKey(_createEntryKey), findsNothing);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(_tabController(tester).index, 0);
      expect(find.byKey(_createEntryKey), findsOneWidget);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(tester.takeException(), isNull);
    });

    testWidgets('上方弹窗盖住卡片库时不切页', (tester) async {
      await _pumpLibrary(
        tester,
        size: const Size(1280, 800),
        libraryCards: [_card('a', '库卡')],
        deletedCards: [_card('b', '旧卡')],
      );
      await tester.tap(find.byTooltip('卡片操作'));
      await tester.pumpAndSettle();
      expect(find.text('查看详情'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_tabController(tester).index, 0, reason: '菜单覆盖时不切页');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('查看详情'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_tabController(tester).index, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
