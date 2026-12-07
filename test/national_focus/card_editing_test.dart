import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

import '../support/plan_navigation.dart';
import '../support/test_database.dart';

void main() {
  for (final inTree in [false, true]) {
    testWidgets('${inTree ? "树节点" : "卡片库"}详情编辑三字段并以国策规则保存', (tester) async {
      final database = openTestDatabase();
      final repository = LocalNationalFocusRepository(
        database: database,
        userId: 'card-edit-fixture',
        cloudSyncEnabled: false,
        now: () => DateTime.utc(2026, 10, 8, 8),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await repository.dispose();
        await database.close();
      });
      final card = await repository.createCard(
        const NationalFocusCardDraft(
          name: '阅读',
          triggerCondition: '饭后',
          action: '读十页',
        ),
      );
      if (inTree) {
        await repository.placeCard(cardId: card.id, parentId: null);
        await repository.lightCard(card.id);
      }
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: inTree
              ? Scaffold(body: NationalFocusTreePage(repository: repository))
              : NationalFocusCardLibraryPage(repository: repository),
        ),
      );
      await tester.pumpAndSettle();
      if (inTree) {
        await tester.tap(
          find.byKey(ValueKey('national-focus-node-${card.id}')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('查看详情'));
      } else {
        // 整卡是详情入口：点标题、规则或留白都进同一个阅读页。
        await tester.tap(find.text('阅读'));
      }
      await tester.pumpAndSettle();
      expect(find.text('国策卡详情'), findsOneWidget);
      // Current card information uses the three-field vocabulary and no
      // longer surfaces the legacy trigger condition or scope.
      expect(find.text('触发条件'), findsNothing);
      expect(find.text('适用范围'), findsNothing);
      expect(find.text('行动'), findsNothing);
      expect(find.text('国策规则'), findsOneWidget);
      expect(find.text('读十页'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('national-focus-detail-edit')),
      );
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), '每日阅读');
      await tester.enterText(fields.at(1), '读二十页');
      await tester.tap(find.text('例外与判例'));
      await tester.pumpAndSettle();
      final exceptionField = find.byType(TextFormField).at(2);
      await tester.ensureVisible(exceptionField);
      await tester.enterText(exceptionField, '出差除外');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      final updated = await repository.getCard(card.id);
      expect(updated.name, '每日阅读');
      expect(updated.triggerCondition, isEmpty);
      expect(updated.action, '读二十页');
      expect(updated.scope, isNull);
      expect(updated.exceptionNotes, '出差除外');
      expect(updated.isInTree, inTree);
      expect(
        updated.state,
        inTree
            ? NationalFocusCardState.lit
            : NationalFocusCardState.extinguished,
      );
      expect(updated.strengtheningLevels, isEmpty);
      expect(updated.effectiveAction, '读二十页');
      expect(updated.iconKey, isNull);
      expect(updated.exceptionNotes, '出差除外');
      expect(find.text('每日阅读'), findsOneWidget);
      expect(find.text('例外与判例'), findsOneWidget);
      await tester.tap(find.text('例外与判例'));
      await tester.pumpAndSettle();
      expect(find.text('出差除外'), findsOneWidget);
      expect(find.text('触发条件'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('新建国策卡只填写名称、国策规则与例外', (tester) async {
    final database = openTestDatabase();
    final repository = LocalNationalFocusRepository(
      database: database,
      userId: 'card-create-fixture',
      cloudSyncEnabled: false,
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await repository.dispose();
      await database.close();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: NationalFocusCardLibraryPage(repository: repository),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('national-focus-library-create')),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), '阅读');
    await tester.enterText(fields.at(1), '读十页');
    await tester.tap(find.text('例外与判例'));
    await tester.pumpAndSettle();
    final exceptionField = find.byType(TextFormField).at(2);
    await tester.ensureVisible(exceptionField);
    await tester.enterText(exceptionField, '出差除外');
    await tester.tap(find.text('保存到卡片库'));
    await tester.pumpAndSettle();
    final created = (await repository.getLibraryCards()).single;
    expect(created.triggerCondition, isEmpty);
    expect(created.scope, isNull);
    expect(created.action, '读十页');
    expect(created.exceptionNotes, '出差除外');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('国策卡详情只保留编辑卡片改名入口', (tester) async {
    final database = openTestDatabase();
    final repository = LocalNationalFocusRepository(
      database: database,
      userId: 'card-rename-entry',
      cloudSyncEnabled: false,
      now: () => DateTime.utc(2026, 11, 13, 10),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
      await repository.dispose();
      await database.close();
    });
    await repository.createCard(
      const NationalFocusCardDraft(
        name: '先写第一步',
        triggerCondition: '坐到书桌前',
        action: '写下第一步',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: NationalFocusCardLibraryPage(repository: repository),
      ),
    );
    await tester.pumpAndSettle();

    // 整卡是详情入口：点标题、规则或留白都进同一个阅读页。
    await tester.tap(find.text('先写第一步'));
    await tester.pumpAndSettle();
    expect(find.text('国策卡详情'), findsOneWidget);

    // 编辑入口只剩顶栏一颗：页内不再有底部孤立按钮。
    final editEntry = find.byKey(const ValueKey('national-focus-detail-edit'));
    expect(editEntry, findsOneWidget);
    expect(find.text('编辑'), findsOneWidget);
    expect(find.text('编辑卡片'), findsNothing);
    expect(find.byTooltip('卡片操作'), findsNothing);
    expect(find.text('修改名称'), findsNothing);

    await tester.tap(editEntry);
    await tester.pumpAndSettle();
    final nameField = find.ancestor(
      of: find.text('卡片名称'),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(nameField, '改过的名字');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('国策卡详情'), findsOneWidget);
    expect(find.text('改过的名字'), findsWidgets);
    final renamed = (await repository.getLibraryCards()).single;
    expect(renamed.name, '改过的名字');
    expect(renamed.effectiveAction, '写下第一步');
    expect(tester.takeException(), isNull);
  });

  testWidgets('国策卡详情可进入强化管理并在返回后刷新要求', (tester) async {
    useTestView(tester, const Size(1000, 1200));
    final database = openTestDatabase();
    final repository = LocalNationalFocusRepository(
      database: database,
      userId: 'card-detail-strengthening',
      cloudSyncEnabled: false,
      now: () => DateTime.utc(2026, 11, 13, 10),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
      await repository.dispose();
      await database.close();
    });
    final card = await repository.createCard(
      const NationalFocusCardDraft(
        name: '先写第一步',
        triggerCondition: '坐到书桌前',
        action: '写下第一步',
      ),
    );
    await repository.saveStrengtheningLevel(
      cardId: card.id,
      draft: const NationalFocusStrengtheningLevelDraft(
        triggerCondition: '起床后坐到书桌前',
        action: '写下第一步并读一遍',
      ),
    );
    await repository.selectStrengtheningLevel(cardId: card.id, levelNumber: 1);

    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: NationalFocusCardLibraryPage(repository: repository),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('卡片操作'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('查看详情'));
    await tester.pumpAndSettle();

    // 规则卡用语义胶囊标注当前使用档位，不再把档位拼进标题句子里。
    expect(find.text('强化等级 1'), findsOneWidget);
    // Strengthening management is entered from the card editor only.
    expect(find.text('强化要求'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('national-focus-detail-edit')));
    await tester.pumpAndSettle();
    final entry = find.text('强化要求');
    expect(entry, findsOneWidget);
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('国策强化要求'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('national-focus-strengthening-level-1')),
        matching: find.text('正在使用'),
      ),
      findsOneWidget,
    );
    expect(find.text('生效版本记录'), findsNothing);

    final reset = find.descendant(
      of: find.byKey(const ValueKey('national-focus-strengthening-level-base')),
      matching: find.text('选择'),
    );
    await tester.ensureVisible(reset);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(
          const ValueKey('national-focus-strengthening-level-base'),
        ),
        matching: find.text('正在使用'),
      ),
      findsOneWidget,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('编辑国策卡'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('国策卡详情'), findsOneWidget);
    expect(find.text('国策规则'), findsOneWidget);
    expect(find.text('强化等级 1'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
