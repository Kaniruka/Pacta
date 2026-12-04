import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_library_page.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/theme/pacta_spacing.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_card_header.dart';

/// 卡片库页面的四处排版修复。
///
/// 1. 列表底部留白让最后一张卡的「放入国策树」整体避开右下角 FAB；
/// 2. 页面级 FAB 用实底主色，与卡片内 tonal 按钮形成层级；
/// 3. 「含判例」这类短标签并入标题列，不再独占一行；
/// 4. 卡片头部的图标、标题与右侧操作共享同一条水平中线。
class _CardsRepository implements NationalFocusRepository {
  _CardsRepository(this.cards);

  final List<NationalFocusCard> cards;

  @override
  Stream<List<NationalFocusCard>> watchLibraryCards() => Stream.value(cards);

  @override
  Stream<List<NationalFocusCard>> watchTreeCards() => Stream.value(const []);

  @override
  Stream<List<NationalFocusCard>> watchDeletedCards() => Stream.value(const []);

  @override
  Future<List<NationalFocusCard>> getLibraryCards() async => cards;

  @override
  Future<List<NationalFocusCard>> getTreeCards() async => const [];

  @override
  Future<List<NationalFocusCard>> getDeletedCards() async => const [];

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

NationalFocusCard _card({
  required String id,
  required String name,
  String? exceptionNotes,
  int? strengtheningLevel,
}) {
  final now = DateTime.utc(2026, 12, 4);
  return NationalFocusCard(
    id: id,
    name: name,
    triggerCondition: '',
    action: '开机后先垫步十分钟',
    exceptionNotes: exceptionNotes,
    state: NationalFocusCardState.extinguished,
    isInTree: false,
    successfulDays: 0,
    currentConsecutiveDays: 0,
    bestConsecutiveDays: 0,
    maintenanceCycleStarted: false,
    activeStrengtheningLevel: strengtheningLevel,
    createdAt: now,
    updatedAt: now,
  );
}

Widget _host(Widget child) => MaterialApp(
  theme: pactaTheme(Brightness.light),
  home: Scaffold(body: child),
);

void main() {
  group('卡片库：FAB 与列表留白', () {
    testWidgets('FAB 用实底主色，与卡片内 tonal 按钮不同色阶', (tester) async {
      final page = NationalFocusCardLibraryPage(
        repository: _CardsRepository([_card(id: 'c1', name: '隔夜下单')]),
      );
      await tester.pumpWidget(_host(page));
      await tester.pumpAndSettle();

      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      final context = tester.element(find.byType(FloatingActionButton));
      final scheme = Theme.of(context).colorScheme;
      expect(fab.backgroundColor, scheme.primary, reason: '页面级主操作应是实底主色');
      expect(fab.foregroundColor, scheme.onPrimary);

      final inCard = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '放入国策树').first,
      );
      // tonal 按钮走主题的 tonal 样式，不显式覆盖成主色实底。
      expect(
        inCard.style?.backgroundColor,
        isNot(anyOf(equals(scheme.primary))),
        reason: '卡片内动作保持 tonal，不与 FAB 同色',
      );
    });

    testWidgets('列表底部留白按 FAB 几何 + 安全区推导', (tester) async {
      tester.view.physicalSize = const Size(411, 731);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.reset);

      final page = NationalFocusCardLibraryPage(
        repository: _CardsRepository([
          _card(id: 'c1', name: '隔夜下单'),
          _card(id: 'c2', name: '开机垫步'),
        ]),
      );
      await tester.pumpWidget(_host(page));
      await tester.pumpAndSettle();

      final list = tester.widget<ListView>(find.byType(ListView).first);
      final bottom = (list.padding as EdgeInsets).bottom;
      // 断言「留白 >= FAB 几何 + 实际安全区」，而不是绑定某个魔法数：
      // 手势条高度由平台决定，写死会让这条守卫在别的设备上误报。
      final safeBottom =
          tester.view.padding.bottom / tester.view.devicePixelRatio;
      expect(
        bottom,
        greaterThanOrEqualTo(
          kFloatingActionButtonMargin + 56 + safeBottom - 0.5,
        ),
        reason: '必须覆盖 FAB 高度、外边距与手势条安全区（safe=$safeBottom）',
      );
    });
  });

  group('卡片库：元数据胶囊', () {
    testWidgets('只有「含判例」时并入标题列，不额外占一整行', (tester) async {
      final withNotes = NationalFocusCardLibraryPage(
        repository: _CardsRepository([
          _card(id: 'c1', name: '隔夜下单', exceptionNotes: '加班日不算'),
        ]),
      );
      await tester.pumpWidget(_host(withNotes));
      await tester.pumpAndSettle();

      final headerRect = tester.getRect(find.byType(PactaCardHeader).first);
      final badgeRect = tester.getRect(find.text('含判例'));
      expect(
        headerRect.contains(badgeRect.center),
        isTrue,
        reason: '胶囊应落在头部区域内，而不是正文顶部的独立行',
      );

      // 与没有标签的同类卡片相比，高度增量应明显小于一整行（约 24dp）。
      final plain = NationalFocusCardLibraryPage(
        repository: _CardsRepository([_card(id: 'c2', name: '隔夜下单')]),
      );
      await tester.pumpWidget(_host(plain));
      await tester.pumpAndSettle();
      final plainCardHeight = tester.getRect(find.byType(Card).first).height;

      await tester.pumpWidget(_host(withNotes));
      await tester.pumpAndSettle();
      final taggedCardHeight = tester.getRect(find.byType(Card).first).height;

      expect(
        taggedCardHeight - plainCardHeight,
        lessThan(32),
        reason: '单枚短标签只增加胶囊自身高度与 ${PactaSpacing.xs}dp 间距',
      );
    });

    testWidgets('三项胶囊齐全时仍能正常排布', (tester) async {
      final page = NationalFocusCardLibraryPage(
        repository: _CardsRepository([
          _card(
            id: 'c1',
            name: '低噪过渡',
            exceptionNotes: '周末例外',
            strengtheningLevel: 3,
          ),
        ]),
      );
      await tester.pumpWidget(_host(page));
      await tester.pumpAndSettle();

      expect(find.text('强化 3 级'), findsOneWidget);
      expect(find.text('含判例'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('卡片头垂直对齐', () {
    testWidgets('图标井、标题与右侧操作共享同一水平中线', (tester) async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 360,
            child: PactaCardHeader(
              title: '隔夜下单',
              leading: Container(
                key: const ValueKey('header-leading'),
                width: 32,
                height: 32,
                color: const Color(0xFF000000),
              ),
              trailing: IconButton(
                key: const ValueKey('header-trailing'),
                onPressed: () {},
                icon: const Icon(Icons.more_vert),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final leadingY = tester
          .getCenter(find.byKey(const ValueKey('header-leading')))
          .dy;
      final titleY = tester.getCenter(find.text('隔夜下单')).dy;
      final trailingY = tester
          .getCenter(find.byKey(const ValueKey('header-trailing')))
          .dy;

      expect(leadingY, closeTo(titleY, 2), reason: '图标井与标题中线对齐');
      expect(trailingY, closeTo(titleY, 2), reason: '右侧操作与标题中线对齐');
    });
  });
}
