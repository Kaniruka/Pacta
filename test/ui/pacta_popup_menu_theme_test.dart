import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_popup_menu_button.dart';

void main() {
  group('弹出菜单主题', () {
    test('亮暗主题都用卡片同族 20dp 圆角', () {
      for (final brightness in Brightness.values) {
        final theme = pactaTheme(brightness);
        final shape = theme.popupMenuTheme.shape! as RoundedRectangleBorder;
        final radius = shape.borderRadius.resolve(TextDirection.ltr);
        expect(radius.topLeft.x, PactaSpacing.cardRadius);
        expect(radius.topRight.x, PactaSpacing.cardRadius);
        expect(radius.bottomLeft.x, PactaSpacing.cardRadius);
        expect(radius.bottomRight.x, PactaSpacing.cardRadius);
      }
    });

    test('深色菜单抬高一档容器色，亮暗都有 1dp 发丝轮廓', () {
      final light = pactaTheme(Brightness.light);
      final dark = pactaTheme(Brightness.dark);
      expect(light.popupMenuTheme.color, PactaSurfaces.light.card);
      expect(dark.popupMenuTheme.color, dark.colorScheme.surfaceContainerHigh);
      for (final theme in [light, dark]) {
        final shape = theme.popupMenuTheme.shape! as RoundedRectangleBorder;
        expect(shape.side.width, 1);
        expect(shape.side.color, theme.colorScheme.outlineVariant);
        expect(
          theme.popupMenuTheme.menuPadding,
          const EdgeInsets.all(PactaSpacing.xs),
        );
      }
    });
  });

  group('统一菜单按钮', () {
    testWidgets('菜单项取 12dp 圆角，外层仍为 20dp 且裁切', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: Center(
              child: PactaPopupMenuButton<String>(
                key: const ValueKey('menu'),
                items: const [
                  PactaMenuItem(value: 'edit', label: '编辑'),
                  PactaMenuItem(
                    value: 'delete',
                    label: '删除',
                    destructive: true,
                  ),
                ],
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu')));
      await tester.pumpAndSettle();

      final anchor = tester.widget<MenuAnchor>(find.byType(MenuAnchor));
      expect(anchor.clipBehavior, Clip.antiAlias);
      final menuShape =
          anchor.style!.shape!.resolve({})! as RoundedRectangleBorder;
      expect(
        menuShape.borderRadius.resolve(TextDirection.ltr).topLeft.x,
        PactaSpacing.cardRadius,
      );
      expect(
        anchor.style!.padding!.resolve({}),
        const EdgeInsets.all(PactaSpacing.xs),
      );

      final items = tester
          .widgetList<MenuItemButton>(find.byType(MenuItemButton))
          .toList();
      expect(items, hasLength(2));
      for (final item in items) {
        final shape = item.style!.shape!.resolve({})! as RoundedRectangleBorder;
        expect(
          shape.borderRadius.resolve(TextDirection.ltr).topLeft.x,
          PactaSpacing.menuItemRadius,
        );
      }

      final colors = Theme.of(tester.element(find.byType(MenuAnchor)))
          .colorScheme;
      expect(items.first.style!.foregroundColor, isNull);
      expect(
        items.last.style!.foregroundColor!.resolve({}),
        colors.error,
        reason: '危险项只改前景色，字阶仍由菜单统一提供',
      );
    });

    testWidgets('图标触发器用真实 IconButton，不再是裸 InkWell 方块', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: Center(
              child: PactaPopupMenuButton<String>(
                tooltip: '更多',
                icon: const Icon(Icons.more_vert),
                items: const [PactaMenuItem(value: 'a', label: '甲')],
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(IconButton), findsOneWidget);
      final trigger = find.ancestor(
        of: find.byType(IconButton),
        matching: find.byType(PactaPopupMenuButton<String>),
      );
      expect(trigger, findsOneWidget);
      // 旧实现的触发器是外层裸 InkWell；真实 IconButton 的自绘状态层在其内部。
      expect(
        find.ancestor(
          of: find.byType(IconButton),
          matching: find.byType(InkWell),
        ),
        findsNothing,
        reason: 'IconButton 外层不得再包一层裸 InkWell（直角状态层来源）',
      );
    });

    testWidgets('文字触发器用真实 TextButton，与同排文字入口同形', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: Center(
              child: PactaPopupMenuButton<String>(
                label: '简洁视图',
                items: const [PactaMenuItem(value: 'a', label: '甲')],
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final button = find.byType(TextButton);
      expect(button, findsOneWidget);
      expect(find.text('简洁视图'), findsOneWidget);
      // 文字已可见，触发器不得再套同文 tooltip。
      expect(find.byTooltip('简洁视图'), findsNothing);
    });

    testWidgets('菜单项支持线性图标、选中勾选与分组分隔线', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: Center(
              child: PactaPopupMenuButton<String>(
                key: const ValueKey('menu'),
                tooltip: '更多',
                items: const [
                  PactaMenuItem(
                    value: 'view',
                    label: '简约视图',
                    icon: LucideIcons.layoutTemplate,
                    selected: true,
                  ),
                  PactaMenuItem(
                    value: 'immersive',
                    label: '隐藏控件',
                    icon: LucideIcons.eyeOff,
                  ),
                  PactaMenuItem(
                    value: 'history',
                    label: '历史',
                    icon: LucideIcons.history,
                    dividerBefore: true,
                  ),
                ],
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu')));
      await tester.pumpAndSettle();

      for (final icon in const [
        LucideIcons.layoutTemplate,
        LucideIcons.eyeOff,
        LucideIcons.history,
      ]) {
        expect(find.byIcon(icon), findsOneWidget);
      }
      expect(find.byType(Divider), findsOneWidget);
      final selected = tester.widget<MenuItemButton>(
        find.ancestor(
          of: find.text('简约视图'),
          matching: find.byType(MenuItemButton),
        ),
      );
      final colors = Theme.of(tester.element(find.text('简约视图'))).colorScheme;
      expect(selected.style?.foregroundColor?.resolve({}), colors.primary);
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('简约视图'),
            matching: find.byType(MenuItemButton),
          ),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      expect(
        tester.getRect(find.byType(Divider)).top,
        greaterThanOrEqualTo(tester.getRect(find.text('隐藏控件')).bottom),
      );
      expect(
        tester.getRect(find.text('历史')).top,
        greaterThanOrEqualTo(tester.getRect(find.byType(Divider)).bottom),
      );
    });

    testWidgets('图标触发器支持圆形底色与前景色', (tester) async {
      final theme = pactaTheme(Brightness.light);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Center(
              child: PactaPopupMenuButton<String>(
                key: const ValueKey('menu'),
                tooltip: '新建',
                iconBackgroundColor: theme.colorScheme.primaryContainer,
                iconForegroundColor: theme.colorScheme.onPrimaryContainer,
                icon: const Icon(LucideIcons.plus),
                items: const [PactaMenuItem(value: 'a', label: '甲')],
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final trigger = tester.widget<IconButton>(
        find.descendant(
          of: find.byKey(const ValueKey('menu')),
          matching: find.byType(IconButton),
        ),
      );
      expect(
        trigger.style?.backgroundColor?.resolve({}),
        theme.colorScheme.primaryContainer,
      );
      expect(
        trigger.style?.foregroundColor?.resolve({}),
        theme.colorScheme.onPrimaryContainer,
      );
      expect(trigger.style?.shape?.resolve({}), isA<CircleBorder>());
    });

    testWidgets('鼠标关闭菜单后释放触发器上的键盘焦点', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: Center(
              child: PactaPopupMenuButton<String>(
                tooltip: '更多',
                items: const [PactaMenuItem(value: 'a', label: '甲')],
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gestures = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gestures.addPointer(location: Offset.zero);
      addTearDown(gestures.removePointer);
      await gestures.moveTo(tester.getCenter(find.byTooltip('更多')));
      await tester.tap(find.byTooltip('更多'));
      await tester.pumpAndSettle();
      expect(find.text('甲'), findsOneWidget);

      // 点菜单外关闭：指针打开，触发器不再保留焦点环。
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('甲'), findsNothing);
      final triggerContext = tester.element(find.byTooltip('更多'));
      final focusNode = Focus.of(triggerContext);
      expect(focusNode.hasFocus, isFalse, reason: '指针关闭后焦点应释放');
    });
  });

  group('气泡主题', () {
    test('深色不再用默认亮白块，统一向上弹出', () {
      for (final brightness in Brightness.values) {
        final theme = pactaTheme(brightness);
        final tooltip = theme.tooltipTheme;
        expect(tooltip.preferBelow, isFalse, reason: '气泡默认向上，避开下方画布');
        expect(tooltip.verticalOffset, PactaSpacing.sm);
        final decoration = tooltip.decoration! as BoxDecoration;
        expect(decoration.color, isNot(Colors.white));
        expect((decoration.borderRadius! as BorderRadius).topLeft.x, 8);
      }
      final dark = pactaTheme(Brightness.dark);
      expect(
        (dark.tooltipTheme.decoration! as BoxDecoration).color,
        dark.colorScheme.surfaceContainerHighest,
      );
      expect(dark.tooltipTheme.textStyle?.color, dark.colorScheme.onSurface);
    });
  });
}
