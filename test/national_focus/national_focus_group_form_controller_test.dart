import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_group_dialogs.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

/// R8：国策组升级表单在 showDialog 前创建的 TextEditingController 必须随
/// 对话框释放；旧实现把它建在对话框外，关闭后永远泄漏。
void main() {
  late PactaDatabase database;
  late LocalNationalFocusRepository repository;

  setUp(() {
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalNationalFocusRepository(
      database: database,
      userId: 'controller-leak-user',
      now: () => DateTime.utc(2026, 11, 20, 10),
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  testWidgets('反复开关升级对话框不报错也不泄漏控制器', (tester) async {
    final card = await repository.createCard(
      const NationalFocusCardDraft(name: '深读卡片', action: '阅读 30 分钟'),
    );
    await repository.placeCard(cardId: card.id, parentId: null);

    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () =>
                    showNationalFocusUpgradeToGroupDialog(context, card: card),
                child: const Text('升级为国策组'),
              ),
            ),
          ),
        ),
      ),
    );

    for (var round = 0; round < 3; round++) {
      await tester.tap(find.text('升级为国策组'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('national-focus-upgrade-group-name')),
        findsOneWidget,
      );
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('national-focus-upgrade-group-name')),
        findsNothing,
      );
      expect(tester.takeException(), isNull, reason: '第 ${round + 1} 轮关闭后');
    }
  });
}
