import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/app/pacta_locales.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_page_header.dart';

Widget _host({required Widget child}) => MaterialApp(
  locale: const Locale('zh', 'CN'),
  localizationsDelegates: pactaLocalizationsDelegates,
  supportedLocales: pactaSupportedLocales,
  theme: pactaTheme(Brightness.light),
  // 与 main.dart 相同：本地化后用本地化字阶补齐 AppBar 标题样式。
  builder: (context, child) => Theme(
    data: applyPactaPageTitle(Theme.of(context)),
    child: child ?? const SizedBox.shrink(),
  ),
  home: Scaffold(
    appBar: AppBar(leading: const BackButton(), title: const Text('页面标题')),
    body: child,
  ),
);

void main() {
  testWidgets('AppBar 与 PactaPageHeader 共用 titleLarge 22sp semibold', (
    tester,
  ) async {
    await tester.pumpWidget(_host(child: const PactaPageHeader(title: '页标题')));
    await tester.pumpAndSettle();

    final appBarStyle = DefaultTextStyle.of(tester.element(find.text('页面标题')))
        .style;
    expect(appBarStyle.fontSize, 22);
    expect(appBarStyle.fontWeight, FontWeight.w600);

    final headerText = tester.widget<Text>(find.text('页标题'));
    expect(headerText.style?.fontSize, 22);
    expect(headerText.style?.fontWeight, FontWeight.w600);
  });

  testWidgets('AppBar 返回图标到标题的间隙与页边距同为 16dp', (tester) async {
    await tester.pumpWidget(_host(child: const SizedBox.shrink()));
    await tester.pumpAndSettle();

    final backIcon = find.descendant(
      of: find.byType(BackButton),
      matching: find.byType(Icon),
    );
    final iconRect = tester.getRect(backIcon);
    final titleRect = tester.getRect(find.text('页面标题'));
    expect(titleRect.left - iconRect.right, closeTo(16, 0.5));
  });
}
