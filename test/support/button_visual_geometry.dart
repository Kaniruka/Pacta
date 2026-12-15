import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const defaultButtonVisualHeight = 40.0;
const defaultButtonTapTargetHeight = 48.0;

/// padded 命中盒在视觉面上下各留出的透明内缩。
const defaultButtonTapTargetInset =
    (defaultButtonTapTargetHeight - defaultButtonVisualHeight) / 2;

/// 默认按钮在 48dp padded 命中盒内的 40dp 视觉面矩形。
Rect buttonVisualRect(WidgetTester tester, Finder button) {
  final material = find
      .descendant(of: button, matching: find.byType(Material))
      .first;
  return tester.getRect(material);
}

/// 按钮外层 48dp padded 命中盒矩形。
Rect buttonTapTargetRect(WidgetTester tester, Finder button) =>
    tester.getRect(button);

void expectDefaultButtonGeometry(
  WidgetTester tester,
  Finder button, {
  String? reason,
}) {
  expect(
    buttonVisualRect(tester, button).height,
    moreOrLessEquals(defaultButtonVisualHeight, epsilon: 0.01),
    reason: reason ?? '默认按钮视觉面应为 40dp',
  );
  expect(
    buttonTapTargetRect(tester, button).height,
    greaterThanOrEqualTo(defaultButtonTapTargetHeight),
    reason: reason ?? 'padded 命中盒应保持 48dp',
  );
}
