import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';

/// T06：应用内整批删除国策失败记录。
///
/// 删除只清理失败历史本身：该批 `local_national_focus_failures` 行、热力图
/// 失败标记与冻结快照一起消失；只被这一批引用的软删除卡片随之解除硬删除
/// 锁。已结算的连续天数、成功日与点亮状态绝不回滚，且此能力不进入 MCP。
void main() {
  late PactaDatabase database;
  late LocalNationalFocusRepository repository;

  var now = DateTime.utc(2026, 9, 25, 19, 59);

  setUp(() {
    now = DateTime.utc(2026, 9, 25, 19, 59);
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalNationalFocusRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  Future<NationalFocusCard> placedCard(String name) async {
    final card = await repository.createCard(
      NationalFocusCardDraft(name: name, triggerCondition: name, action: '行动'),
    );
    await repository.placeCard(cardId: card.id, parentId: null);
    return card;
  }

  /// 让一批已点亮的卡跨过两次检查点：第一次结算转入待今日确认，第二次
  /// 结算产生同一批「未完成今日确认」失败记录。
  Future<String> failCards(List<NationalFocusCard> cards) async {
    for (final card in cards) {
      await repository.lightCard(card.id);
    }
    now = now.add(const Duration(days: 1));
    await repository.settleDueCheckpoints();
    now = now.add(const Duration(days: 1));
    await repository.settleDueCheckpoints();
    final failures = await repository.getFailures();
    final batchIds = {
      for (final card in cards)
        failures.firstWhere((failure) => failure.cardId == card.id).batchId,
    };
    expect(batchIds, hasLength(1), reason: '同一检查点的漏确认共用一批');
    return batchIds.single;
  }

  String cardFacts(NationalFocusCard card) =>
      '${card.id}|${card.state}|${card.successfulDays}|'
      '${card.currentConsecutiveDays}|${card.bestConsecutiveDays}|'
      '${card.maintenanceCycleStarted}';

  test('删除整批只移除该批失败行，其它批次与卡片结算事实原样保留', () async {
    final firstBatchCards = [
      await placedCard('第一棵根'),
      await placedCard('第二棵根'),
    ];
    final firstBatchId = await failCards(firstBatchCards);
    final otherBatchCard = await placedCard('另一棵根');
    final otherBatchId = await failCards([otherBatchCard]);
    expect(await repository.getFailures(), hasLength(3));

    final before = <String, String>{
      for (final card in [...firstBatchCards, otherBatchCard])
        card.id: cardFacts(await repository.getCard(card.id)),
    };

    await repository.deleteFailureBatch(batchId: firstBatchId);

    final remaining = await repository.getFailures();
    expect(remaining, hasLength(1));
    expect(remaining.single.batchId, otherBatchId);
    expect(remaining.single.cardId, otherBatchCard.id);
    expect(findFailure(firstBatchId, remaining), isFalse);

    // 删除失败历史不回滚任何已结算事实：连续、成功日、点亮/熄灭状态不变。
    for (final entry in before.entries) {
      expect(cardFacts(await repository.getCard(entry.key)), entry.value);
    }
    expect((await repository.getTreeCards()).map((card) => card.id).toSet(), {
      for (final card in [...firstBatchCards, otherBatchCard]) card.id,
    });
  });

  test('只被该批冻结快照引用的软删除卡片解除硬删除锁并彻底移除', () async {
    final parent = await placedCard('父节点');
    final child = await placedCard('子节点');
    await repository.placeCard(cardId: child.id, parentId: parent.id);
    final failingBatchId = await failCards([parent, child]);

    // 历史引用让删除只能软删除：两张卡都移入卡片库后再删除。
    await repository.moveCardToLibrary(child.id);
    await repository.moveCardToLibrary(parent.id);
    expect(
      await repository.deleteCard(child.id),
      NationalFocusCardDeletion.softDeleted,
    );
    expect(
      await repository.deleteCard(parent.id),
      NationalFocusCardDeletion.softDeleted,
    );
    expect(await repository.getDeletedCards(), hasLength(2));

    final otherCard = await placedCard('另一批的卡');
    final otherBatchId = await failCards([otherCard]);

    await repository.deleteFailureBatch(batchId: failingBatchId);

    // 硬删除锁已释放：两张卡的行彻底消失，不再停留在已删除列表。
    expect(await repository.getDeletedCards(), isEmpty);
    await expectLater(
      repository.getCard(parent.id),
      throwsA(isA<StateError>()),
    );
    await expectLater(repository.getCard(child.id), throwsA(isA<StateError>()));
    // 其它批次与卡片不受牵连。
    expect((await repository.getFailures()).single.batchId, otherBatchId);
    expect(
      (await repository.getCard(otherCard.id)).state,
      NationalFocusCardState.extinguished,
    );
  });

  test('仍被其它批次引用的软删除卡片保持已删除，直到该批也删除', () async {
    final first = await placedCard('共享卡');
    final second = await placedCard('独占卡');
    final firstBatchId = await failCards([first, second]);
    final firstFailure = (await repository.getFailures()).firstWhere(
      (failure) => failure.cardId == first.id,
    );

    // 另一批历史也引用同一张卡：直接落一行同快照的失败记录。
    await database
        .into(database.localNationalFocusFailures)
        .insert(
          LocalNationalFocusFailuresCompanion.insert(
            userId: 'user-a',
            id: 'manual-other-failure',
            batchId: 'manual-other-batch',
            cardId: first.id,
            checkpointAt: DateTime.utc(2026, 10, 1, 4),
            cause: firstFailure.cause.storageValue,
            treeSnapshot: _snapshotJsonFromFailure(firstFailure),
            sharedExplanation: const Value(null),
          ),
        );

    await repository.moveCardToLibrary(first.id);
    expect(
      await repository.deleteCard(first.id),
      NationalFocusCardDeletion.softDeleted,
    );

    await repository.deleteFailureBatch(batchId: firstBatchId);

    // 仍被其它批次引用：保留在已删除列表，等待后续批次处理。
    expect((await repository.getDeletedCards()).map((card) => card.id), [
      first.id,
    ]);

    await repository.deleteFailureBatch(batchId: 'manual-other-batch');
    expect(await repository.getDeletedCards(), isEmpty);
  });

  test('未知批次报可读错误且不动任何已有记录', () async {
    final card = await placedCard('保留卡');
    await failCards([card]);
    final failuresBefore = await repository.getFailures();

    await expectLater(
      repository.deleteFailureBatch(batchId: 'missing-batch'),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          '找不到这组国策失败记录。',
        ),
      ),
    );
    expect(await repository.getFailures(), hasLength(failuresBefore.length));
    expect(await repository.getDeletedCards(), isEmpty);
  });
}

String _snapshotJsonFromFailure(NationalFocusFailure failure) {
  // 冻结快照以 v5 结构存储；这里只需要卡片 id 引用，按最小结构还原。
  final ids = failure.treeSnapshot.map((card) => card.id).toList();
  return '{"cards":[${ids.map((id) => '{"id":"$id"}').join(',')}],"groups":[]}';
}

bool findFailure(String batchId, List<NationalFocusFailure> failures) =>
    failures.any((failure) => failure.batchId == batchId);
