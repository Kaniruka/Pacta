import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/board/national_focus_summary_card.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';

void main() {
  testWidgets('无节点时显示空状态且不显示检查点与时区', (tester) async {
    var openedTree = false;
    final repository = _NationalFocusRepositoryWithCards(const []);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusSummaryCard(
            repository: repository,
            onOpenTree: () => openedTree = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('国策树尚无节点。'), findsOneWidget);
    expect(find.textContaining('检查点'), findsNothing);
    expect(find.textContaining('Asia/Shanghai'), findsNothing);
    await tester.tap(find.text('打开国策树'));
    expect(openedTree, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('320宽度国策标题与打开按钮保持同一行', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 320,
              child: NationalFocusSummaryCard(
                repository: _NationalFocusRepositoryWithCards(const []),
                onOpenTree: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 标题与 48dp 打开按钮同一行。头部改为中心对齐后，标题不再固定顶上
    // 16dp，而是与 48dp 按钮共享同一条水平中线；这里断言的是「同一行」
    // 与「标题落在卡片上部合理区间」，不再绑定某个固定顶距。
    final cardRect = tester.getRect(find.byType(Card));
    final titleRect = tester.getRect(find.text('国策状态'));
    final openRect = tester.getRect(find.text('打开国策树'));
    expect(openRect.center.dy, greaterThan(titleRect.top));
    expect(openRect.center.dy, lessThan(titleRect.bottom + 16));
    expect(
      titleRect.top - cardRect.top,
      inInclusiveRange(8, 24),
      reason: '标题落在卡片上部的合理留白区间内',
    );
    // 三者共享同一水平中线：标题中线与按钮中线相差不超过半行。
    expect(
      (titleRect.center.dy - openRect.center.dy).abs(),
      lessThan(titleRect.height / 2),
      reason: '标题与打开按钮垂直居中于同一行',
    );
    expect(cardRect.right - openRect.right, greaterThan(0));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _NationalFocusRepositoryWithCards
    extends UnavailableNationalFocusRepository {
  _NationalFocusRepositoryWithCards(this.cards);

  final List<NationalFocusCard> cards;

  @override
  Stream<List<NationalFocusCard>> watchTreeCards() => Stream.value(cards);

  @override
  Future<void> settleDueCheckpoints() async {}
}
