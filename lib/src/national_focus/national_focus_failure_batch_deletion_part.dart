part of 'national_focus_repository.dart';

/// 应用内整批删除国策失败历史（T06）；该能力不进入 MCP。
///
/// 只清理失败历史本身：该批失败行与冻结快照消失，热力图失败标记随之消失；
/// 只被这一批引用的软删除卡片解除硬删除锁并被彻底移除。已结算的连续天数、
/// 成功日与点亮状态绝不回滚。
Future<void> _deleteFailureBatch(
  LocalNationalFocusRepository repository, {
  required String batchId,
}) async {
  repository.writeGate?.requireWritesAllowed();
  final database = repository.database;
  final userId = repository.userId;
  await repository.settleDueCheckpoints();
  await repository.lifecycleAccess.requireActive();
  await database.transaction(() async {
    final batchRows =
        await (database.select(database.localNationalFocusFailures)
              ..where((failure) => failure.userId.equals(userId))
              ..where((failure) => failure.batchId.equals(batchId)))
            .get();
    if (batchRows.isEmpty) {
      throw StateError('找不到这组国策失败记录。');
    }
    // 这批冻结快照引用过的卡片：先收引用，再删行——删行后快照已无法回查。
    final referencedByDeletedBatch = <String>{
      for (final row in batchRows) row.cardId,
      for (final row in batchRows)
        ...decodeNationalFocusSnapshotCardIds(row.treeSnapshot),
    };
    await (database.delete(database.localNationalFocusFailures)
          ..where((failure) => failure.userId.equals(userId))
          ..where((failure) => failure.batchId.equals(batchId)))
        .go();

    // 剩余任一失败历史（记录或冻结快照）仍在引用同一张卡时，硬删除锁
    // 继续生效；否则这张软删除卡片已没有任何历史依赖，随批次一起移除。
    final remainingRows = await (database.select(
      database.localNationalFocusFailures,
    )..where((failure) => failure.userId.equals(userId))).get();
    final stillReferenced = <String>{
      for (final row in remainingRows) row.cardId,
      for (final row in remainingRows)
        ...decodeNationalFocusSnapshotCardIds(row.treeSnapshot),
    };
    final deletedCards =
        await (database.select(database.localNationalFocusCards)
              ..where((card) => card.userId.equals(userId))
              ..where((card) => card.deletedAt.isNotNull()))
            .get();
    for (final card in deletedCards) {
      if (!referencedByDeletedBatch.contains(card.id)) continue;
      if (stillReferenced.contains(card.id)) continue;
      await _purgeCardRows(repository, card.id);
    }
  });
  // 整批删除属于失败回顾写操作；与回顾/补充说明一样在事务提交后报告
  // 自动上传意图。
  repository._ctx.markUserChange();
}

/// 彻底移除一张卡片：先清空日程与重复规则上的链接，再删强化等级、编辑
/// 记录与卡片行。所有调用点都在事务内，避免本机快照留下悬空引用。
Future<void> _purgeCardRows(
  LocalNationalFocusRepository repository,
  String cardId,
) async {
  final database = repository.database;
  final userId = repository.userId;
  // 卡片行即将彻底消失：日程与重复规则上的链接必须在同一事务里清空，
  // 否则本机导出的快照会带着悬空引用，被校验（及服务端 PT426）整体
  // 拒绝，之后每次上传都无法成功。
  await detachSchedulesFromNationalFocusCard(
    database: database,
    userId: userId,
    cardId: cardId,
    nextTimestamp: repository._ctx.nextTimestamp,
  );
  await (database.delete(database.localNationalFocusStrengtheningLevels)..where(
        (level) => level.userId.equals(userId) & level.cardId.equals(cardId),
      ))
      .go();
  await (database.delete(database.localNationalFocusCardEdits)..where(
        (edit) => edit.userId.equals(userId) & edit.cardId.equals(cardId),
      ))
      .go();
  await (database.delete(database.localNationalFocusLightingLogs)
        ..where((log) => log.userId.equals(userId) & log.cardId.equals(cardId)))
      .go();
  await (database.delete(database.localNationalFocusCards)
        ..where((candidate) => candidate.userId.equals(userId))
        ..where((candidate) => candidate.id.equals(cardId)))
      .go();
}
