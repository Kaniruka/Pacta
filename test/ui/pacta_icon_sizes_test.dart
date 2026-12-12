import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_focus_heat_legend.dart';

/// 工单 01：全站图标尺度与共享热力图例。
///
/// 两个接缝都在这里锁死：主题层的七档常量是唯一尺寸来源；图例在
/// lib/src/ui/ 里按亮暗主题取 PactaCalendarColors 的五档色块。

Widget _legend({required Brightness brightness, String? label}) => MaterialApp(
  theme: pactaTheme(brightness),
  home: Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: label == null
          ? const PactaFocusHeatLegend()
          : PactaFocusHeatLegend(label: label),
    ),
  ),
);

BoxDecoration _swatchDecoration(WidgetTester tester, int level) =>
    tester
            .widget<Container>(find.byKey(ValueKey('pacta-heat-legend-$level')))
            .decoration!
        as BoxDecoration;

void main() {
  test('PactaIconSizes 七档常量固定为 14/18/20/24/32/40/48 且严格递增', () {
    expect(PactaIconSizes.micro, 14);
    expect(PactaIconSizes.sm, 18);
    expect(PactaIconSizes.compact, 20);
    expect(PactaIconSizes.md, 24);
    expect(PactaIconSizes.lg, 32);
    expect(PactaIconSizes.hero, 40);
    expect(PactaIconSizes.heroLarge, 48);

    const scale = <double>[
      PactaIconSizes.micro,
      PactaIconSizes.sm,
      PactaIconSizes.compact,
      PactaIconSizes.md,
      PactaIconSizes.lg,
      PactaIconSizes.hero,
      PactaIconSizes.heroLarge,
    ];
    expect(scale, <double>[14, 18, 20, 24, 32, 40, 48]);
    for (var index = 1; index < scale.length; index++) {
      expect(
        scale[index],
        greaterThan(scale[index - 1]),
        reason: '尺度必须严格递增：${scale[index - 1]} -> ${scale[index]}',
      );
    }
  });

  testWidgets('PactaFocusHeatLegend 在亮暗主题各渲染五档色块与一条语义说明', (tester) async {
    for (final brightness in Brightness.values) {
      final colors = brightness == Brightness.dark
          ? PactaCalendarColors.dark
          : PactaCalendarColors.light;
      await tester.pumpWidget(_legend(brightness: brightness));
      await tester.pumpAndSettle();

      final theme = Theme.of(tester.element(find.byType(PactaFocusHeatLegend)));
      expect(
        find.text('专注时长'),
        findsOneWidget,
        reason: '${brightness.name}：默认说明文案',
      );
      for (var level = 0; level <= 4; level++) {
        final swatch = find.byKey(ValueKey('pacta-heat-legend-$level'));
        expect(
          swatch,
          findsOneWidget,
          reason: '${brightness.name}：第 $level 档色块必须存在',
        );
        final decoration = _swatchDecoration(tester, level);
        expect(
          decoration.color,
          colors.heatColorsForLevel(level).$1,
          reason: '${brightness.name}：第 $level 档取当前主题的热力底色',
        );
        expect(decoration.borderRadius, BorderRadius.circular(3));
        // 0 档格底与卡片面接近，色块必须靠一层细描边从图例底色上分离。
        final border = decoration.border! as Border;
        expect(border.top.width, 1);
        expect(
          border.top.color,
          theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        );
        expect(tester.getSize(swatch), const Size(12, 12));
      }

      // 第二行以「日期标记」解释底部微点：金色 = 新点亮国策，
      // 珊瑚红 = 国策失败；两者都是 5.5dp 实心圆点。
      expect(find.text('日期标记'), findsOneWidget);
      expect(find.text('新点亮国策'), findsOneWidget);
      expect(find.text('国策失败'), findsOneWidget);
      final lightingDot = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(const ValueKey('pacta-heat-legend-lighting-dot')),
              matching: find.byType(Container),
            )
            .first,
      );
      final lightingDecoration = lightingDot.decoration! as BoxDecoration;
      expect(lightingDecoration.shape, BoxShape.circle);
      expect(lightingDecoration.color, colors.lightingDotColor);
      final failureDot = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(const ValueKey('pacta-heat-legend-failure-dot')),
              matching: find.byType(Container),
            )
            .first,
      );
      final failureDecoration = failureDot.decoration! as BoxDecoration;
      expect(failureDecoration.shape, BoxShape.circle);
      expect(failureDecoration.color, colors.failureDotColor);

      // 五档色块与第二行的两种微点收敛成一条语义说明：颜色深浅解释
      // 专注时长，金点解释新点亮国策，珊瑚红点解释国策失败。
      final semantics = tester.widget<Semantics>(
        find
            .descendant(
              of: find.byType(PactaFocusHeatLegend),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(semantics.container, isTrue);
      expect(semantics.excludeSemantics, isTrue);
      expect(
        semantics.properties.label,
        '专注热力图例：颜色越深表示当天有效专注时长越长'
        '（0 / 不足 30 分钟 / 30 到 90 分钟 / 90 分钟到 3 小时 / 3 小时以上）；'
        '日期标记中，金色圆点表示当天新点亮国策，珊瑚红圆点表示当天有国策失败。',
      );

      // 色块下有一行可见分钟刻度，不再是无声的五块颜色。
      for (var level = 0; level <= 4; level++) {
        final tick = find.byKey(ValueKey('pacta-heat-legend-tick-$level'));
        expect(
          tick,
          findsOneWidget,
          reason: '${brightness.name}：第 $level 档刻度必须存在',
        );
        expect(
          tester.widget<Text>(tick).data,
          PactaFocusHeatLegend.tickLabels[level],
        );
      }
      expect(find.text('0'), findsOneWidget);
      // 极窄刻度是显式白名单：保留 `<30分` 这类无空格写法，避免图例挤行。
      expect(find.text('<30分'), findsOneWidget);
      expect(find.text('<90分'), findsOneWidget);
      expect(find.text('<180分'), findsOneWidget);
      expect(find.text('≥3小时'), findsOneWidget);

      // 每个色块带区间 Tooltip：悬停/长按补齐刻度之间的语义。
      final tooltip = tester.widget<Tooltip>(
        find.ancestor(
          of: find.byKey(const ValueKey('pacta-heat-legend-4')),
          matching: find.byType(Tooltip),
        ),
      );
      expect(tooltip.message, PactaFocusHeatLegend.rangeLabels[4]);

      final label = tester.widget<Text>(find.text('专注时长'));
      expect(label.style?.color, theme.colorScheme.onSurfaceVariant);
      expect(label.style?.fontSize, theme.textTheme.bodySmall?.fontSize);
    }
  });

  testWidgets('亮暗主题的色块颜色来自各自色阶而不是同一套写死颜色', (tester) async {
    Future<List<Color?>> palette(Brightness brightness) async {
      await tester.pumpWidget(_legend(brightness: brightness));
      await tester.pumpAndSettle();
      return [
        for (var level = 0; level <= 4; level++)
          _swatchDecoration(tester, level).color,
      ];
    }

    final light = await palette(Brightness.light);
    final dark = await palette(Brightness.dark);
    expect(light, isNot(equals(dark)));
    expect(light, [
      for (var level = 0; level <= 4; level++)
        PactaCalendarColors.light.heatColorsForLevel(level).$1,
    ]);
    expect(dark, [
      for (var level = 0; level <= 4; level++)
        PactaCalendarColors.dark.heatColorsForLevel(level).$1,
    ]);
  });

  testWidgets('自定义 label 只替换说明文字，五档色块与语义不变', (tester) async {
    await tester.pumpWidget(
      _legend(brightness: Brightness.light, label: '本周专注：越深越久'),
    );
    await tester.pumpAndSettle();

    expect(find.text('本周专注：越深越久'), findsOneWidget);
    expect(find.text('专注时长'), findsNothing);
    for (var level = 0; level <= 4; level++) {
      expect(find.byKey(ValueKey('pacta-heat-legend-$level')), findsOneWidget);
    }
    // 自定义前缀只替换第一行说明，第二行的日期标记说明保持不变。
    expect(find.text('日期标记'), findsOneWidget);
    expect(find.text('新点亮国策'), findsOneWidget);
    expect(find.text('国策失败'), findsOneWidget);
    final semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: find.byType(PactaFocusHeatLegend),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(
      semantics.properties.label,
      '专注热力图例：颜色越深表示当天有效专注时长越长'
      '（0 / 不足 30 分钟 / 30 到 90 分钟 / 90 分钟到 3 小时 / 3 小时以上）；'
      '日期标记中，金色圆点表示当天新点亮国策，珊瑚红圆点表示当天有国策失败。',
      reason: '自定义前缀只改可见文案；读屏仍听到完整的两行标记说明',
    );
  });

  testWidgets('图例两行左右对齐，窄屏与 2.0x 字号自动折行不溢出', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    for (final (width, scale) in const <(double, double)>[
      (360, 1),
      (320, 1),
      (360, 2),
      (320, 2),
    ]) {
      tester.view.physicalSize = Size(width, 900);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: PactaFocusHeatLegend(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('日期标记'), findsOneWidget);
      expect(find.text('新点亮国策'), findsOneWidget);
      expect(find.text('国策失败'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: '$width × ${scale}x 不得溢出');

      if (width == 360 && scale == 1) {
        final labelRect = tester.getRect(find.text('专注时长'));
        final dateLabelRect = tester.getRect(find.text('日期标记'));
        expect(
          dateLabelRect.left,
          closeTo(labelRect.left, 0.5),
          reason: '$width：日期标记与专注时长左缘严格对齐',
        );
        final lastTick = tester.getRect(
          find.byKey(const ValueKey('pacta-heat-legend-tick-4')),
        );
        final failureLabel = tester.getRect(find.text('国策失败'));
        expect(
          failureLabel.right,
          closeTo(lastTick.right, 0.5),
          reason: '$width：第二行标记说明与五档刻度右缘严格对齐',
        );
      }
    }
  });
}
