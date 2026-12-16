import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_expressive_loading_indicator.dart';
import 'package:pacta/src/ui/pacta_refresh_shortcuts.dart';

Finder get overlay => find.byKey(const ValueKey('pacta-refresh-overlay'));

void main() {
  Future<void> pumpContainer(
    WidgetTester tester, {
    double contentHeight = 2000,
    Future<void> Function()? onRefresh,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: PactaRefreshableScrollView(
            listKey: const ValueKey('refresh-list'),
            onRefresh: onRefresh ?? () async {},
            children: [Container(height: contentHeight)],
          ),
        ),
      ),
    );
  }

  ListView listOf(WidgetTester tester) =>
      tester.widget<ListView>(find.byKey(const ValueKey('refresh-list')));

  bool indicatorVisible() =>
      find.byType(PactaExpressiveLoadingIndicator).evaluate().isNotEmpty;

  testWidgets('顶部下拉锁定列表，反向回拉先收回指示器再交还滚页', (tester) async {
    var refreshCalls = 0;
    await pumpContainer(tester, onRefresh: () async => refreshCalls++);
    final controller = listOf(tester).controller!;

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('refresh-list'))),
    );
    for (var i = 0; i < 16; i++) {
      await gesture.moveBy(const Offset(0, 5));
      await tester.pump();
    }
    expect(controller.offset, 0, reason: '下拉只累积指示器');
    expect(indicatorVisible(), isTrue);

    // 反向回拉恰好 80：指示器完全收回，列表仍在顶部。
    for (var i = 0; i < 16; i++) {
      await gesture.moveBy(const Offset(0, -5));
      await tester.pump();
      expect(controller.offset, 0, reason: '指示器收回前不滚页');
    }
    expect(indicatorVisible(), isFalse, reason: '指示器归零后消失');

    // 同一次手势继续上滑，页面才开始滚动。
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    expect(controller.offset, greaterThan(0), reason: '归零后剩余位移交给列表');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(refreshCalls, 0, reason: '回拉到阈值以下松手不触发刷新');
  });

  testWidgets('下拉超过阈值松手进入居中刷新态，完成后恢复', (tester) async {
    final gate = Completer<void>();
    var refreshCalls = 0;
    await pumpContainer(
      tester,
      onRefresh: () {
        refreshCalls++;
        return gate.future;
      },
    );
    final controller = listOf(tester).controller!;

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('refresh-list'))),
    );
    for (var i = 0; i < 16; i++) {
      await gesture.moveBy(const Offset(0, 5));
      await tester.pump();
    }
    expect(controller.offset, 0);
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    expect(refreshCalls, 1);
    expect(overlay, findsOneWidget);
    expect(indicatorVisible(), isTrue, reason: '居中刷新动画可见');

    gate.complete();
    await tester.pumpAndSettle();
    expect(overlay, findsNothing);
    expect(indicatorVisible(), isFalse);
  });

  testWidgets('内容不足一屏也能下拉刷新', (tester) async {
    final gate = Completer<void>();
    await pumpContainer(
      tester,
      contentHeight: 80,
      onRefresh: () => gate.future,
    );
    final controller = listOf(tester).controller!;
    expect(controller.position.maxScrollExtent, 0);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('refresh-list'))),
    );
    for (var i = 0; i < 16; i++) {
      await gesture.moveBy(const Offset(0, 5));
      await tester.pump();
    }
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(overlay, findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(overlay, findsNothing);
  });

  testWidgets('键盘刷新期间列表保持挂载并保留滚动位置', (tester) async {
    final gate = Completer<void>();
    await pumpContainer(tester, onRefresh: () => gate.future);
    await tester.pumpAndSettle();
    final controller = listOf(tester).controller!;

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('refresh-list'))),
    );
    await gesture.moveBy(const Offset(0, -200));
    await gesture.up();
    await tester.pumpAndSettle();
    final scrollOffset = controller.offset;
    expect(scrollOffset, greaterThan(0));

    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(overlay, findsOneWidget);
    expect(controller.offset, scrollOffset, reason: '刷新态覆盖正文但不重置滚动位置');

    gate.complete();
    await tester.pumpAndSettle();
    expect(controller.offset, scrollOffset);
  });

  testWidgets('F5 与 Ctrl+R 显示同一刷新态', (tester) async {
    var calls = 0;
    var gate = Completer<void>();
    await pumpContainer(
      tester,
      onRefresh: () {
        calls++;
        return gate.future;
      },
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(calls, 1);
    expect(overlay, findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(overlay, findsNothing);

    gate = Completer<void>();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(calls, 2);
    expect(overlay, findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(overlay, findsNothing);
  });
}
