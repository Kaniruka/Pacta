import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 切换到指定一级目的地：宽屏用 NavigationRail，窄屏用 NavigationBar。
Future<void> openDestination(WidgetTester tester, String label) async {
  final bar = find.byType(NavigationBar);
  final host = bar.evaluate().isNotEmpty ? bar : find.byType(NavigationRail);
  await tester.tap(find.descendant(of: host, matching: find.text(label)));
  await tester.pumpAndSettle();
}

/// 打开计划目的地：宽屏用 NavigationRail，窄屏用 NavigationBar。
///
/// 07 之后目标/任务的完整管理只在计划页；看板只保留摘要。
Future<void> openPlan(WidgetTester tester) => openDestination(tester, '计划');

/// 回到看板目的地。
Future<void> openBoard(WidgetTester tester) => openDestination(tester, '看板');

/// 打开国策树目的地。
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
