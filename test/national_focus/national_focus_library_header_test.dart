import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_library_page.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_shared_widgets.dart';
import 'package:pacta/src/theme/pacta_spacing.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';

/// 国策卡片库头部几何守卫。
///
/// 1. 有元数据胶囊时，「标题 + 胶囊」是紧密一组：标题盒到胶囊盒 ≤ xs，
///    胶囊盒到规则文字 ≥ sm；
/// 2. 没有元数据胶囊时，标题、32dp 图标井与右上操作共享同一条水平中线。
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

Widget _host(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: pactaTheme(brightness),
      home: Scaffold(body: child),
    );

/// 20:9 手机视口（393×873dp）+ 深色主题的头部几何环境。
Future<void> _pumpAt209Dark(WidgetTester tester, NationalFocusCard card) async {
  tester.view.physicalSize = const Size(393, 873);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _host(
      NationalFocusCardLibraryPage(repository: _CardsRepository([card])),
      brightness: Brightness.dark,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('卡片头部：标题与胶囊紧邻', () {
    testWidgets('标题盒底部到胶囊盒顶部 ≤ xs', (tester) async {
      final page = NationalFocusCardLibraryPage(
        repository: _CardsRepository([
          _card(id: 'c1', name: '隔夜下单', exceptionNotes: '加班日不算'),
        ]),
      );
      await tester.pumpWidget(_host(page));
      await tester.pumpAndSettle();

      final badge = find.widgetWithText(PactaStatusBadge, '含判例');
      expect(badge, findsOneWidget);

      final titleRect = tester.getRect(find.text('隔夜下单'));
      final badgeRect = tester.getRect(badge);
      expect(
        badgeRect.top - titleRect.bottom,
        lessThanOrEqualTo(PactaSpacing.xs),
        reason: '标题与胶囊同属一个视觉块，间距不应超过 ${PactaSpacing.xs}dp',
      );
    });

    testWidgets('胶囊盒底部到规则文字顶部 ≥ sm', (tester) async {
      final page = NationalFocusCardLibraryPage(
        repository: _CardsRepository([
          _card(id: 'c1', name: '隔夜下单', exceptionNotes: '加班日不算'),
        ]),
      );
      await tester.pumpWidget(_host(page));
      await tester.pumpAndSettle();

      final badge = find.widgetWithText(PactaStatusBadge, '含判例');
      expect(badge, findsOneWidget);

      final badgeRect = tester.getRect(badge);
      final ruleRect = tester.getRect(find.text('开机后先垫步十分钟'));
      expect(
        ruleRect.top - badgeRect.bottom,
        greaterThanOrEqualTo(PactaSpacing.sm),
        reason: '胶囊组与规则正文之间至少留 ${PactaSpacing.sm}dp 呼吸',
      );
    });
  });

  group('卡片头部：无胶囊时三件套共享中线', () {
    testWidgets('标题、图标井与右上操作中线偏差 ≤ 1dp', (tester) async {
      final page = NationalFocusCardLibraryPage(
        repository: _CardsRepository([_card(id: 'c1', name: '隔夜下单')]),
      );
      await tester.pumpWidget(_host(page));
      await tester.pumpAndSettle();

      final titleCenter = tester.getCenter(find.text('隔夜下单')).dy;
      final iconWellCenter = tester
          .getCenter(find.byType(NationalFocusCardIconWell))
          .dy;
      final trailingCenter = tester.getCenter(find.byTooltip('卡片操作')).dy;

      expect(
        iconWellCenter,
        closeTo(titleCenter, 1.0),
        reason: '32dp 图标井应与标题共享水平中线',
      );
      expect(
        trailingCenter,
        closeTo(titleCenter, 1.0),
        reason: '右上 48dp 操作应与标题共享水平中线',
      );
    });
  });

  group('卡片头部：20:9 深色主题边界', () {
    testWidgets('393×873 有胶囊：标题-胶囊 ≤ xs、胶囊-规则 ≥ sm', (tester) async {
      await _pumpAt209Dark(
        tester,
        _card(id: 'c1', name: '隔夜下单', exceptionNotes: '加班日不算'),
      );

      final badge = find.widgetWithText(PactaStatusBadge, '含判例');
      expect(badge, findsOneWidget);
      final titleRect = tester.getRect(find.text('隔夜下单'));
      final badgeRect = tester.getRect(badge);
      final ruleRect = tester.getRect(find.text('开机后先垫步十分钟'));

      expect(
        badgeRect.top - titleRect.bottom,
        lessThanOrEqualTo(PactaSpacing.xs),
        reason: '20:9 深色主题下标题与胶囊仍同属一个视觉块',
      );
      expect(
        ruleRect.top - badgeRect.bottom,
        greaterThanOrEqualTo(PactaSpacing.sm),
        reason: '20:9 深色主题下胶囊组与规则正文仍保持 ${PactaSpacing.sm}dp 呼吸',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('393×873 无胶囊：标题、图标井与右上操作中线偏差 ≤ 1dp', (tester) async {
      await _pumpAt209Dark(tester, _card(id: 'c1', name: '隔夜下单'));

      final titleCenter = tester.getCenter(find.text('隔夜下单')).dy;
      final iconWellCenter = tester
          .getCenter(find.byType(NationalFocusCardIconWell))
          .dy;
      final trailingCenter = tester.getCenter(find.byTooltip('卡片操作')).dy;

      expect(
        iconWellCenter,
        closeTo(titleCenter, 1.0),
        reason: '20:9 深色主题下 32dp 图标井仍与标题共享水平中线',
      );
      expect(
        trailingCenter,
        closeTo(titleCenter, 1.0),
        reason: '20:9 深色主题下右上操作仍与标题共享水平中线',
      );
      expect(tester.takeException(), isNull);
    });
  });
}
