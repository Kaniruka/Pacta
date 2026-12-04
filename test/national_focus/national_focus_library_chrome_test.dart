import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_library_page.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/theme/pacta_spacing.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

/// 卡片库页面的页面级 chrome：
///
/// 1. 「新建国策卡」FAB 只属于「卡片库」页签，点按页签或横拖切页都跟随；
/// 2. 「已删除」页的恢复说明只在列表上方固定区出现一次，不随列表滚动，
///    每张卡片不再重复；
/// 3. 已删除列表底部恢复普通页底距，不再为 FAB 预留悬浮层留白；
/// 4. 恢复成功后的 SnackBar 仍然保留。

const _pagerKey = ValueKey('national-focus-library-pager');
const _deletedListKey = ValueKey('national-focus-deleted-list');
const _deletedNoteKey = ValueKey('national-focus-deleted-note');
const _deletedNote = '恢复后会回到卡片库；树位置和点亮状态需要重新选择。';
const _restoredSnackBar = '已恢复到卡片库；树位置和点亮状态需要重新选择。';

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
  Stream<List<NationalFocusCard>> watchDeletedCards() =>
      Stream.value(deletedCards);

  @override
  Future<void> restoreDeletedCard(String cardId) async {
    restoredIds.add(cardId);
  }
}

NationalFocusCard _card(String id, String name) => NationalFocusCard(
  id: id,
  name: name,
  triggerCondition: '开始前',
  action: '写下今天的第一步',
  isInTree: false,
  state: NationalFocusCardState.extinguished,
  createdAt: DateTime.utc(2026, 12, 4),
  updatedAt: DateTime.utc(2026, 12, 4),
);

Future<_FakeNationalFocusRepository> _pumpLibrary(
  WidgetTester tester, {
  Size size = const Size(800, 600),
  Brightness brightness = Brightness.light,
  List<NationalFocusCard> libraryCards = const [],
  List<NationalFocusCard> deletedCards = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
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

/// 以鼠标横拖翻页，复刻页面支持的全窗宽拖动路径。
Future<void> _mouseDrag(
  WidgetTester tester,
  Offset start,
  double dxPerStep,
) async {
  final gesture = await tester.startGesture(
    start,
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 16));
  for (var step = 0; step < 6; step++) {
    await gesture.moveBy(Offset(dxPerStep, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 200));
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('「新建国策卡」FAB 只出现在卡片库页签，切换后无残留', (tester) async {
    await _pumpLibrary(
      tester,
      libraryCards: [_card('lib', '库卡')],
      deletedCards: [_card('d1', '旧卡一')],
    );

    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.widgetWithText(FloatingActionButton, '新建国策卡'), findsOneWidget);

    await _openDeletedTab(tester);
    expect(
      find.byType(FloatingActionButton),
      findsNothing,
      reason: '「已删除」页签没有任何页面级新建入口',
    );

    await tester.tap(find.text('卡片库'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('横向拖页后 FAB 跟随落点页签出现与消失', (tester) async {
    await _pumpLibrary(
      tester,
      size: const Size(1280, 800),
      libraryCards: [_card('lib', '库卡')],
      deletedCards: [_card('d1', '旧卡一')],
    );
    final pagerRect = tester.getRect(find.byKey(_pagerKey));

    // 从左边空白处向左拖到「已删除」页。
    await _mouseDrag(
      tester,
      Offset(pagerRect.left + 4, pagerRect.center.dy),
      -40,
    );
    expect(find.text('旧卡一'), findsOneWidget);
    expect(
      find.byType(FloatingActionButton),
      findsNothing,
      reason: '横拖落点也是已删除页，FAB 不能残留',
    );

    // 从右边空白处向右拖回「卡片库」页。
    await _mouseDrag(
      tester,
      Offset(pagerRect.right - 4, pagerRect.center.dy),
      40,
    );
    expect(find.text('库卡'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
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

  testWidgets('已删除列表底部恢复普通页底距，不再为 FAB 预留', (tester) async {
    await _pumpLibrary(
      tester,
      deletedCards: [_card('d1', '旧卡一'), _card('d2', '旧卡二')],
    );
    await _openDeletedTab(tester);

    final listFinder = find.byKey(_deletedListKey);
    expect(listFinder, findsOneWidget);
    final list = tester.widget<ListView>(listFinder);
    final listContext = tester.element(listFinder);
    final pageInsets = PactaSpacing.pageInsets(listContext);
    // 测试环境安全区底部为 0：页底距应恰好是普通页内距底部。
    expect(
      (list.padding! as EdgeInsets).bottom,
      pageInsets.bottom,
      reason: '已删除页没有 FAB，列表底距回到普通页底距',
    );
    expect(
      (list.padding! as EdgeInsets).bottom,
      lessThan(kFloatingActionButtonMargin + 56),
      reason: '不得再按 FAB 高度公式预留悬浮留白',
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

  testWidgets('393×873 深色主题：FAB 只在卡片库页签，已删除页只有一份固定说明', (tester) async {
    await _pumpLibrary(
      tester,
      size: const Size(393, 873),
      brightness: Brightness.dark,
      libraryCards: [_card('lib', '库卡')],
      deletedCards: [_card('d1', '旧卡一')],
    );

    expect(find.widgetWithText(FloatingActionButton, '新建国策卡'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _openDeletedTab(tester);
    expect(
      find.byType(FloatingActionButton),
      findsNothing,
      reason: '20:9 深色主题下已删除页仍没有新建入口',
    );
    expect(find.byKey(_deletedNoteKey), findsOneWidget);
    expect(
      find.text(_deletedNote),
      findsOneWidget,
      reason: '20:9 深色主题下固定说明仍只出现一次',
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('卡片库'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('360dp 窄屏浅色主题：页面无异常，FAB 与固定说明状态正确', (tester) async {
    await _pumpLibrary(
      tester,
      size: const Size(360, 800),
      libraryCards: [_card('lib', '库卡')],
      deletedCards: [_card('d1', '旧卡一')],
    );

    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _openDeletedTab(tester);
    expect(
      find.byType(FloatingActionButton),
      findsNothing,
      reason: '窄屏已删除页同样没有新建入口',
    );
    expect(find.byKey(_deletedNoteKey), findsOneWidget);
    expect(find.text(_deletedNote), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('已删除列表底距 = 普通页底距 + 手势条安全区', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 34);
    await _pumpLibrary(
      tester,
      size: const Size(393, 873),
      deletedCards: [_card('d1', '旧卡一')],
    );
    await _openDeletedTab(tester);

    final listFinder = find.byKey(_deletedListKey);
    final list = tester.widget<ListView>(listFinder);
    final listContext = tester.element(listFinder);
    final pageInsets = PactaSpacing.pageInsets(listContext);
    final safeBottom = MediaQuery.paddingOf(listContext).bottom;
    expect(safeBottom, 34, reason: '测试视图确实注入了 34dp 手势条安全区');
    expect(
      (list.padding! as EdgeInsets).bottom,
      pageInsets.bottom + 34,
      reason: '已删除页底距 = 普通页底距 + 手势条安全区',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('方向键与 Ctrl+Tab 切页时 FAB 随页签出现与消失', (tester) async {
    await _pumpLibrary(
      tester,
      libraryCards: [_card('lib', '库卡')],
      deletedCards: [_card('d1', '旧卡一')],
    );
    expect(find.byType(FloatingActionButton), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('旧卡一'), findsOneWidget);
    expect(
      find.byType(FloatingActionButton),
      findsNothing,
      reason: '方向键切到已删除页后 FAB 必须消失',
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(
      find.byType(FloatingActionButton),
      findsNothing,
      reason: 'Ctrl+Tab 切到已删除页后 FAB 必须消失',
    );

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(tester.takeException(), isNull);
  });
}
