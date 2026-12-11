import 'package:drift/drift.dart';

import '../tasks/task_database.dart';

/// 硬删除国策卡前解除日程与重复规则上的关联。
///
/// 软删除的卡仍保留「已删除的国策卡」链接，但硬删除后卡片行彻底不存在，
/// 悬空 id 会让本机导出快照过不了引用校验（服务端同样以 PT426 拒绝整份
/// 载荷），重试永远无法恢复。这里在删除事务内、用户范围内把两张日程表
/// 的关联清空，`updated_at` 按 `LocalScheduleRepository` 的写入约定推进：
/// 内容变化换一个本地写入序号，观察日程的流也据此重新推送。规则模板与
/// 实例都必须清，否则后续按范围懒展开的新实例还会继承悬空链接。
Future<void> detachSchedulesFromNationalFocusCard({
  required PactaDatabase database,
  required String userId,
  required String cardId,
  required DateTime Function([DateTime? previous]) nextTimestamp,
}) async {
  final scheduleRows =
      await (database.select(database.localSchedules)
            ..where((row) => row.userId.equals(userId))
            ..where((row) => row.nationalFocusCardId.equals(cardId)))
          .get();
  for (final row in scheduleRows) {
    await (database.update(database.localSchedules)
          ..where((candidate) => candidate.userId.equals(userId))
          ..where((candidate) => candidate.id.equals(row.id)))
        .write(
          LocalSchedulesCompanion(
            nationalFocusCardId: const Value(null),
            updatedAt: Value(nextTimestamp(row.updatedAt)),
          ),
        );
  }
  final ruleRows =
      await (database.select(database.localScheduleRecurrences)
            ..where((row) => row.userId.equals(userId))
            ..where((row) => row.nationalFocusCardId.equals(cardId)))
          .get();
  for (final row in ruleRows) {
    await (database.update(database.localScheduleRecurrences)
          ..where((candidate) => candidate.userId.equals(userId))
          ..where((candidate) => candidate.id.equals(row.id)))
        .write(
          LocalScheduleRecurrencesCompanion(
            nationalFocusCardId: const Value(null),
            updatedAt: Value(nextTimestamp(row.updatedAt)),
          ),
        );
  }
}
