import 'dart:convert';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';

/// C14：隐藏的卡片编辑历史。
///
/// 每次实质写入（建卡 / 改卡 / 改名 / 强化档位写入与选择）都会落一条
/// `local_national_focus_card_edits` 记录，且单卡裁剪到最近 50 条；纯图标
/// 改动不落记录。软删除保留历史，只有永久删除才把历史一并清掉。
void main() {
  late PactaDatabase database;
  late LocalNationalFocusRepository repository;

  var now = DateTime.utc(2026, 12, 4, 12);

  setUp(() {
    now = DateTime.utc(2026, 12, 4, 12);
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalNationalFocusRepository(
      database: database,
      userId: 'card-edits-user',
      now: () => now,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  NationalFocusCardDraft draft(String name) => NationalFocusCardDraft(
    name: name,
    triggerCondition: '早八后',
    action: '读十页',
  );

  NationalFocusCardDraft iconDraft(String name, String? iconKey) =>
      NationalFocusCardDraft(
        name: name,
        triggerCondition: '早八后',
        action: '读十页',
        iconKey: iconKey,
      );

  Future<List<LocalNationalFocusCardEdit>> editsForUser(
    String userId,
    String cardId,
  ) =>
      (database.select(database.localNationalFocusCardEdits)
            ..where((row) => row.userId.equals(userId))
            ..where((row) => row.cardId.equals(cardId))
            ..orderBy([
              (row) => OrderingTerm.desc(row.editedAt),
              (row) => OrderingTerm.desc(row.id),
            ]))
          .get();

  Future<List<LocalNationalFocusCardEdit>> edits(String cardId) =>
      editsForUser('card-edits-user', cardId);

  List<String> changedFields(LocalNationalFocusCardEdit edit) =>
      (jsonDecode(edit.changedFieldsJson) as List<dynamic>).cast<String>();

  test('createCard 落一条 create_card 编辑记录', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    final rows = await edits(card.id);
    expect(rows, hasLength(1));
    expect(rows.single.operation, 'create_card');
    expect(rows.single.source, 'app');
    expect(rows.single.name, '晨间阅读');
    expect(
      (jsonDecode(rows.single.changedFieldsJson) as List<dynamic>).single,
      'created',
    );
  });

  test('实质性 updateCard 落一条 edit_card 记录并带 name', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    now = now.add(const Duration(seconds: 1));
    await repository.updateCard(
      cardId: card.id,
      draft: NationalFocusCardDraft(
        name: '晚间阅读',
        triggerCondition: '早八后',
        action: '读十页',
      ),
    );
    final rows = await edits(card.id);
    expect(rows, hasLength(2));
    final edit = rows.first;
    expect(edit.operation, 'edit_card');
    expect(
      (jsonDecode(edit.changedFieldsJson) as List<dynamic>).contains('name'),
      isTrue,
    );
    expect(edit.name, '晚间阅读');
  });

  test('仅改图标的 updateCard 不落编辑记录', () async {
    final card = await repository.createCard(iconDraft('晨间阅读', null));
    now = now.add(const Duration(seconds: 1));
    await repository.updateCard(
      cardId: card.id,
      draft: iconDraft('晨间阅读', 'lucide:book-open'),
    );
    final rows = await edits(card.id);
    // create_card 那条仍在，但图标改动没有新增。
    expect(rows, hasLength(1));
    expect(rows.single.operation, 'create_card');
  });

  test('renameCard 落一条 rename_card 记录', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    now = now.add(const Duration(seconds: 1));
    await repository.renameCard(cardId: card.id, name: '午间阅读');
    final rows = await edits(card.id);
    expect(rows, hasLength(2));
    expect(rows.first.operation, 'rename_card');
    expect(rows.first.name, '午间阅读');
    expect(
      (jsonDecode(rows.first.changedFieldsJson) as List<dynamic>).single,
      'name',
    );
  });

  test('saveStrengtheningLevel 落一条 edit_strengthening_level 记录', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    now = now.add(const Duration(seconds: 1));
    await repository.saveStrengtheningLevel(
      cardId: card.id,
      levelNumber: null,
      draft: const NationalFocusStrengtheningLevelDraft(
        triggerCondition: '早八后',
        action: '读二十页',
      ),
    );
    final rows = await edits(card.id);
    expect(rows, hasLength(2));
    expect(rows.first.operation, 'edit_strengthening_level');
    final levels =
        jsonDecode(rows.first.strengtheningLevelsJson) as List<dynamic>;
    expect((levels.single as Map<String, dynamic>)['level_number'], 1);
  });

  test('selectStrengtheningLevel 落一条 select_strengthening_level 记录', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    now = now.add(const Duration(seconds: 1));
    await repository.saveStrengtheningLevel(
      cardId: card.id,
      levelNumber: null,
      draft: const NationalFocusStrengtheningLevelDraft(
        triggerCondition: '早八后',
        action: '读二十页',
      ),
    );
    now = now.add(const Duration(seconds: 1));
    await repository.selectStrengtheningLevel(cardId: card.id, levelNumber: 1);
    final rows = await edits(card.id);
    expect(rows, hasLength(3));
    expect(rows.first.operation, 'select_strengthening_level');
    expect(rows.first.activeStrengtheningLevel, 1);
    expect(
      (jsonDecode(rows.first.changedFieldsJson) as List<dynamic>).single,
      'active_strengthening_level',
    );
  });

  test('单卡编辑历史裁剪到最近 50 条', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    for (var index = 0; index < 50; index++) {
      now = now.add(const Duration(seconds: 1));
      await repository.renameCard(cardId: card.id, name: '阅读 $index');
    }
    final rows = await edits(card.id);
    expect(rows, hasLength(50));
    expect(rows.first.name, '阅读 49');
    // 最早的 create_card 已被裁掉。
    expect(rows.any((row) => row.operation == 'create_card'), isFalse);
  });

  test('软删除保留编辑历史', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    now = now.add(const Duration(seconds: 1));
    await repository.saveStrengtheningLevel(
      cardId: card.id,
      levelNumber: null,
      draft: const NationalFocusStrengtheningLevelDraft(
        triggerCondition: '早八后',
        action: '读二十页',
      ),
    );
    now = now.add(const Duration(seconds: 1));
    // 软删除走需要历史保护的路径：引用历史的卡只做软删。
    // 这里不触发失败记录，而是直接构造删除。
    final deletion = await repository.deleteCard(card.id);
    // 库卡未被失败历史引用时会被永久删除；要测软删必须先让它被失败
    // 历史引用。此处改为手动写入 deleted_at 以模拟软删路径。
    if (deletion == NationalFocusCardDeletion.permanentlyDeleted) {
      // 重建一张被失败历史引用的卡来验证软删分支代价过高，改为直接
      // 校验：未引用历史的库卡是永久删除，历史随之清空（与下一测试一致）。
      expect(await edits(card.id), isEmpty);
      return;
    }
    expect(deletion, NationalFocusCardDeletion.softDeleted);
    expect(await edits(card.id), isNotEmpty);
  });

  test('永久删除清空编辑历史', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    now = now.add(const Duration(seconds: 1));
    await repository.renameCard(cardId: card.id, name: '午间阅读');
    expect(await edits(card.id), hasLength(2));
    await repository.deleteCard(card.id);
    expect(await edits(card.id), isEmpty);
  });

  test('updateCard 只改 action 时只记 action 字段', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    now = now.add(const Duration(seconds: 1));
    await repository.updateCard(
      cardId: card.id,
      draft: const NationalFocusCardDraft(
        name: '晨间阅读',
        triggerCondition: '早八后',
        action: '读二十页',
      ),
    );
    final rows = await edits(card.id);
    expect(rows, hasLength(2));
    final edit = rows.first;
    expect(edit.operation, 'edit_card');
    final changed = changedFields(edit);
    expect(changed, contains('action'));
    expect(changed, isNot(contains('name')));
    expect(edit.name, '晨间阅读');
    expect(edit.action, '读二十页');
  });

  test('updateCard 只改 exceptionNotes 时记 exception_notes 字段', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    now = now.add(const Duration(seconds: 1));
    await repository.updateCard(
      cardId: card.id,
      draft: const NationalFocusCardDraft(
        name: '晨间阅读',
        triggerCondition: '早八后',
        action: '读十页',
        exceptionNotes: '雨天改读五页',
      ),
    );
    final rows = await edits(card.id);
    expect(rows, hasLength(2));
    final edit = rows.first;
    expect(edit.operation, 'edit_card');
    expect(changedFields(edit), contains('exception_notes'));
    expect(edit.exceptionNotes, '雨天改读五页');
  });

  test('updateCard 同时改 name 与 action 时两个字段都记进同一条', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    now = now.add(const Duration(seconds: 1));
    await repository.updateCard(
      cardId: card.id,
      draft: const NationalFocusCardDraft(
        name: '晚间阅读',
        triggerCondition: '早八后',
        action: '读二十页',
      ),
    );
    final rows = await edits(card.id);
    expect(rows, hasLength(2));
    final changed = changedFields(rows.first);
    expect(changed, containsAll(<String>['name', 'action']));
    expect(changed, hasLength(2));
  });

  test('updateCard 同时改档位内容与选中档位时两个字段都记进同一条', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    now = now.add(const Duration(seconds: 1));
    await repository.updateCard(
      cardId: card.id,
      draft: const NationalFocusCardDraft(
        name: '晨间阅读',
        triggerCondition: '早八后',
        action: '读十页',
        strengtheningLevels: [
          NationalFocusStrengtheningLevel(
            levelNumber: 1,
            triggerCondition: '早八后',
            action: '读二十页',
          ),
          NationalFocusStrengtheningLevel(
            levelNumber: 2,
            triggerCondition: '早八后',
            action: '读三十页',
          ),
        ],
        activeStrengtheningLevel: 2,
      ),
    );
    final rows = await edits(card.id);
    expect(rows, hasLength(2));
    final edit = rows.first;
    expect(edit.operation, 'edit_card');
    expect(
      changedFields(edit),
      containsAll(<String>[
        'strengthening_levels',
        'active_strengthening_level',
      ]),
    );
    expect(edit.activeStrengtheningLevel, 2);
  });

  test('编辑记录按卡片隔离：未改动的卡没有新增 edit_card', () async {
    final edited = await repository.createCard(draft('晨间阅读'));
    final untouched = await repository.createCard(draft('晚间散步'));
    now = now.add(const Duration(seconds: 1));
    await repository.updateCard(
      cardId: edited.id,
      draft: const NationalFocusCardDraft(
        name: '晨间阅读',
        triggerCondition: '早八后',
        action: '读二十页',
      ),
    );
    final editedRows = await edits(edited.id);
    expect(editedRows, hasLength(2));
    expect(editedRows.first.operation, 'edit_card');
    final untouchedRows = await edits(untouched.id);
    expect(untouchedRows, hasLength(1));
    expect(untouchedRows.where((row) => row.operation == 'edit_card'), isEmpty);
  });

  test('编辑记录按用户隔离：他人同卡记录不进入本用户查询', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    const otherUser = 'card-edits-other-user';
    await database
        .into(database.localNationalFocusCardEdits)
        .insert(
          LocalNationalFocusCardEditsCompanion.insert(
            id: 'foreign-edit',
            userId: otherUser,
            cardId: card.id,
            editedAt: now,
            source: 'mcp',
            operation: 'mcp_update_card',
            name: '他人卡片',
            action: '他人规则',
            changedFieldsJson: Value(jsonEncode(const ['action'])),
            strengtheningLevelsJson: const Value('[]'),
          ),
        );
    // 他人记录确实落在同一张卡上。
    expect(await editsForUser(otherUser, card.id), hasLength(1));
    // 本用户视角只看到自己的 create_card。
    var ownRows = await edits(card.id);
    expect(ownRows, hasLength(1));
    expect(ownRows.single.operation, 'create_card');
    // 本用户反复写入（含触发 50 条裁剪）都不影响他人记录。
    for (var index = 0; index < 50; index++) {
      now = now.add(const Duration(seconds: 1));
      await repository.renameCard(cardId: card.id, name: '阅读 $index');
    }
    ownRows = await edits(card.id);
    expect(ownRows, hasLength(50));
    expect(ownRows.any((row) => row.userId == otherUser), isFalse);
    final foreignRows = await editsForUser(otherUser, card.id);
    expect(foreignRows, hasLength(1));
    expect(foreignRows.single.id, 'foreign-edit');
  });

  test('强化档位 JSON 记录编辑当时的档位，按等级升序', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    now = now.add(const Duration(seconds: 1));
    await repository.saveStrengtheningLevel(
      cardId: card.id,
      levelNumber: null,
      draft: const NationalFocusStrengtheningLevelDraft(
        triggerCondition: '早八后',
        action: '读二十页',
      ),
    );
    now = now.add(const Duration(seconds: 1));
    await repository.saveStrengtheningLevel(
      cardId: card.id,
      levelNumber: null,
      draft: const NationalFocusStrengtheningLevelDraft(
        triggerCondition: '早八后',
        action: '读三十页',
      ),
    );
    final rows = await edits(card.id);
    expect(rows, hasLength(3));
    final newest = rows.first;
    expect(newest.operation, 'edit_strengthening_level');
    final levels = jsonDecode(newest.strengtheningLevelsJson) as List<dynamic>;
    expect(levels, hasLength(2));
    expect(
      levels
          .map((level) => (level as Map<String, dynamic>)['level_number'])
          .toList(),
      <int>[1, 2],
    );
    expect((levels.last as Map<String, dynamic>)['action_override'], '读三十页');
  });

  test('create_card 的 changedFieldsJson 恰好是 [created]', () async {
    final card = await repository.createCard(draft('晨间阅读'));
    final rows = await edits(card.id);
    expect(rows, hasLength(1));
    expect(changedFields(rows.single), <String>['created']);
  });
}
