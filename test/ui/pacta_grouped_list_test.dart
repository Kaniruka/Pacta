import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';

void main() {
  testWidgets('PactaSectionHeader 使用主蓝色 titleSmall 与默认内边距', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: PactaSectionHeader(
            title: '账号',
            trailing: TextButton(onPressed: () {}, child: const Text('管理')),
          ),
        ),
      ),
    );
    final theme = Theme.of(tester.element(find.text('账号')));
    final title = tester.widget<Text>(find.text('账号'));
    expect(title.style?.color, theme.colorScheme.primary);
    expect(title.style?.fontWeight, PactaFonts.medium);
    expect(title.style?.fontSize, theme.textTheme.titleSmall?.fontSize);
    expect(
      tester
          .widget<PactaSectionHeader>(find.byType(PactaSectionHeader))
          .padding,
      PactaSpacing.sectionHeaderInsets,
    );
    expect(
      PactaSpacing.sectionHeaderInsets,
      const EdgeInsets.fromLTRB(0, 16, 0, 8),
    );
    expect(find.text('管理'), findsOneWidget);
  });

  testWidgets('360dp 宽下长 trailing 最多占 72% 且贴右缘，标题不被挤压', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const summary = '洛杉矶 · America/Los_Angeles';
    // 页面左右各 20dp，分组标题水平内边距为 0：内容宽 360-40 = 320dp；
    // trailing 上限 72% = 230.4dp，减去 4dp 间隙与 18dp ⓘ 是文本可用宽度。
    const contentWidth = 320.0;
    const summaryAllowance = contentWidth * 0.72 - PactaSpacing.xs - 18;

    Widget build(Widget trailing) => MaterialApp(
      theme: pactaTheme(Brightness.light),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: PactaSectionHeader(title: '显示时区', trailing: trailing),
        ),
      ),
    );

    await tester.pumpWidget(
      build(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                summary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: PactaSpacing.xs),
            const Icon(Icons.info_outline, size: 18),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    final headerRight = tester.getRect(find.byType(PactaSectionHeader)).right;
    // 关键回归：trailing 整体贴右缘；旧实现停在 50% 分界处，距右缘还差一截。
    expect(
      tester.getRect(find.byIcon(Icons.info_outline)).right,
      moreOrLessEquals(headerRight, epsilon: 0.01),
      reason: 'trailing 必须贴齐标题内容区右缘',
    );
    // 长 trailing 拿到 72% 上限内的全部宽度，而不是与标题五五分。
    expect(
      tester.getRect(find.text(summary)).width,
      moreOrLessEquals(summaryAllowance, epsilon: 0.5),
      reason:
          '旧实现只给 (312-8)/2-22 = 130dp，'
          '新实现给满 72% 上限内的 $summaryAllowance dp',
    );
    // 标题不吃亏：仍有足够宽度单行容纳，且与 trailing 不重叠。
    final title = tester.renderObject<RenderParagraph>(find.text('显示时区'));
    expect(title.didExceedMaxLines, isFalse);
    expect(
      title.getMaxIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(title.size.width),
      reason: '标题拿到超过自身固有宽度的空间，不被长 trailing 挤压',
    );
    expect(
      tester.getRect(find.text('显示时区')).right,
      lessThanOrEqualTo(tester.getRect(find.text(summary)).left),
    );
    expect(tester.takeException(), isNull);

    // 极端长 trailing 仍被 72% 上限收敛，剩下的宽度全部留给标题。
    const longTrailing = '很长很长的尾部入口很长很长的尾部入口很长很长的尾部入口';
    await tester.pumpWidget(
      build(
        const Text(
          longTrailing,
          key: ValueKey('long-trailing'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('long-trailing'))).width,
      lessThanOrEqualTo(contentWidth * 0.72 + 0.01),
      reason: 'trailing 最多占 72% 宽',
    );
    final squeezed = tester.renderObject<RenderParagraph>(find.text('显示时区'));
    expect(
      squeezed.getMaxIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(squeezed.size.width),
      reason: '72% 上限之外的宽度仍然留给标题',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('PactaGroupedList 用 M3 分段卡片替代 1dp 分隔线', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: PactaGroupedList(
            children: [
              const ListTile(title: Text('A')),
              SwitchListTile(
                title: const Text('B'),
                value: true,
                onChanged: (_) {},
              ),
              const ListTile(title: Text('C')),
            ],
          ),
        ),
      ),
    );
    // 组内不再有任何分隔线：相邻段靠透明间隙分开，不靠 1dp 细线切割。
    expect(find.byType(Divider), findsNothing);

    final segmentFinder = find.descendant(
      of: find.byType(PactaGroupedList),
      matching: find.byType(Material),
    );
    final segments = tester.widgetList<Material>(segmentFinder).toList();
    expect(segments, hasLength(3), reason: '每一行各自成段');
    for (final material in segments) {
      expect(material.color, PactaSurfaces.light.card);
      expect(material.clipBehavior, Clip.antiAlias);
      expect(material.shape, isA<RoundedRectangleBorder>());
    }
    final radii = [
      for (final material in segments)
        (material.shape! as RoundedRectangleBorder).borderRadius,
    ];
    // 首段只圆顶、段间收敛到 4dp 内圆角、末段只圆底。
    expect(
      radii[0],
      BorderRadius.vertical(
        top: const Radius.circular(PactaSpacing.cardRadius),
        bottom: const Radius.circular(4),
      ),
    );
    expect(radii[1], BorderRadius.circular(4));
    expect(
      radii[2],
      BorderRadius.vertical(
        top: const Radius.circular(4),
        bottom: const Radius.circular(PactaSpacing.cardRadius),
      ),
    );

    // 段间是 2dp 的透明缝：页底色从缝里透出，不是缩进细线或白色直角块。
    final rects = [
      for (var index = 0; index < segments.length; index++)
        tester.getRect(segmentFinder.at(index)),
    ];
    for (var index = 1; index < rects.length; index++) {
      expect(
        rects[index].top - rects[index - 1].bottom,
        moreOrLessEquals(2, epsilon: 0.01),
        reason: '第 $index 段与上一段之间应为 2dp 透明间隙',
      );
    }
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('C'), findsOneWidget);
  });

  testWidgets('高亮段描边跟随该段圆角轮廓', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: PactaGroupedList(
            highlightedIndex: 1,
            children: const [
              ListTile(title: Text('第一段')),
              ListTile(title: Text('高亮段')),
              ListTile(title: Text('第三段')),
            ],
          ),
        ),
      ),
    );
    final primary = pactaTheme(Brightness.light).colorScheme.primary;
    final segments = tester
        .widgetList<Material>(
          find.descendant(
            of: find.byType(PactaGroupedList),
            matching: find.byType(Material),
          ),
        )
        .toList();
    expect(segments, hasLength(3));
    for (var index = 0; index < segments.length; index++) {
      final shape = segments[index].shape! as RoundedRectangleBorder;
      if (index == 1) {
        expect(shape.side.color, primary);
        expect(shape.side.width, 2);
        expect(shape.borderRadius, BorderRadius.circular(4));
      } else {
        expect(shape.side, BorderSide.none);
      }
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.dark),
        home: const Scaffold(
          body: PactaGroupedList(
            highlightedIndex: 0,
            children: [ListTile(title: Text('唯一高亮段'))],
          ),
        ),
      ),
    );
    final single = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(PactaGroupedList),
            matching: find.byType(Material),
          )
          .first,
    );
    final singleShape = single.shape! as RoundedRectangleBorder;
    expect(singleShape.side.width, 2);
    expect(
      singleShape.borderRadius,
      BorderRadius.circular(PactaSpacing.cardRadius),
    );
  });

  testWidgets('空 children 直接返回 SizedBox.shrink，不读取表面令牌', (tester) async {
    // 裸 MaterialApp 没有 PactaSurfaces：空分组必须先返回，不触发断言。
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: PactaGroupedList(children: [])),
      ),
    );
    expect(find.byType(PactaGroupedList), findsOneWidget);
    expect(tester.getSize(find.byType(PactaGroupedList)), Size.zero);
    expect(find.byType(SizedBox), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PactaGroupedList 支持自定义内圆角与段间隙', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: PactaGroupedList(
            innerBorderRadius: 6,
            itemGap: 4,
            children: const [
              ListTile(title: Text('第一段')),
              ListTile(title: Text('第二段')),
            ],
          ),
        ),
      ),
    );
    final segmentFinder = find.descendant(
      of: find.byType(PactaGroupedList),
      matching: find.byType(Material),
    );
    final segments = tester.widgetList<Material>(segmentFinder).toList();
    expect(segments, hasLength(2));
    expect(
      (segments.first.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.vertical(
        top: const Radius.circular(PactaSpacing.cardRadius),
        bottom: const Radius.circular(6),
      ),
    );
    expect(
      (segments.last.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.vertical(
        top: const Radius.circular(6),
        bottom: const Radius.circular(PactaSpacing.cardRadius),
      ),
    );
    final first = tester.getRect(segmentFinder.at(0));
    final second = tester.getRect(segmentFinder.at(1));
    expect(second.top - first.bottom, moreOrLessEquals(4, epsilon: 0.01));
    expect(find.byType(Divider), findsNothing);
  });

  testWidgets('PactaGroupedList 支持自定义底色与圆角', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.dark),
        home: Scaffold(
          body: PactaGroupedList(
            backgroundColor: const Color(0xff112233),
            borderRadius: 8,
            children: const [ListTile(title: Text('唯一行'))],
          ),
        ),
      ),
    );
    final material = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(PactaGroupedList),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(material.color, const Color(0xff112233));
    final shape = material.shape! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(8));
    expect(find.byType(Divider), findsNothing);
  });

  testWidgets('PactaStatusBadge 五种语气在亮暗主题都达到 4.5:1', (tester) async {
    for (final brightness in Brightness.values) {
      for (final tone in PactaStatusBadgeTone.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: pactaTheme(brightness),
            home: Scaffold(
              body: Center(
                child: PactaStatusBadge(
                  key: ValueKey(tone),
                  label: tone.name,
                  icon: Icons.check,
                  tone: tone,
                ),
              ),
            ),
          ),
        );
        final container = tester.widget<Container>(
          find.descendant(
            of: find.byKey(ValueKey(tone)),
            matching: find.byType(Container),
          ),
        );
        final decoration = container.decoration! as BoxDecoration;
        final background = decoration.color!;
        expect(decoration.borderRadius, BorderRadius.circular(999));
        final label = tester.widget<Text>(find.text(tone.name));
        final foreground = label.style!.color!;
        expect(
          _contrast(background, foreground),
          greaterThanOrEqualTo(4.5),
          reason: '${brightness.name} ${tone.name} 前景对比度',
        );
        expect(find.byIcon(Icons.check), findsOneWidget);
        // 胶囊内图标是全站最小档 14dp；旧的 13dp 散值不得回流。
        expect(
          tester.widget<Icon>(find.byIcon(Icons.check)).size,
          PactaIconSizes.micro,
        );
        expect(PactaIconSizes.micro, 14);
      }
    }
  });

  testWidgets('PactaSettingsTile 整行可点、状态胶囊与箭头同排且 Key 不重复', (tester) async {
    var taps = 0;
    const tileKey = ValueKey('settings-tile');
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: PactaGroupedList(
            children: [
              PactaSettingsTile(
                tileKey: tileKey,
                leadingIcon: Icons.person_outline,
                title: '资料',
                subtitle: '昵称与头像',
                statusBadge: const PactaStatusBadge(
                  label: '已同步',
                  tone: PactaStatusBadgeTone.success,
                ),
                onTap: () => taps++,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.byKey(tileKey), findsOneWidget);
    expect(find.byType(PactaSettingsTile), findsOneWidget);
    expect(find.text('资料'), findsOneWidget);
    expect(find.text('昵称与头像'), findsOneWidget);
    expect(find.text('已同步'), findsOneWidget);
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    // 左侧图标 24dp、右侧箭头 20dp，都从主题层取档位。
    expect(
      tester.widget<Icon>(find.byIcon(Icons.person_outline)).size,
      PactaIconSizes.md,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.chevron_right)).size,
      PactaIconSizes.compact,
    );
    expect(PactaIconSizes.md, 24);
    expect(PactaIconSizes.compact, 20);
    expect(
      tester.getSize(find.byKey(tileKey)).height,
      greaterThanOrEqualTo(48),
    );
    await tester.tap(find.byKey(tileKey));
    expect(taps, 1);
  });

  testWidgets('PactaSettingsTile 禁用时不触发 onTap，隐藏箭头时只留值文本', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: Column(
            children: [
              PactaSettingsTile(
                tileKey: const ValueKey('disabled-tile'),
                title: '禁用项',
                onTap: () => taps++,
                enabled: false,
                showChevron: false,
              ),
              const PactaSettingsTile(
                tileKey: ValueKey('value-tile'),
                title: '时区',
                trailing: Text('Asia/Shanghai'),
                showChevron: false,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('disabled-tile')));
    expect(taps, 0);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    expect(find.text('Asia/Shanghai'), findsOneWidget);
  });
}

double _contrast(Color a, Color b) {
  final luminanceA = a.computeLuminance();
  final luminanceB = b.computeLuminance();
  final lighter = luminanceA > luminanceB ? luminanceA : luminanceB;
  final darker = luminanceA > luminanceB ? luminanceB : luminanceA;
  return (lighter + 0.05) / (darker + 0.05);
}
