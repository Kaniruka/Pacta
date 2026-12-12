import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_calendar_day_cell.dart';
import 'package:pacta/src/ui/pacta_calendar_micro_dot.dart';

void main() {
  test('五档专注热力在亮暗主题都达到 4.5:1', () {
    for (final colors in [
      PactaCalendarColors.light,
      PactaCalendarColors.dark,
    ]) {
      for (var level = 0; level <= 4; level++) {
        final (background, foreground) = colors.heatColorsForLevel(level);
        expect(
          _contrast(background, foreground),
          greaterThanOrEqualTo(4.5),
          reason: '热力第 $level 档前景对比度',
        );
      }
    }
  });

  test('计划日历四类业务底与 heat0 中性底块的正文/标记达到 4.5:1', () {
    for (final colors in [
      PactaCalendarColors.light,
      PactaCalendarColors.dark,
    ]) {
      for (final (name, background, foreground) in <(String, Color, Color)>[
        ('全部完成', colors.allCompleteBackground, colors.allCompleteForeground),
        ('有安排', colors.hasPlansBackground, colors.hasPlansForeground),
        ('放假日', colors.holidayBackground, colors.holidayForeground),
        ('普通 heat0', colors.heat0Background, colors.heat0Foreground),
      ]) {
        expect(
          _contrast(background, foreground),
          greaterThanOrEqualTo(4.5),
          reason: '$name 底的公历数字与底部标记对比度',
        );
      }
      for (final background in [
        colors.hasPlansBackground,
        colors.allCompleteBackground,
      ]) {
        expect(
          _contrast(background, colors.holidayForeground),
          greaterThanOrEqualTo(4.5),
          reason: '放假日短标签在 $background 上',
        );
      }
    }
  });

  test('随手记蓝点与热力金/失败珊瑚红微点在格底上可辨识', () {
    for (final colors in [
      PactaCalendarColors.light,
      PactaCalendarColors.dark,
    ]) {
      expect(
        _contrast(colors.noteDotColor, colors.hasPlansBackground),
        greaterThanOrEqualTo(3),
        reason: '蓝点落在有安排黄底上',
      );
      expect(
        _contrast(colors.noteDotColor, colors.allCompleteBackground),
        greaterThanOrEqualTo(3),
        reason: '蓝点落在全部完成绿底上',
      );
      expect(
        _contrast(colors.noteDotColor, colors.heat0Background),
        greaterThanOrEqualTo(3),
        reason: '蓝点落在普通中性底上',
      );
      // 深绿 heat2–heat4 上的金点是更亮一档的同一色相，与格底不同色；
      // 可读性由日格里的 1dp 对比托底承担（几何测试断言托底存在）。
      for (final level in [2, 3, 4]) {
        final background = colors.heatColorsForLevel(level).$1;
        expect(
          colors.lightingDotForLevel(level),
          isNot(background),
          reason: 'heat$level 上的金点不能与热力底色同色',
        );
        expect(
          colors.failureDotColor,
          isNot(background),
          reason: 'heat$level 上的珊瑚红点不能与热力底色同色',
        );
      }
      expect(colors.lightingDotForLevel(0), colors.lightingDotColor);
      expect(colors.lightingDotForLevel(1), colors.lightingDotColor);
      expect(colors.lightingDotForLevel(2), colors.lightingDotColorOnDarkHeat);
    }
  });

  test('暗色 0 档热力与卡片面保持可辨认明度差', () {
    final dark = PactaCalendarColors.dark;
    final card = PactaSurfaces.dark.card;
    final ratio = _contrast(dark.heat0Background, card);
    expect(
      ratio,
      greaterThanOrEqualTo(1.2),
      reason: 'heat0 不能和暗色卡片面融成一块；实际对比度 $ratio',
    );
    expect(
      (dark.heat0Background.computeLuminance() - card.computeLuminance()).abs(),
      greaterThanOrEqualTo(0.012),
      reason: '零档格底必须比卡片面亮一个可感知档位',
    );
    expect(dark.heat0Background, isNot(const Color(0xff232730)));
  });

  test('失败标记是温和珊瑚红，不再使用刺眼纯红', () {
    expect(PactaCalendarColors.light.failureDotColor, const Color(0xFFD94B43));
    expect(PactaCalendarColors.dark.failureDotColor, const Color(0xFFF28B82));
    for (final colors in [
      PactaCalendarColors.light,
      PactaCalendarColors.dark,
    ]) {
      for (final background in [
        colors.heat3Background,
        colors.heat4Background,
      ]) {
        expect(
          colors.failureDotColor,
          isNot(background),
          reason: '失败标不能与热力底色同色',
        );
      }
    }
  });

  test('copyWith 与 lerp 都携带随手记/点亮/失败标记色', () {
    const customNote = Color(0xFF123456);
    const customLighting = Color(0xFF654321);
    const customFailure = Color(0xFFABCDEF);
    final copied = PactaCalendarColors.light.copyWith(
      noteDotColor: customNote,
      lightingDotColor: customLighting,
      failureDotColor: customFailure,
    );
    expect(copied.noteDotColor, customNote);
    expect(copied.lightingDotColor, customLighting);
    expect(copied.failureDotColor, customFailure);
    final lerped = PactaCalendarColors.light.lerp(
      PactaCalendarColors.dark,
      0.5,
    );
    expect(
      lerped.noteDotColor,
      Color.lerp(
        PactaCalendarColors.light.noteDotColor,
        PactaCalendarColors.dark.noteDotColor,
        0.5,
      ),
    );
    expect(
      lerped.lightingDotColorOnDarkHeat,
      Color.lerp(
        PactaCalendarColors.light.lightingDotColorOnDarkHeat,
        PactaCalendarColors.dark.lightingDotColorOnDarkHeat,
        0.5,
      ),
    );
  });

  test('热力档位按 30 / 90 / 180 分钟边界划分', () {
    expect(PactaCalendarColors.heatLevelForSeconds(0), 0);
    expect(PactaCalendarColors.heatLevelForSeconds(-1), 0);
    expect(PactaCalendarColors.heatLevelForSeconds(1), 1);
    expect(PactaCalendarColors.heatLevelForSeconds(1799), 1);
    expect(PactaCalendarColors.heatLevelForSeconds(1800), 2);
    expect(PactaCalendarColors.heatLevelForSeconds(5399), 2);
    expect(PactaCalendarColors.heatLevelForSeconds(5400), 3);
    expect(PactaCalendarColors.heatLevelForSeconds(10799), 3);
    expect(PactaCalendarColors.heatLevelForSeconds(10800), 4);
    expect(PactaCalendarColors.heatLevelForSeconds(999999), 4);
  });

  test('heatColorsForLevel 夹取越界档位', () {
    final colors = PactaCalendarColors.light;
    expect(colors.heatColorsForLevel(-3), (
      colors.heat0Background,
      colors.heat0Foreground,
    ));
    expect(colors.heatColorsForLevel(9), (
      colors.heat4Background,
      colors.heat4Foreground,
    ));
  });

  testWidgets('today + selected：只保留一层选中描边、业务背景不被覆写、无格内今字', (tester) async {
    const cellKey = ValueKey('day-cell');
    var taps = 0;
    final colors = PactaCalendarColors.light;
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 80,
              height: 80,
              child: PactaCalendarDayBox(
                dayNumber: '20',
                selected: true,
                today: true,
                backgroundColor: colors.heat2Background,
                foregroundColor: colors.heat2Foreground,
                subLabel: const Text('今天'),
                bottomDot: const PactaCalendarMicroDot(
                  key: ValueKey('bottom-dot'),
                  style: PactaCalendarMicroDotStyle.lighting,
                  color: Color(0xFFB8860B),
                ),
                cellKey: cellKey,
                onTap: () => taps++,
              ),
            ),
          ),
        ),
      ),
    );

    final ink = tester.widget<Ink>(
      find.descendant(of: find.byKey(cellKey), matching: find.byType(Ink)),
    );
    final decoration = ink.decoration! as BoxDecoration;
    expect(decoration.color, colors.heat2Background);
    final border = decoration.border! as Border;
    expect(border.top.width, 2);
    expect(border.left.width, 2);
    expect(border.right.width, 2);
    expect(border.bottom.width, 2);
    expect(border.top.color, colors.selectedBorder);
    expect(tester.getSize(find.byType(Ink)), const Size(80, 80));
    final secondBorder = find.descendant(
      of: find.byKey(cellKey),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).border != null,
      ),
    );
    expect(secondBorder, findsNothing);

    // 今天不再在格内画 '今'：副标签由调用方写成“今天”。
    expect(find.text('今'), findsNothing);
    expect(find.text('今天'), findsOneWidget);
    expect(find.byKey(const ValueKey('bottom-dot')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('bottom-dot'))),
      const Size(5.5, 5.5),
    );

    final semantics = tester.widget<Semantics>(
      find
          .ancestor(of: find.byKey(cellKey), matching: find.byType(Semantics))
          .first,
    );
    expect(semantics.properties.selected, isTrue);
    expect(semantics.properties.button, isTrue);

    await tester.tap(find.byKey(cellKey));
    expect(taps, 1);
  });

  testWidgets('仅今天：1.5dp 中性描边，没有任何格内今日字形', (tester) async {
    final colors = PactaCalendarColors.light;
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 72,
              height: 72,
              child: PactaCalendarDayBox(
                dayNumber: '21',
                today: true,
                foregroundColor: colors.heat0Foreground,
                backgroundColor: colors.heat0Background,
                cellKey: const ValueKey('today-cell'),
              ),
            ),
          ),
        ),
      ),
    );
    final ink = tester.widget<Ink>(
      find.descendant(
        of: find.byKey(const ValueKey('today-cell')),
        matching: find.byType(Ink),
      ),
    );
    final border = (ink.decoration! as BoxDecoration).border! as Border;
    expect(border.top.width, 1.5);
    expect(border.top.color, colors.todayBorder);
    expect(find.text('今'), findsNothing);
    expect(find.text('今天'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('today-cell')),
        matching: find.byType(Text),
      ),
      findsOneWidget,
      reason: '格内只剩日期数字一个文本，今天的语义只由描边表达',
    );
  });

  testWidgets('仅选中：不显示今标识；都未设置时不画边框', (tester) async {
    final colors = PactaCalendarColors.light;
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: Column(
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: PactaCalendarDayBox(
                  dayNumber: '22',
                  selected: true,
                  foregroundColor: colors.selectedForeground,
                  cellKey: const ValueKey('selected-cell'),
                ),
              ),
              SizedBox(
                width: 72,
                height: 72,
                child: PactaCalendarDayBox(
                  dayNumber: '23',
                  foregroundColor: colors.heat0Foreground,
                  cellKey: const ValueKey('plain-cell'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final selectedInk = tester.widget<Ink>(
      find.descendant(
        of: find.byKey(const ValueKey('selected-cell')),
        matching: find.byType(Ink),
      ),
    );
    final selectedBorder =
        (selectedInk.decoration! as BoxDecoration).border! as Border;
    expect(selectedBorder.top.width, 2);
    expect(selectedBorder.top.color, colors.selectedBorder);
    expect(find.text('今'), findsNothing);

    final plainInk = tester.widget<Ink>(
      find.descendant(
        of: find.byKey(const ValueKey('plain-cell')),
        matching: find.byType(Ink),
      ),
    );
    expect((plainInk.decoration! as BoxDecoration).border, isNull);
    expect((plainInk.decoration! as BoxDecoration).color, isNull);
  });

  testWidgets('空心环、实心点、主蓝点都是 5.5×5.5dp 且等高', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final style in PactaCalendarMicroDotStyle.values)
                PactaCalendarMicroDot(
                  key: ValueKey('dot-${style.name}'),
                  style: style,
                  color: const Color(0xFF0B57D0),
                ),
            ],
          ),
        ),
      ),
    );
    for (final style in PactaCalendarMicroDotStyle.values) {
      expect(
        tester.getSize(find.byKey(ValueKey('dot-${style.name}'))),
        const Size(5.5, 5.5),
        reason: '${style.name} 微点必须与其他样式等高',
      );
    }
    final hollow = find.byKey(const ValueKey('dot-hollow'));
    final ring = tester.widget<Container>(
      find.descendant(of: hollow, matching: find.byType(Container)).first,
    );
    final decoration = ring.decoration! as BoxDecoration;
    expect(decoration.color, Colors.transparent);
    expect((decoration.border! as Border).top.width, 1.6);
    final solid = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(const ValueKey('dot-solid')),
            matching: find.byType(Container),
          )
          .first,
    );
    expect((solid.decoration! as BoxDecoration).color, const Color(0xFF0B57D0));
    expect((solid.decoration! as BoxDecoration).border, isNull);
  });

  testWidgets('深色热力底上的微点托底只填充、不产生第二层描边', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: const Scaffold(
          body: Center(
            child: PactaCalendarMicroDot(
              key: ValueKey('halo-dot'),
              style: PactaCalendarMicroDotStyle.lighting,
              color: Color(0xFFF6C343),
              haloColor: Color(0xE6FFFFFF),
            ),
          ),
        ),
      ),
    );
    final haloFinder = find.descendant(
      of: find.byKey(const ValueKey('halo-dot')),
      matching: find.byType(Container),
    );
    expect(haloFinder, findsNWidgets(2), reason: '托底容器 + 微点本体');
    for (final element in haloFinder.evaluate()) {
      final decoration =
          (element.widget as Container).decoration as BoxDecoration?;
      expect(decoration?.border, isNull, reason: '托底只填充，绝不描边');
    }
  });
}

double _contrast(Color a, Color b) {
  final luminanceA = a.computeLuminance();
  final luminanceB = b.computeLuminance();
  final lighter = luminanceA > luminanceB ? luminanceA : luminanceB;
  final darker = luminanceA > luminanceB ? luminanceB : luminanceA;
  return (lighter + 0.05) / (darker + 0.05);
}
