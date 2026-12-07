import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/profile/account_time_zone.dart';
import 'package:pacta/src/profile/profile_time_zone_page.dart';

void main() {
  testWidgets('渲染 4 个大区与全部 17 个预设城市，并高亮初始选中时区', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ProfileTimeZonePage(initialTimeZoneId: 'Asia/Tokyo'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('显示时区'), findsOneWidget);
    expect(find.textContaining('夏令时规则换算'), findsOneWidget);
    expect(find.text('其他时区'), findsNothing);

    final scrollable = find.byType(Scrollable).first;
    for (final header in const ['亚太', '澳新', '欧洲与 UTC', '北美']) {
      await tester.scrollUntilVisible(
        find.text(header),
        200,
        scrollable: scrollable,
      );
      expect(find.text(header), findsOneWidget);
    }

    for (final city in AccountTimeZones.cities) {
      final chipFinder = find.byKey(
        ValueKey('profile-timezone-chip-${city.timeZoneId}'),
      );
      await tester.scrollUntilVisible(chipFinder, 200, scrollable: scrollable);
      // 向上或向下确保可见。
      expect(chipFinder, findsOneWidget, reason: '缺少预设城市 ${city.timeZoneId}');
      final chip = tester.widget<ChoiceChip>(chipFinder);
      expect(chip.tooltip, city.timeZoneId);
      expect(chip.selected, city.timeZoneId == 'Asia/Tokyo');
    }
  });

  testWidgets('切换城市即时更新选中态与 04:00 结算对照行（含跨时区/夏令时偏移换算）', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ProfileTimeZonePage(initialTimeZoneId: 'Asia/Shanghai'),
      ),
    );
    await tester.pumpAndSettle();

    String readComparisonText() {
      final comparisonRow = find.byKey(
        const ValueKey('profile-timezone-checkpoint-comparison'),
      );
      final textWidget = tester.widget<Text>(
        find.descendant(of: comparisonRow, matching: find.byType(Text)),
      );
      return textWidget.data!;
    }

    final shanghaiComparison = readComparisonText();
    expect(
      shanghaiComparison,
      AccountTimeZones.formatCheckpointComparison(
        accountTimeZoneId: 'Asia/Shanghai',
        referenceUtc: DateTime.now().toUtc(),
      ),
    );

    final nyChipFinder = find.byKey(
      const ValueKey('profile-timezone-chip-America/New_York'),
    );
    await tester.scrollUntilVisible(
      nyChipFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(nyChipFinder);
    await tester.pumpAndSettle();

    expect(tester.widget<ChoiceChip>(nyChipFinder).selected, isTrue);

    // 滚回顶部查看结算对照行是否随新城市刷新。
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('profile-timezone-chip-Asia/Shanghai')),
          )
          .selected,
      isFalse,
    );

    final nyComparison = readComparisonText();
    expect(
      nyComparison,
      AccountTimeZones.formatCheckpointComparison(
        accountTimeZoneId: 'America/New_York',
        referenceUtc: DateTime.now().toUtc(),
      ),
    );
    // 无论测试机本身处于东八区还是 UTC，上海与纽约两者不可能同时与本机偏移相同，
    // 因此至少其一会展示本机设备时间换算提示。
    expect(
      shanghaiComparison.contains('当前设备时间') || nyComparison.contains('当前设备时间'),
      isTrue,
    );
    expect(nyComparison, isNot(shanghaiComparison));
  });

  testWidgets('不在预设名单的合法 IANA 时区展示在「其他时区」，非法时区不渲染占位胶囊', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ProfileTimeZonePage(initialTimeZoneId: 'Asia/Dhaka'),
      ),
    );
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).first;
    final offListChip = find.byKey(
      const ValueKey('profile-timezone-chip-Asia/Dhaka'),
    );
    await tester.scrollUntilVisible(offListChip, 200, scrollable: scrollable);

    expect(find.text('其他时区'), findsOneWidget);
    expect(find.text('当前时区'), findsOneWidget);
    final chip = tester.widget<ChoiceChip>(offListChip);
    expect(chip.selected, isTrue);
    expect(chip.tooltip, 'Asia/Dhaka');

    // 改选预设城市后，「其他时区」分组自动收起。
    await tester.drag(find.byType(ListView), const Offset(0, 800));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('profile-timezone-chip-Asia/Shanghai')),
    );
    await tester.pumpAndSettle();
    expect(find.text('其他时区'), findsNothing);

    // 未知/非法 IANA 时区：页面不崩溃且不展示「其他时区」。
    await tester.pumpWidget(
      const MaterialApp(
        home: ProfileTimeZonePage(
          key: ValueKey('unknown-zone'),
          initialTimeZoneId: 'Mars/Olympus',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('其他时区'), findsNothing);
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('profile-timezone-chip-Asia/Shanghai')),
          )
          .selected,
      isFalse,
    );
  });

  testWidgets('showProfileTimeZonePage 返回时带回当前选择，未选且初值为 null 时返回 null', (
    tester,
  ) async {
    String? initialZone;
    String? returnedZone = 'sentinel';

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  returnedZone = await showProfileTimeZonePage(
                    context,
                    initialTimeZoneId: initialZone,
                  );
                },
                child: const Text('选择时区'),
              ),
            ),
          ),
        ),
      ),
    );

    // 场景 1：初值为 null，未点选任何城市直接返回 -> 返回 null。
    await tester.tap(find.text('选择时区'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(returnedZone, isNull);

    // 场景 2：初值为 Asia/Shanghai，改选欧洲伦敦后返回 -> 返回 Europe/London。
    initialZone = 'Asia/Shanghai';
    await tester.tap(find.text('选择时区'));
    await tester.pumpAndSettle();
    final londonChip = find.byKey(
      const ValueKey('profile-timezone-chip-Europe/London'),
    );
    await tester.scrollUntilVisible(
      londonChip,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(londonChip);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(returnedZone, 'Europe/London');

    // 场景 3：初值为 Asia/Tokyo，不改选直接返回 -> 保持返回 Asia/Tokyo。
    initialZone = 'Asia/Tokyo';
    await tester.tap(find.text('选择时区'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(returnedZone, 'Asia/Tokyo');
  });

  testWidgets('窄屏 2 列与宽屏 3 列响应式排布，且 profileTimeZoneSummary 文案正确', (
    tester,
  ) async {
    // 窄屏（400dp < 520dp）：亚太组每行 2 列，北京与香港同行、新加坡换行。
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: ProfileTimeZonePage(initialTimeZoneId: null)),
    );
    await tester.pumpAndSettle();

    final beijingNarrow = tester.getTopLeft(
      find.byKey(const ValueKey('profile-timezone-chip-Asia/Shanghai')),
    );
    final hkNarrow = tester.getTopLeft(
      find.byKey(const ValueKey('profile-timezone-chip-Asia/Hong_Kong')),
    );
    final sgNarrow = tester.getTopLeft(
      find.byKey(const ValueKey('profile-timezone-chip-Asia/Singapore')),
    );
    expect(beijingNarrow.dy, closeTo(hkNarrow.dy, 0.5));
    expect(sgNarrow.dy, greaterThan(beijingNarrow.dy));

    // 宽屏（640dp >= 520dp）：亚太组每行 3 列，北京/香港/新加坡同行、东京换行。
    tester.view.physicalSize = const Size(640, 800);
    await tester.pumpAndSettle();

    final beijingWide = tester.getTopLeft(
      find.byKey(const ValueKey('profile-timezone-chip-Asia/Shanghai')),
    );
    final hkWide = tester.getTopLeft(
      find.byKey(const ValueKey('profile-timezone-chip-Asia/Hong_Kong')),
    );
    final sgWide = tester.getTopLeft(
      find.byKey(const ValueKey('profile-timezone-chip-Asia/Singapore')),
    );
    final tokyoWide = tester.getTopLeft(
      find.byKey(const ValueKey('profile-timezone-chip-Asia/Tokyo')),
    );
    expect(beijingWide.dy, closeTo(hkWide.dy, 0.5));
    expect(beijingWide.dy, closeTo(sgWide.dy, 0.5));
    expect(tokyoWide.dy, greaterThan(beijingWide.dy));

    expect(profileTimeZoneSummary(null), '未设置');
    expect(profileTimeZoneSummary('Asia/Shanghai'), '北京（Asia/Shanghai）');
    expect(profileTimeZoneSummary('Asia/Dhaka'), 'Asia/Dhaka');
  });
}
