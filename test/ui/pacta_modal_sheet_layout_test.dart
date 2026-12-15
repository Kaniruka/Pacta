import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';
import 'package:pacta/src/ui/pacta_modal_sheet.dart';
import 'package:pacta/src/ui/pacta_sheet_option_tile.dart';

const _closeKey = ValueKey('modal-sheet-layout-close');
const _firstContentKey = ValueKey('modal-sheet-layout-first-content');

void main() {
  testWidgets('无副标题抽屉：标题与收回按钮同排垂直居中，头部到内容统一 12dp', (tester) async {
    await _pumpSheet(
      tester,
      const PactaModalSheet(
        title: '无副标题',
        closeButtonKey: _closeKey,
        child: SizedBox(key: _firstContentKey, height: 40),
      ),
    );

    final titleRect = tester.getRect(find.text('无副标题'));
    final closeButtonRect = tester.getRect(find.byKey(_closeKey));
    final closeIconRect = tester.getRect(
      find.byIcon(Icons.keyboard_arrow_down),
    );
    final contentRect = tester.getRect(find.byKey(_firstContentKey));

    expect(titleRect.left, moreOrLessEquals(20, epsilon: 0.01));
    expect(
      (titleRect.center.dy - closeButtonRect.center.dy).abs(),
      lessThan(1),
    );
    expect(closeIconRect.right, moreOrLessEquals(393 - 20, epsilon: 0.01));
    expect(
      contentRect.top - closeButtonRect.bottom,
      moreOrLessEquals(PactaSpacing.modalHeaderContentGap, epsilon: 0.01),
      reason: '无副标题态头部底缘到首内容保持统一紧凑间距',
    );
  });

  testWidgets('有副标题抽屉：副标题独立第二行，头部到内容仍为同一紧凑间距', (tester) async {
    await _pumpSheet(
      tester,
      const PactaModalSheet(
        title: '有副标题',
        subtitle: '网络访问 GitHub 不畅时，可以换一个下载源。',
        closeButtonKey: _closeKey,
        child: SizedBox(key: _firstContentKey, height: 40),
      ),
    );

    final titleRect = tester.getRect(find.text('有副标题'));
    final closeButtonRect = tester.getRect(find.byKey(_closeKey));
    final subtitleRect = tester.getRect(find.text('网络访问 GitHub 不畅时，可以换一个下载源。'));
    final contentRect = tester.getRect(find.byKey(_firstContentKey));

    expect(
      (titleRect.center.dy - closeButtonRect.center.dy).abs(),
      lessThan(1),
    );
    expect(subtitleRect.top, greaterThan(titleRect.bottom));
    expect(
      contentRect.top - subtitleRect.bottom,
      moreOrLessEquals(PactaSpacing.modalHeaderContentGap, epsilon: 0.01),
      reason: '有副标题态与无副标题态使用同一档头部下间距',
    );
  });

  testWidgets('选中态高亮底块内缩 12dp，切换选项不产生横向位移', (tester) async {
    await _pumpSheet(tester, const _OptionSheetFixture());

    final selectedTile = find.byKey(const ValueKey('option-a'));
    final unselectedTile = find.byKey(const ValueKey('option-b'));
    final selectedHighlight = find
        .descendant(of: selectedTile, matching: find.byType(AnimatedContainer))
        .first;
    final unselectedHighlight = find
        .descendant(
          of: unselectedTile,
          matching: find.byType(AnimatedContainer),
        )
        .first;

    Rect optionRect(Finder tile) => tester.getRect(tile);
    Rect radioRect(Finder tile) => tester.getRect(
      find.descendant(of: tile, matching: find.byType(PactaSheetRadio<String>)),
    );
    Rect titleRect(Finder tile, String title) =>
        tester.getRect(find.descendant(of: tile, matching: find.text(title)));
    Rect badgeRect(Finder tile) => tester.getRect(
      find.descendant(of: tile, matching: find.byType(PactaStatusBadge)),
    );

    for (final tile in [selectedTile, unselectedTile]) {
      final rect = optionRect(tile);
      expect(rect.left, moreOrLessEquals(20, epsilon: 0.01));
      expect(rect.right, moreOrLessEquals(393 - 20, epsilon: 0.01));
      expect(
        radioRect(tile).left - rect.left,
        moreOrLessEquals(
          PactaSpacing.sheetOptionHorizontalPadding,
          epsilon: 0.01,
        ),
      );
      expect(
        rect.right - badgeRect(tile).right,
        moreOrLessEquals(
          PactaSpacing.sheetOptionHorizontalPadding,
          epsilon: 0.01,
        ),
      );
    }
    expect(
      tester.getRect(selectedHighlight),
      tester.getRect(selectedTile),
      reason: '高亮底块外缘与抽屉 20dp 基准线同线',
    );
    expect(tester.getRect(unselectedHighlight), tester.getRect(unselectedTile));
    expect(
      titleRect(selectedTile, '选项 A').left,
      moreOrLessEquals(
        radioRect(selectedTile).right + PactaSpacing.sheetOptionLeadingGap,
        epsilon: 0.01,
      ),
    );
    expect(
      titleRect(selectedTile, '选项 A').left,
      titleRect(unselectedTile, '选项 B').left,
    );
    expect(badgeRect(selectedTile).right, badgeRect(unselectedTile).right);

    final beforeOption = optionRect(unselectedTile);
    final beforeRadio = radioRect(unselectedTile);
    final beforeTitle = titleRect(unselectedTile, '选项 B');
    await tester.tap(unselectedTile);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('option-b')), findsOneWidget);
    expect(optionRect(unselectedTile), beforeOption);
    expect(radioRect(unselectedTile), beforeRadio);
    expect(titleRect(unselectedTile, '选项 B'), beforeTitle);
  });

  test('竖排按钮组真实视觉 8dp，信息区保持 12dp 布局间距', () {
    expect(PactaSpacing.verticalButtonGroupGap, PactaSpacing.sm);
    expect(PactaSpacing.cardInfoActionGap, PactaSpacing.md);
    expect(
      PactaSpacing.verticalButtonGroupGap,
      lessThan(PactaSpacing.cardInfoActionGap),
    );
  });
}

Future<void> _pumpSheet(WidgetTester tester, Widget sheet) async {
  tester.view.physicalSize = const Size(393, 873);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: pactaTheme(Brightness.light),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showPactaModalSheet<void>(
                context: context,
                builder: (_) => sheet,
              ),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('打开'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

class _OptionSheetFixture extends StatefulWidget {
  const _OptionSheetFixture();

  @override
  State<_OptionSheetFixture> createState() => _OptionSheetFixtureState();
}

class _OptionSheetFixtureState extends State<_OptionSheetFixture> {
  String _selected = 'a';

  @override
  Widget build(BuildContext context) {
    return PactaModalSheet(
      title: '选项列表',
      closeButtonKey: _closeKey,
      child: RadioGroup<String>(
        groupValue: _selected,
        onChanged: (value) {
          if (value != null) setState(() => _selected = value);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _option('a', '选项 A'),
            const SizedBox(height: PactaSpacing.sheetOptionGap),
            _option('b', '选项 B'),
          ],
        ),
      ),
    );
  }

  Widget _option(String value, String title) => PactaSheetOptionTile(
    tileKey: ValueKey('option-$value'),
    selected: _selected == value,
    leading: PactaSheetRadio<String>(value: value),
    title: title,
    trailing: const PactaStatusBadge(label: '状态'),
    onTap: () => setState(() => _selected = value),
  );
}
