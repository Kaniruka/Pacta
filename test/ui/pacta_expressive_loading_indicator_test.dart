import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_expressive_loading_indicator.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    theme: pactaTheme(Brightness.light),
    home: Scaffold(body: child),
  );

  testWidgets('页面级加载：48dp uncontained 居中且无可见文案', (tester) async {
    await tester.pumpWidget(host(const PactaPageLoadingIndicator()));
    await tester.pump();

    final indicator = find.byType(PactaExpressiveLoadingIndicator);
    expect(indicator, findsOneWidget);
    final widget = tester.widget<PactaExpressiveLoadingIndicator>(indicator);
    expect(widget.size, 48);
    expect(widget.contained, isFalse);
    expect(find.byType(Text), findsNothing);
    final screen = tester.getRect(find.byType(Scaffold));
    expect(tester.getCenter(indicator), screen.center);
  });

  testWidgets('区块加载：卡片壳内居中 32dp 无文案，最小高度 72dp', (tester) async {
    await tester.pumpWidget(
      host(const PactaSectionLoadingIndicator(card: true)),
    );
    await tester.pump();

    final indicator = find.byType(PactaExpressiveLoadingIndicator);
    expect(indicator, findsOneWidget);
    final widget = tester.widget<PactaExpressiveLoadingIndicator>(indicator);
    expect(widget.size, 32);
    expect(widget.contained, isFalse);
    expect(find.byType(Text), findsNothing);
    final shell = find.byType(DecoratedBox).first;
    expect(tester.getSize(shell).height, greaterThanOrEqualTo(72));
    final decoration =
        tester.widget<DecoratedBox>(shell).decoration as BoxDecoration;
    expect(decoration.color, PactaSurfaces.light.card);
    expect(
      decoration.borderRadius,
      BorderRadius.circular(PactaSpacing.cardRadius),
    );
    expect(
      tester.getCenter(indicator).dx,
      moreOrLessEquals(tester.getCenter(shell).dx, epsilon: 0.01),
    );
  });

  testWidgets('按钮提交态：20dp 指示器跟随按钮前景色', (tester) async {
    await tester.pumpWidget(
      host(
        FilledButton(
          onPressed: null,
          child: const PactaButtonLoadingIndicator(),
        ),
      ),
    );
    await tester.pump();

    final indicator = find.byType(PactaExpressiveLoadingIndicator);
    expect(indicator, findsOneWidget);
    final widget = tester.widget<PactaExpressiveLoadingIndicator>(indicator);
    expect(widget.size, 20);
    expect(widget.color, IconTheme.of(tester.element(indicator)).color);
  });

  testWidgets('行内加载：20dp uncontained 指示器', (tester) async {
    await tester.pumpWidget(
      host(
        const Row(
          children: [
            PactaInlineLoadingIndicator(),
            SizedBox(width: PactaSpacing.xs),
            Text('正在读取共享规则…'),
          ],
        ),
      ),
    );
    await tester.pump();

    final indicator = find.byType(PactaExpressiveLoadingIndicator);
    expect(indicator, findsOneWidget);
    final widget = tester.widget<PactaExpressiveLoadingIndicator>(indicator);
    expect(widget.size, 20);
    expect(widget.contained, isFalse);
    expect(find.text('正在读取共享规则…'), findsOneWidget);
  });
}
