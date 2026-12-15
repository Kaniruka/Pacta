import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 国策树工具入口的稳定键：桌面工具坞直接渲染，移动端收在「更多」菜单里。
const nationalFocusMoreMenuKey = ValueKey('national-focus-more-menu');
const nationalFocusViewToggleKey = ValueKey('national-focus-view-toggle');
const nationalFocusFitKey = ValueKey('national-focus-dock-fit');
const nationalFocusFailuresKey = ValueKey('national-focus-failures-entry');
const nationalFocusImmersiveKey = ValueKey('national-focus-immersive-toggle');
const nationalFocusLibraryKey = ValueKey('national-focus-library-entry');
const nationalFocusCreateMenuKey = ValueKey('national-focus-create-menu');

bool nationalFocusUsesMobileDock(WidgetTester tester) =>
    find.byKey(nationalFocusMoreMenuKey).evaluate().isNotEmpty;

Future<void> _settle(
  WidgetTester tester,
  Future<void> Function()? settle,
) async {
  if (settle != null) {
    await settle();
  } else {
    await tester.pumpAndSettle();
  }
}

Future<void> openNationalFocusMoreMenu(
  WidgetTester tester, {
  Future<void> Function()? settle,
}) async {
  await tester.tap(find.byKey(nationalFocusMoreMenuKey));
  await _settle(tester, settle);
}

Future<void> closeNationalFocusMoreMenu(
  WidgetTester tester, {
  Future<void> Function()? settle,
}) async {
  await tester.tap(find.byKey(nationalFocusMoreMenuKey));
  await _settle(tester, settle);
}

/// 触发一个工具入口：桌面直接点按钮，移动端先展开「更多」菜单再点同名菜单项。
Future<void> tapNationalFocusTool(
  WidgetTester tester,
  Key key, {
  Future<void> Function()? settle,
}) async {
  var target = find.byKey(key);
  if (target.evaluate().isEmpty) {
    await openNationalFocusMoreMenu(tester, settle: settle);
    target = find.byKey(key);
  }
  await tester.tap(target);
  await _settle(tester, settle);
}

Future<bool> isNationalFocusDetailed(
  WidgetTester tester, {
  Future<void> Function()? settle,
}) async {
  if (!nationalFocusUsesMobileDock(tester)) {
    return find.byTooltip('切到简洁视图').evaluate().isNotEmpty;
  }
  await openNationalFocusMoreMenu(tester, settle: settle);
  final selected = find
      .descendant(
        of: find.byKey(nationalFocusViewToggleKey),
        matching: find.byIcon(Icons.check),
      )
      .evaluate()
      .isNotEmpty;
  await closeNationalFocusMoreMenu(tester, settle: settle);
  return !selected;
}

Future<void> selectNationalFocusDetailed(
  WidgetTester tester, {
  Future<void> Function()? settle,
}) async {
  if (await isNationalFocusDetailed(tester, settle: settle)) return;
  await tapNationalFocusTool(
    tester,
    nationalFocusViewToggleKey,
    settle: settle,
  );
}
