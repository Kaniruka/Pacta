import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

import '../support/button_visual_geometry.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
    testWidgets('${platform.name} 默认按钮紧邻排列：视觉 40dp、真实空白 8dp、48dp 命中盒相接', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        final theme = pactaTheme(Brightness.light);
        expect(theme.platform, platform);
        expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
        expect(theme.visualDensity, VisualDensity.standard);

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      key: const ValueKey('geometry-first'),
                      onPressed: () {},
                      child: const Text('第一项'),
                    ),
                    OutlinedButton(
                      key: const ValueKey('geometry-second'),
                      onPressed: () {},
                      child: const Text('第二项'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final first = find.byKey(const ValueKey('geometry-first'));
        final second = find.byKey(const ValueKey('geometry-second'));
        final firstVisualRect = buttonVisualRect(tester, first);
        final secondVisualRect = buttonVisualRect(tester, second);
        final firstTapRect = buttonTapTargetRect(tester, first);
        final secondTapRect = buttonTapTargetRect(tester, second);

        expectDefaultButtonGeometry(tester, first);
        expectDefaultButtonGeometry(tester, second);
        expect(
          secondVisualRect.top - firstVisualRect.bottom,
          moreOrLessEquals(PactaSpacing.verticalButtonGroupGap, epsilon: 0.01),
          reason: '不额外加 SizedBox 时，padded 内缩自然形成 8dp 真实空白',
        );
        expect(
          secondTapRect.top - firstTapRect.bottom,
          moreOrLessEquals(0, epsilon: 0.01),
          reason: '48dp 命中盒紧邻相接，不重叠',
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}
