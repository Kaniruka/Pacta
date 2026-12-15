import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_circle_icon_button.dart';
import 'package:pacta/src/ui/pacta_form_controls.dart';

BorderRadius radiusOf(InputBorder? border) {
  expect(border, isA<OutlineInputBorder>());
  return (border! as OutlineInputBorder).borderRadius;
}

void main() {
  group('主题色板与令牌', () {
    test('亮色页面 / 卡片 / 发丝线与 Telegram 风格中性色板一致', () {
      const surfaces = PactaSurfaces.light;
      expect(surfaces.page, const Color(0xfff4f6f8));
      expect(surfaces.card, const Color(0xffffffff));
      expect(surfaces.actionBar, const Color(0xffffffff));
      expect(surfaces.hairline, const Color(0xffe5e9f0));

      final colors = pactaTheme(Brightness.light).colorScheme;
      expect(colors.primary, const Color(0xff0b57d0));
      expect(colors.primaryContainer, const Color(0xffd3e3fd));
      expect(colors.onPrimaryContainer, const Color(0xff041e49));
      expect(colors.surface, const Color(0xffffffff));
      expect(colors.surfaceContainerLowest, const Color(0xffffffff));
      expect(colors.surfaceContainerLow, const Color(0xfff4f6f8));
      expect(colors.surfaceContainer, const Color(0xffeceff3));
      expect(colors.surfaceContainerHigh, const Color(0xffe6eaf0));
      expect(colors.surfaceContainerHighest, const Color(0xffdee3ea));
      expect(colors.outlineVariant, const Color(0xffd0d5dd));
    });

    test('近影令牌是柔和黑而不是误写的白色', () {
      expect(PactaSurfaces.glassShadowNearLight, const Color(0x0f000000));
    });

    test('磨砂底栏填充与底部留白令牌统一收口', () {
      expect(PactaSurfaces.glassBarFillLight, const Color(0xd1ffffff));
      expect(PactaSurfaces.glassBarFillDark, const Color(0xcc23262d));
      expect(PactaSpacing.bottomBarClearance, PactaSpacing.xl);
    });

    test('动效令牌固定为 180 / 220 毫秒与 easeOutCubic', () {
      expect(PactaMotion.selectionDuration, const Duration(milliseconds: 180));
      expect(PactaMotion.expandDuration, const Duration(milliseconds: 220));
      expect(PactaMotion.curve, Curves.easeOutCubic);
    });
  });

  group('输入框统一 16dp 圆角', () {
    test('主题 InputDecorationTheme 的常规与错误态边框都是 16dp', () {
      for (final brightness in Brightness.values) {
        final theme = pactaTheme(brightness);
        final decoration = theme.inputDecorationTheme;
        expect(PactaSpacing.inputRadius, 16);
        for (final border in [
          decoration.border,
          decoration.enabledBorder,
          decoration.disabledBorder,
          decoration.focusedBorder,
          decoration.errorBorder,
          decoration.focusedErrorBorder,
        ]) {
          expect(radiusOf(border), BorderRadius.circular(16));
        }
      }
    });

    testWidgets('pactaCardInputDecoration 的常规与错误态边框都是 16dp', (tester) async {
      late InputDecoration decoration;
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Builder(
            builder: (context) {
              decoration = pactaCardInputDecoration(
                context,
                labelText: '字段',
                errorText: '错误',
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(radiusOf(decoration.border), BorderRadius.circular(16));
      expect(radiusOf(decoration.enabledBorder), BorderRadius.circular(16));
      expect(radiusOf(decoration.disabledBorder), BorderRadius.circular(16));
      expect(radiusOf(decoration.focusedBorder), BorderRadius.circular(16));
      expect(radiusOf(decoration.errorBorder), BorderRadius.circular(16));
      expect(
        radiusOf(decoration.focusedErrorBorder),
        BorderRadius.circular(16),
      );
    });
  });

  group('40dp 圆形浮钮', () {
    Future<Material> pumpButton(
      WidgetTester tester,
      Brightness brightness,
    ) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(brightness),
          home: Scaffold(
            body: Center(
              child: PactaCircleIconButton(
                key: key,
                icon: Icons.arrow_back,
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byKey(key)), const Size(48, 48));
      final material = find
          .descendant(of: find.byKey(key), matching: find.byType(Material))
          .first;
      expect(tester.getSize(material), const Size(40, 40));
      return tester.widget<Material>(material);
    }

    testWidgets('亮色为纯白圆形表面、无硬边框', (tester) async {
      final material = await pumpButton(tester, Brightness.light);
      expect(material.color, Colors.white);
      final shape = material.shape! as CircleBorder;
      expect(shape.side, BorderSide.none);
      expect(material.elevation, greaterThan(0));
    });

    testWidgets('暗色取 surfaceContainerHigh 并带 1dp 发丝边框', (tester) async {
      final material = await pumpButton(tester, Brightness.dark);
      final colors = pactaTheme(Brightness.dark).colorScheme;
      expect(material.color, colors.surfaceContainerHigh);
      final shape = material.shape! as CircleBorder;
      expect(shape.side.color, colors.outlineVariant);
      expect(shape.side.width, 1);
      expect(material.elevation, 0);
    });

    testWidgets('二级页返回键渲染圆形浮钮并返回上一页', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => const Scaffold(
                        appBar: _BackBar(),
                        body: SizedBox.shrink(),
                      ),
                    ),
                  ),
                  child: const Text('打开二级页'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开二级页'));
      await tester.pumpAndSettle();
      expect(find.byType(PactaBackButton), findsOneWidget);
      expect(find.byType(PactaCircleIconButton), findsOneWidget);
      await tester.tap(find.byType(PactaBackButton));
      await tester.pumpAndSettle();
      expect(find.text('打开二级页'), findsOneWidget);
    });

    testWidgets('栈底页面不渲染无动作的返回键', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: const Scaffold(appBar: _BackBar(), body: SizedBox.shrink()),
        ),
      );
      expect(find.byType(PactaBackButton), findsOneWidget);
      expect(find.byType(PactaCircleIconButton), findsNothing);
    });
  });

  group('返回键扁平 Tonal 圆钮', () {
    Future<void> pumpBackBar(
      WidgetTester tester,
      Brightness brightness, {
      Size size = const Size(360, 800),
    }) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = size * 2;
      addTearDown(tester.view.reset);
      // 同一用例内多次量不同视口时先卸载，避免 Navigator 保留上一轮的二级页。
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(brightness),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => const Scaffold(
                        appBar: _BackBar(),
                        body: SizedBox.shrink(),
                      ),
                    ),
                  ),
                  child: const Text('打开二级页'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开二级页'));
      await tester.pumpAndSettle();
    }

    Finder circleMaterial() => find
        .descendant(
          of: find.byType(PactaCircleIconButton),
          matching: find.byType(Material),
        )
        .first;

    testWidgets('亮色取 surfaceContainer、零投影零描边，圆面保持 40dp', (tester) async {
      await pumpBackBar(tester, Brightness.light);
      final colors = pactaTheme(Brightness.light).colorScheme;
      final material = tester.widget<Material>(circleMaterial());
      expect(tester.getSize(circleMaterial()), const Size(40, 40));
      expect(material.color, colors.surfaceContainer);
      expect(material.elevation, 0);
      expect((material.shape! as CircleBorder).side, BorderSide.none);
    });

    testWidgets('暗色同样取 surfaceContainer、零投影零描边', (tester) async {
      await pumpBackBar(tester, Brightness.dark);
      final colors = pactaTheme(Brightness.dark).colorScheme;
      final material = tester.widget<Material>(circleMaterial());
      expect(tester.getSize(circleMaterial()), const Size(40, 40));
      expect(material.color, colors.surfaceContainer);
      expect(material.elevation, 0);
      expect((material.shape! as CircleBorder).side, BorderSide.none);
    });

    testWidgets('360/393dp 下圆钮左缘对齐页边距，标题留 16dp 且垂直居中', (tester) async {
      for (final size in const <Size>[Size(360, 800), Size(393, 873)]) {
        await pumpBackBar(tester, Brightness.light, size: size);
        final circle = tester.getRect(circleMaterial());
        final title = tester.getRect(find.text('二级页'));
        final gutter = PactaSpacing.gutterFor(size.width);
        expect(circle.width, 40, reason: '$size：圆面保持 40dp');
        expect(circle.left, closeTo(gutter, 0.5), reason: '$size：圆左缘与页面边距同线');
        expect(circle.right, closeTo(gutter + 40, 0.5));
        expect(
          title.left - circle.right,
          closeTo(PactaSpacing.lg, 0.5),
          reason: '$size：圆钮到标题保持 16dp',
        );
        expect(
          circle.center.dy,
          closeTo(title.center.dy, 0.5),
          reason: '$size：圆钮与标题垂直居中',
        );
        expect(
          tester.getSize(find.byType(PactaCircleIconButton)),
          const Size(48, 48),
          reason: '$size：命中区保持 48dp',
        );
      }
    });
  });
}

class _BackBar extends StatelessWidget implements PreferredSizeWidget {
  const _BackBar();

  @override
  Widget build(BuildContext context) =>
      AppBar(leading: const PactaBackButton(), title: const Text('二级页'));

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
