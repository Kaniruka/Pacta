import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/app/pacta_floating_nav_bar.dart';
import 'package:pacta/src/practice/practice_page.dart';

/// 一级目的地导航宿主：移动端悬浮胶囊，桌面端 NavigationRail。
Finder destinationHost() {
  final floating = find.byType(PactaFloatingNavBar);
  if (floating.evaluate().isNotEmpty) return floating;
  final bar = find.byType(NavigationBar);
  if (bar.evaluate().isNotEmpty) return bar;
  return find.byType(NavigationRail);
}

/// 切换到指定一级目的地：宽屏用 NavigationRail，窄屏用悬浮胶囊底栏。
Future<void> openDestination(WidgetTester tester, String label) async {
  // 践行内部的二级视图不在底栏里：先落到践行，再点内部分段。
  if (label == '国策树' || label == '专注链') {
    await openDestination(tester, '践行');
    final view = label == '国策树' ? PracticeView.tree : PracticeView.focus;
    await tester.tap(find.byKey(ValueKey('practice-switcher-${view.name}')));
    await tester.pumpAndSettle();
    return;
  }
  await tester.tap(
    find.descendant(of: destinationHost(), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

/// 打开计划目的地：宽屏用 NavigationRail，窄屏用悬浮胶囊底栏。
///
/// 07 之后目标/任务的完整管理只在计划页；数据只保留分析摘要。
Future<void> openPlan(WidgetTester tester) => openDestination(tester, '计划');

/// 打开数据目的地（原看板）。
Future<void> openData(WidgetTester tester) => openDestination(tester, '数据');

/// 打开践行目的地（国策树与专注链的外层）。
Future<void> openPractice(WidgetTester tester) => openDestination(tester, '践行');

/// 打开国策树视图（践行内）。
Future<void> openNationalFocus(WidgetTester tester) =>
    openDestination(tester, '国策树');

/// 打开我的目的地。
Future<void> openProfile(WidgetTester tester) => openDestination(tester, '我的');

/// 固定逻辑尺寸与像素比，测试结束时自动还原。
void useTestView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
