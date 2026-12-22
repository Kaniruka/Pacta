import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_hold_action_reorder.dart';

void main() {
  test('PactaScrollBehavior 把鼠标、触控笔与触控板列为拖动设备', () {
    const behavior = PactaScrollBehavior();
    expect(behavior.dragDevices, contains(PointerDeviceKind.touch));
    expect(behavior.dragDevices, contains(PointerDeviceKind.mouse));
    expect(behavior.dragDevices, contains(PointerDeviceKind.stylus));
    expect(behavior.dragDevices, contains(PointerDeviceKind.invertedStylus));
    expect(behavior.dragDevices, contains(PointerDeviceKind.trackpad));
  });

  testWidgets('桌面端鼠标左键按住可拖动列表滚动', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const PactaScrollBehavior(),
        home: ListView(
          controller: controller,
          children: [
            for (var index = 0; index < 40; index++)
              SizedBox(height: 48, child: Text('row $index')),
          ],
        ),
      ),
    );
    expect(controller.offset, 0);
    await tester.drag(
      find.byType(ListView),
      const Offset(0, -320),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(0));
  });

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('${kind.name} 长按原地不动打开操作面板', (tester) async {
      final menuCalls = <int>[];
      await tester.pumpWidget(_Harness(onMenu: menuCalls.add));
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('A')),
        kind: kind,
        buttons: kPrimaryButton,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(menuCalls, [0]);
      expect(find.text('操作 A'), findsOneWidget);
      expect(find.text('删除'), findsOneWidget);
    });
  }

  testWidgets('长按原地抬手弹出操作面板时，拖拽代理同帧消失不残留', (tester) async {
    final menuCalls = <int>[];
    await tester.pumpWidget(_Harness(onMenu: menuCalls.add));
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('A')),
      kind: PointerDeviceKind.touch,
      buttons: kPrimaryButton,
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.byKey(const ValueKey('pacta-hold-reorder-proxy-highlight')),
      findsOneWidget,
      reason: '延迟拖拽识别器在按住满时长后已启动代理',
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('pacta-hold-reorder-proxy-highlight')),
      findsOneWidget,
    );

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(menuCalls, [0]);
    expect(find.text('操作 A'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('pacta-hold-reorder-proxy-highlight')),
      findsNothing,
      reason: '菜单打开后不得再残留拖拽代理或 250ms 回落动画',
    );
    expect(
      find.byKey(const ValueKey('pacta-hold-reorder-proxy-surface')),
      findsNothing,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('pacta-hold-reorder-proxy-highlight')),
      findsNothing,
    );
  });

  testWidgets('长按后拖动超过 8dp 触发排序且不弹操作菜单', (tester) async {
    final menuCalls = <int>[];
    final reorders = <(int, int)>[];
    await tester.pumpWidget(
      _Harness(onMenu: menuCalls.add, onReorder: reorders.add),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('A')),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 400));
    for (var step = 0; step < 4; step++) {
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(reorders, isNotEmpty);
    expect(menuCalls, isEmpty);
    expect(find.text('操作 A'), findsNothing);
  });

  testWidgets('三项列表向下拖动：onReorder 给出 post-removal 下标', (tester) async {
    final menuCalls = <int>[];
    final reorders = <(int, int)>[];
    await tester.pumpWidget(
      _Harness(
        initialItems: const ['A', 'B', 'C'],
        onMenu: menuCalls.add,
        onReorder: reorders.add,
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('A')),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 400));
    // 约两行（120dp）：A 越过 C。旧 onReorder 会给出 (0, 3)，这里必须是
    // 已扣除移除项的 (0, 2)，上层才能直接 removeAt/insert。
    for (var step = 0; step < 6; step++) {
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(reorders.last, (0, 2));
    expect(find.text('order=B,C,A'), findsOneWidget);
    expect(menuCalls, isEmpty);
  });

  testWidgets('三项列表向上拖动：onReorder 给出 post-removal 下标', (tester) async {
    final menuCalls = <int>[];
    final reorders = <(int, int)>[];
    await tester.pumpWidget(
      _Harness(
        initialItems: const ['A', 'B', 'C'],
        onMenu: menuCalls.add,
        onReorder: reorders.add,
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('C')),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 400));
    // 向上越过 A：oldIndex 2 先移除，再插入到 0。
    for (var step = 0; step < 6; step++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(reorders.last, (2, 0));
    expect(find.text('order=C,A,B'), findsOneWidget);
    expect(menuCalls, isEmpty);
  });

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('${kind.name} 嵌套列表：按住内层任务只弹内层菜单', (tester) async {
      final menuCalls = <String>[];
      await tester.pumpWidget(_NestedHarness(onMenu: menuCalls.add));
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('任务 A')),
        kind: kind,
        buttons: kPrimaryButton,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(menuCalls, ['inner-0']);
      expect(find.text('内层菜单0'), findsOneWidget);
      expect(find.text('外层菜单'), findsNothing);
    });
  }

  testWidgets('嵌套列表：按住外层标题只弹外层菜单', (tester) async {
    final menuCalls = <String>[];
    await tester.pumpWidget(_NestedHarness(onMenu: menuCalls.add));
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('外层标题')),
      kind: PointerDeviceKind.touch,
      buttons: kPrimaryButton,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(menuCalls, ['outer']);
    expect(find.text('外层菜单'), findsOneWidget);
    expect(find.textContaining('内层菜单'), findsNothing);
  });

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('${kind.name} 单项列表短按抬起只触发子组件 onTap', (tester) async {
      final menuCalls = <int>[];
      final taps = <String>[];
      await tester.pumpWidget(
        _SingleItemHarness(onMenu: menuCalls.add, onTap: () => taps.add('tap')),
      );
      await tester.tap(find.text('单行'), kind: kind, buttons: kPrimaryButton);
      await tester.pumpAndSettle();
      expect(taps, ['tap']);
      expect(menuCalls, isEmpty);
      expect(find.text('单行菜单'), findsNothing);
    });

    testWidgets('${kind.name} 单项列表长按只回调菜单时不触发子组件 onTap', (tester) async {
      final menuCalls = <int>[];
      final taps = <String>[];
      await tester.pumpWidget(
        _SingleItemHarness(
          onMenu: menuCalls.add,
          onTap: () => taps.add('tap'),
          openSheet: false,
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('单行')),
        kind: kind,
        buttons: kPrimaryButton,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(menuCalls, [0]);
      expect(taps, isEmpty);
    });

    testWidgets('${kind.name} 单项列表长按 400ms 抬起只弹菜单且不触发 onTap', (tester) async {
      final menuCalls = <int>[];
      final taps = <String>[];
      await tester.pumpWidget(
        _SingleItemHarness(onMenu: menuCalls.add, onTap: () => taps.add('tap')),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('单行')),
        kind: kind,
        buttons: kPrimaryButton,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(menuCalls, [0]);
      expect(taps, isEmpty);
      expect(find.text('单行菜单'), findsOneWidget);
      expect(find.text('编辑任务'), findsOneWidget);
    });

    testWidgets('${kind.name} 嵌套列表内层单项长按抬手只弹内层菜单', (tester) async {
      final menuCalls = <String>[];
      final taps = <String>[];
      await tester.pumpWidget(
        _NestedSingleHarness(
          onMenu: menuCalls.add,
          onInnerTap: () => taps.add('tap'),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('唯一任务')),
        kind: kind,
        buttons: kPrimaryButton,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(menuCalls, ['inner-0']);
      expect(taps, isEmpty);
      expect(find.text('内层单项菜单'), findsOneWidget);
      expect(find.text('外层菜单'), findsNothing);
    });
  }

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('${kind.name} 外层禁用监听器：内层按住 150ms 卸载后不误弹外层菜单', (tester) async {
      final menuCalls = <String>[];
      final taps = <String>[];
      final harnessKey = GlobalKey<_UnmountDuringHoldHarnessState>();
      await tester.pumpWidget(
        _UnmountDuringHoldHarness(
          key: harnessKey,
          onMenu: menuCalls.add,
          onInnerTap: () => taps.add('tap'),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('任务 X')),
        kind: kind,
        buttons: kPrimaryButton,
      );
      await tester.pump(const Duration(milliseconds: 150));
      // 模拟 stream 重建：按住期间内层子树整体卸载。
      harnessKey.currentState!.removeInner();
      await tester.pump();
      expect(find.text('任务 X'), findsNothing);
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(menuCalls, isEmpty);
      expect(taps, isEmpty);
      expect(find.text('外层菜单'), findsNothing);
      expect(find.text('内层单项菜单'), findsNothing);
    });
  }

  testWidgets('itemSpacing：拖拽代理透明外包，高亮描边只包卡片本体', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: PactaHoldReorderList(
            itemCount: 3,
            itemSpacing: 12,
            proxyBorderRadius: 24,
            onReorder: (_, _) {},
            itemBuilder: (context, index) => SizedBox(
              key: ValueKey('spacing-item-$index'),
              height: 96,
              child: Card(child: Center(child: Text('卡片 $index'))),
            ),
          ),
        ),
      ),
    );
    final firstItem = find.byKey(const ValueKey('spacing-item-0'));
    final secondItem = find.byKey(const ValueKey('spacing-item-1'));
    expect(tester.getSize(firstItem).height, 96);
    expect(find.byType(Card), findsNWidgets(3));

    final gesture = await tester.startGesture(
      tester.getCenter(secondItem),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 100));

    final surface = find.byKey(
      const ValueKey('pacta-hold-reorder-proxy-surface'),
    );
    expect(surface, findsOneWidget);
    // 外层 Material 完全透明：itemSpacing 区域没有白底、没有直角阴影块。
    expect(tester.widget<Material>(surface).type, MaterialType.transparency);
    expect(tester.getSize(surface).height, 108);

    final highlight = find.byKey(
      const ValueKey('pacta-hold-reorder-proxy-highlight'),
    );
    expect(highlight, findsOneWidget);
    final highlightMaterial = tester.widget<Material>(highlight);
    expect(highlightMaterial.color, Colors.transparent);
    expect(highlightMaterial.elevation, greaterThan(0));
    final shape = highlightMaterial.shape! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(24));
    expect(shape.side.width, 1.5);
    expect(shape.side.color.a, greaterThan(0));
    // 高亮与卡片本体等大，并整体下移 itemSpacing：间距不在边框内。
    expect(tester.getSize(highlight).height, 96);
    expect(tester.getTopLeft(highlight).dy - tester.getTopLeft(surface).dy, 12);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(surface, findsNothing);
    expect(highlight, findsNothing);
  });

  testWidgets('拖拽代理复用卡片 State：折叠态不丢失', (tester) async {
    _CollapsibleCardState.created = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: PactaHoldReorderList(
            itemCount: 2,
            itemSpacing: 8,
            onReorder: (_, _) {},
            itemBuilder: (context, index) => index == 0
                ? const _CollapsibleCard()
                : const SizedBox(
                    key: ValueKey('second-item'),
                    height: 80,
                    child: Center(child: Text('第二项')),
                  ),
          ),
        ),
      ),
    );
    expect(find.text('展开'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('collapsible-toggle')));
    await tester.pump();
    expect(find.text('已收起'), findsOneWidget);
    expect(find.text('展开'), findsNothing);
    expect(_CollapsibleCardState.created, 1);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('已收起')),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveBy(const Offset(0, 12));
    await tester.pump(const Duration(milliseconds: 100));
    // 代理仍复用同一个元素，内部折叠状态不会被重置成默认展开。
    expect(_CollapsibleCardState.created, 1);
    expect(find.text('已收起'), findsOneWidget);
    expect(find.text('展开'), findsNothing);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_CollapsibleCardState.created, 1);
    expect(find.text('已收起'), findsOneWidget);
  });

  testWidgets('配置实底代理：外层仍透明，内层 12dp 实底随动画抬升', (tester) async {
    const base = Color(0xffffffff);
    const lift = Color(0xffe3eaf5);
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: PactaHoldReorderList(
            itemCount: 2,
            proxyBorderRadius: 12,
            proxyBaseColor: base,
            proxyBackgroundColor: lift,
            onReorder: (_, _) {},
            itemBuilder: (context, index) => SizedBox(
              key: ValueKey('opaque-item-$index'),
              height: 64,
              child: ListTile(title: Text('任务 $index')),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('opaque-item-0'))),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 120));

    final surface = find.byKey(
      const ValueKey('pacta-hold-reorder-proxy-surface'),
    );
    expect(surface, findsOneWidget);
    expect(tester.widget<Material>(surface).type, MaterialType.transparency);

    final highlightFinder = find.byKey(
      const ValueKey('pacta-hold-reorder-proxy-highlight'),
    );
    expect(highlightFinder, findsOneWidget);
    final highlight = tester.widget<Material>(highlightFinder);
    final shape = highlight.shape! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(12));
    expect(highlight.elevation, greaterThan(0));
    // 抬起过程中的任何一帧都必须是不透明实底，否则阴影会从透明区域透出来。
    expect(
      highlight.color!.a,
      greaterThanOrEqualTo(0.999),
      reason: '拖拽代理内层必须铺满不透明底色',
    );
    expect(highlight.color, isNot(base), reason: '动画已抬升到浮起色调');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(surface, findsNothing);
    expect(highlightFinder, findsNothing);
  });

  testWidgets('动画 0.0 / 0.5 / 1.0：代理实底始终不透明且为 12dp 圆角', (tester) async {
    const base = Color(0xffffffff);
    const lift = Color(0xffe3eaf5);
    final list = PactaHoldReorderList(
      itemCount: 1,
      proxyBorderRadius: 12,
      proxyBaseColor: base,
      proxyBackgroundColor: lift,
      onReorder: (_, _) {},
      itemBuilder: (context, index) =>
          const SizedBox(key: ValueKey('matrix-item'), height: 64),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(body: list),
      ),
    );

    final decorator = tester
        .widget<ReorderableListView>(find.byType(ReorderableListView))
        .proxyDecorator!;
    Widget proxyAt(double t) => decorator(
      PactaHoldReorderListener(
        index: 0,
        child: const SizedBox(height: 64, width: 320),
      ),
      0,
      AlwaysStoppedAnimation<double>(t),
    );

    // 外层必须始终是透明 Material：实底只能由内层承担。
    final surface = (proxyAt(0.5) as InheritedWidget).child as Material;
    expect(surface.type, MaterialType.transparency);
    expect(surface.key, const ValueKey('pacta-hold-reorder-proxy-surface'));

    for (final t in <double>[0, 0.5, 1]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(
            body: Align(alignment: Alignment.topLeft, child: proxyAt(t)),
          ),
        ),
      );
      await tester.pump();
      final highlight = tester.widget<Material>(
        find.byKey(const ValueKey('pacta-hold-reorder-proxy-highlight')),
      );
      final shape = highlight.shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(12), reason: 't=$t');
      expect(
        highlight.color!.a,
        greaterThanOrEqualTo(0.999),
        reason: 't=$t 必须是不透明实底，不能出现透明穿透',
      );
      if (t == 0) {
        expect(highlight.color, base, reason: 't=0 就是卡片本色');
        expect(highlight.elevation, 0);
      }
      if (t == 1) expect(highlight.color, lift, reason: 't=1 抵达浮起色调');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('只配置 proxyBaseColor 时内层保持完全透明，兼容外层实底 Card', (tester) async {
    final list = PactaHoldReorderList(
      itemCount: 1,
      proxyBaseColor: const Color(0xffffffff),
      onReorder: (_, _) {},
      itemBuilder: (context, index) =>
          const SizedBox(key: ValueKey('base-only-item'), height: 64),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(body: list),
      ),
    );
    final decorator = tester
        .widget<ReorderableListView>(find.byType(ReorderableListView))
        .proxyDecorator!;
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: decorator(
              PactaHoldReorderListener(
                index: 0,
                child: const SizedBox(height: 64, width: 320),
              ),
              0,
              const AlwaysStoppedAnimation<double>(0.5),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final highlight = tester.widget<Material>(
      find.byKey(const ValueKey('pacta-hold-reorder-proxy-highlight')),
    );
    expect(highlight.color, Colors.transparent);
    expect(tester.takeException(), isNull);
  });

  testWidgets('嵌套列表：拖动外层条目只有外层一个高亮，内层任务行零高亮零阴影', (tester) async {
    await tester.pumpWidget(_NestedProxyHarness(pressedEvents: <bool>[]));
    final highlight = find.byKey(
      const ValueKey('pacta-hold-reorder-proxy-highlight'),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('外层 0')),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump(const Duration(milliseconds: 120));

    expect(highlight, findsOneWidget, reason: '只允许外层条目自己浮起一层高亮');
    final outer = tester.widget<Material>(highlight);
    final outerShape = outer.shape! as RoundedRectangleBorder;
    expect(outerShape.borderRadius, BorderRadius.circular(20));
    expect(
      tester.getSize(highlight),
      tester.getSize(find.byKey(const ValueKey('proxy-outer-0'))),
      reason: '高亮贴合外层条目本体',
    );
    // 整张卡片是一个浮起单元：内层任务行不得再各自包一层自己的高亮，
    // 否则外层高亮里会套着两条 60dp 的任务行高亮把卡片撕成多块。
    expect(
      find.descendant(of: highlight, matching: highlight),
      findsNothing,
      reason: '高亮不允许层层嵌套，内层任务行必须共享外层这一层',
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('proxy-inner-0-0'))).height,
      lessThan(tester.getSize(highlight).height),
      reason: '任务行只是外层条目的一部分，没有被单独浮起',
    );
    final innerFloats = [
      for (final element
          in find
              .descendant(
                of: find.byKey(const ValueKey('proxy-inner-list-0')),
                matching: find.byType(Material),
              )
              .evaluate())
        if ((element.widget as Material).elevation > 0) element.widget,
    ];
    expect(innerFloats, isEmpty, reason: '内层任务行不得出现透明 6dp 阴影穿透');
    expect(
      find.byKey(const ValueKey('pacta-hold-reorder-proxy-surface')),
      findsOneWidget,
    );

    await gesture.up();
    await tester.pumpAndSettle();
    expect(highlight, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('嵌套列表：拖动内层任务只浮起内层一行，外层条目零高亮', (tester) async {
    await tester.pumpWidget(_NestedProxyHarness(pressedEvents: <bool>[]));
    final highlight = find.byKey(
      const ValueKey('pacta-hold-reorder-proxy-highlight'),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('内层 0-0')),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump(const Duration(milliseconds: 120));

    expect(highlight, findsOneWidget);
    final inner = tester.widget<Material>(highlight);
    final innerShape = inner.shape! as RoundedRectangleBorder;
    expect(innerShape.borderRadius, BorderRadius.circular(12));
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('proxy-inner-0-0')),
        matching: highlight,
      ),
      findsOneWidget,
    );
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('proxy-outer-0')),
        matching: highlight,
      ),
      findsNothing,
      reason: '内层拖拽不得把外层条目一起浮起',
    );

    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('长按转入拖拽后不残留按压高亮', (tester) async {
    final pressed = <bool>[];
    await tester.pumpWidget(_NestedProxyHarness(pressedEvents: pressed));
    pressed.clear();

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('内层 0-0')),
      kind: PointerDeviceKind.touch,
    );
    // 按下 120ms：InkWell 的按压高亮已经出现。
    await tester.pump(const Duration(milliseconds: 120));
    expect(pressed, contains(true), reason: '按下阶段应当有按压反馈');
    // 350ms 长按转入拖拽：按压高亮必须被释放。
    await tester.pump(const Duration(milliseconds: 280));
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump(const Duration(milliseconds: 120));
    expect(pressed.last, isFalse, reason: '转入拖拽后不得残留按压高亮');
    expect(
      pressed.skipWhile((value) => !value).skip(1),
      isNot(contains(true)),
      reason: '转入拖拽之后不允许再次亮起按压高亮',
    );

    await gesture.up();
    await tester.pumpAndSettle();
    expect(pressed.last, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('操作面板高度不超过窗口比例上限，超长内容在弹层内滚动', (tester) async {
    // 受限视口 + 大量操作项：弹层总高不得超过可用高度比例上限，内容在
    // 内部滚动；操作项再多、字号再大也不会把弹层撑出窗口。
    tester.view.physicalSize = const Size(400, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPactaActionSheet(
                context,
                title: '长操作面板',
                actions: [
                  for (var index = 0; index < 24; index++)
                    PactaActionItem(
                      id: 'action-$index',
                      label: '动作 $index',
                      onTap: () {},
                    ),
                ],
              ),
              child: const Text('打开操作面板'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开操作面板'));
    await tester.pumpAndSettle();

    final sheet = find.byType(BottomSheet);
    expect(sheet, findsOneWidget);
    final media = MediaQuery.of(tester.element(find.byType(Scaffold)));
    final safeHeight =
        media.size.height - media.padding.top - media.padding.bottom;
    final bound = safeHeight * pactaActionSheetMaxHeightFactor;
    expect(tester.getSize(sheet).height, lessThanOrEqualTo(bound));

    final scrollView = find.descendant(
      of: sheet,
      matching: find.byType(SingleChildScrollView),
    );
    expect(scrollView, findsOneWidget);
    final scrollable = find.descendant(
      of: scrollView,
      matching: find.byType(Scrollable),
    );
    expect(scrollable, findsOneWidget);
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));

    // 滚动到底后最后一项可见、可点：内容确实在受限弹层内滚动而非溢出。
    // 拖动距离额外加 64dp：手势先消耗 touch slop，剩余位移才计入滚动。
    await tester.drag(scrollView, Offset(0, -position.maxScrollExtent - 64));
    await tester.pumpAndSettle();
    expect(position.pixels, position.maxScrollExtent);
    expect(
      find.byKey(const ValueKey('pacta-action-action-23')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

/// 外层套内层的双列表：用于锁定拖拽代理高亮的作用域隔离。
class _NestedProxyHarness extends StatelessWidget {
  const _NestedProxyHarness({required this.pressedEvents});

  /// 内层任务行的按压高亮变化，按时间顺序记录。
  final List<bool> pressedEvents;

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: pactaTheme(Brightness.light),
    home: Scaffold(
      body: PactaHoldReorderList(
        itemCount: 2,
        itemExtent: 220,
        onReorder: (_, _) {},
        onHoldMenu: (_) {},
        itemBuilder: (context, index) => SizedBox(
          key: ValueKey('proxy-outer-$index'),
          height: 220,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 60, child: Center(child: Text('外层 $index'))),
              Expanded(
                child: PactaHoldReorderList(
                  key: ValueKey('proxy-inner-list-$index'),
                  itemCount: 2,
                  itemExtent: 60,
                  proxyBorderRadius: 12,
                  onReorder: (_, _) {},
                  onHoldMenu: (_) {},
                  itemBuilder: (context, innerIndex) => SizedBox(
                    key: ValueKey('proxy-inner-$index-$innerIndex'),
                    height: 60,
                    child: InkWell(
                      onTap: () {},
                      onHighlightChanged: pressedEvents.add,
                      child: Center(child: Text('内层 $index-$innerIndex')),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 用于验证拖拽代理复用元素：静态计数只在真正创建 State 时递增。
class _CollapsibleCard extends StatefulWidget {
  const _CollapsibleCard();

  @override
  State<_CollapsibleCard> createState() => _CollapsibleCardState();
}

class _CollapsibleCardState extends State<_CollapsibleCard> {
  static int created = 0;

  var _expanded = true;

  @override
  void initState() {
    super.initState();
    created++;
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 88,
    child: Column(
      children: [
        Expanded(child: Center(child: Text(_expanded ? '展开' : '已收起'))),
        TextButton(
          key: const ValueKey('collapsible-toggle'),
          onPressed: () => setState(() => _expanded = !_expanded),
          child: const Text('切换'),
        ),
      ],
    ),
  );
}

class _Harness extends StatefulWidget {
  const _Harness({
    required this.onMenu,
    this.onReorder,
    this.initialItems = const ['A', 'B'],
  });

  final ValueChanged<int> onMenu;
  final ValueChanged<(int, int)>? onReorder;
  final List<String> initialItems;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late final List<String> _items = [...widget.initialItems];

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Column(
          children: [
            Text('order=${_items.join(',')}'),
            PactaHoldReorderList(
              itemCount: _items.length,
              itemExtent: 56,
              onHoldMenu: (index) {
                widget.onMenu(index);
                showPactaActionSheet(
                  context,
                  title: '操作 ${_items[index]}',
                  actions: [
                    PactaActionItem(id: 'edit', label: '编辑', onTap: () {}),
                    PactaActionItem(
                      id: 'delete',
                      label: '删除',
                      destructive: true,
                      onTap: () {},
                    ),
                  ],
                );
              },
              onReorder: (oldIndex, newIndex) {
                widget.onReorder?.call((oldIndex, newIndex));
                setState(() {
                  final moved = _items.removeAt(oldIndex);
                  _items.insert(newIndex, moved);
                });
              },
              itemBuilder: (context, index) => SizedBox(
                key: ValueKey(_items[index]),
                height: 56,
                child: Center(child: Text(_items[index])),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _NestedHarness extends StatelessWidget {
  const _NestedHarness({required this.onMenu});

  final ValueChanged<String> onMenu;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => PactaHoldReorderList(
          itemCount: 1,
          itemExtent: 180,
          onHoldMenu: (_) {
            onMenu('outer');
            showPactaActionSheet(
              context,
              title: '外层菜单',
              actions: [
                PactaActionItem(id: 'outer-edit', label: '编辑目标', onTap: () {}),
              ],
            );
          },
          onReorder: (_, _) {},
          itemBuilder: (context, index) => Column(
            key: const ValueKey('outer-item'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 56, child: Center(child: Text('外层标题'))),
              PactaHoldReorderList(
                key: const ValueKey('inner-list'),
                itemCount: 2,
                itemExtent: 56,
                onHoldMenu: (innerIndex) {
                  onMenu('inner-$innerIndex');
                  showPactaActionSheet(
                    context,
                    title: '内层菜单$innerIndex',
                    actions: [
                      PactaActionItem(
                        id: 'inner-edit-$innerIndex',
                        label: '编辑任务',
                        onTap: () {},
                      ),
                    ],
                  );
                },
                onReorder: (_, _) {},
                itemBuilder: (context, innerIndex) => SizedBox(
                  key: ValueKey('inner-$innerIndex'),
                  height: 56,
                  child: Center(child: Text(innerIndex == 0 ? '任务 A' : '任务 B')),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SingleItemHarness extends StatelessWidget {
  const _SingleItemHarness({
    required this.onMenu,
    required this.onTap,
    this.openSheet = true,
  });

  final ValueChanged<int> onMenu;
  final VoidCallback onTap;

  /// false 时不推入底部弹层，只记录回调：用于证明长按抬手后子组件点按
  /// 是被手势竞技场拒绝，而不是靠路由推入时的指针取消副作用。
  final bool openSheet;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => PactaHoldReorderList(
          itemCount: 1,
          itemExtent: 64,
          onHoldMenu: (index) {
            onMenu(index);
            if (!openSheet) return;
            showPactaActionSheet(
              context,
              title: '单行菜单',
              actions: [
                PactaActionItem(id: 'single-edit', label: '编辑任务', onTap: () {}),
              ],
            );
          },
          onReorder: (_, _) {},
          itemBuilder: (context, index) => SizedBox(
            key: const ValueKey('single-item'),
            height: 64,
            child: InkWell(
              key: const ValueKey('single-item-tap'),
              onTap: onTap,
              child: const Center(child: Text('单行')),
            ),
          ),
        ),
      ),
    ),
  );
}

class _NestedSingleHarness extends StatelessWidget {
  const _NestedSingleHarness({required this.onMenu, required this.onInnerTap});

  final ValueChanged<String> onMenu;
  final VoidCallback onInnerTap;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => PactaHoldReorderList(
          itemCount: 1,
          itemExtent: 180,
          onHoldMenu: (_) {
            onMenu('outer');
            showPactaActionSheet(
              context,
              title: '外层菜单',
              actions: [
                PactaActionItem(id: 'outer-edit', label: '编辑目标', onTap: () {}),
              ],
            );
          },
          onReorder: (_, _) {},
          itemBuilder: (context, index) => Column(
            key: const ValueKey('outer-single-item'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 56, child: Center(child: Text('外层标题'))),
              PactaHoldReorderList(
                key: const ValueKey('inner-single-list'),
                itemCount: 1,
                itemExtent: 56,
                onHoldMenu: (innerIndex) {
                  onMenu('inner-$innerIndex');
                  showPactaActionSheet(
                    context,
                    title: '内层单项菜单',
                    actions: [
                      PactaActionItem(
                        id: 'inner-single-edit',
                        label: '编辑任务',
                        onTap: () {},
                      ),
                    ],
                  );
                },
                onReorder: (_, _) {},
                itemBuilder: (context, innerIndex) => SizedBox(
                  key: const ValueKey('inner-single-task'),
                  height: 56,
                  child: InkWell(
                    key: const ValueKey('inner-single-tap'),
                    onTap: onInnerTap,
                    child: const Center(child: Text('唯一任务')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _UnmountDuringHoldHarness extends StatefulWidget {
  const _UnmountDuringHoldHarness({
    super.key,
    required this.onMenu,
    required this.onInnerTap,
  });

  final ValueChanged<String> onMenu;
  final VoidCallback onInnerTap;

  @override
  State<_UnmountDuringHoldHarness> createState() =>
      _UnmountDuringHoldHarnessState();
}

class _UnmountDuringHoldHarnessState extends State<_UnmountDuringHoldHarness> {
  var _showInner = true;

  /// 模拟 stream 重建：按住期间移除内层子树。
  void removeInner() => setState(() => _showInner = false);

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => PactaHoldReorderList(
          itemCount: 1,
          itemExtent: 180,
          onHoldMenu: (_) {
            widget.onMenu('outer');
            showPactaActionSheet(
              context,
              title: '外层菜单',
              actions: [
                PactaActionItem(id: 'outer-edit', label: '编辑目标', onTap: () {}),
              ],
            );
          },
          onReorder: (_, _) {},
          itemBuilder: (context, index) => Column(
            key: const ValueKey('unmount-outer-item'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 56, child: Center(child: Text('外层标题'))),
              if (_showInner)
                PactaHoldReorderList(
                  key: const ValueKey('unmount-inner-list'),
                  itemCount: 1,
                  itemExtent: 56,
                  onHoldMenu: (_) {
                    widget.onMenu('inner');
                    showPactaActionSheet(
                      context,
                      title: '内层单项菜单',
                      actions: [
                        PactaActionItem(
                          id: 'inner-edit',
                          label: '编辑任务',
                          onTap: () {},
                        ),
                      ],
                    );
                  },
                  onReorder: (_, _) {},
                  itemBuilder: (context, innerIndex) => SizedBox(
                    key: const ValueKey('unmount-inner-item'),
                    height: 56,
                    child: InkWell(
                      key: const ValueKey('unmount-inner-tap'),
                      onTap: widget.onInnerTap,
                      child: const Center(child: Text('任务 X')),
                    ),
                  ),
                )
              else
                const SizedBox(height: 56),
            ],
          ),
        ),
      ),
    ),
  );
}
