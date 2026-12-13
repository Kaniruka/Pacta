import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../auth/user_lifecycle.dart';
import '../tasks/task_database.dart';
import '../time/account_time_zone.dart';
import '../ui/pacta_date_key.dart';
import '../update/business_write_gate.dart';
import 'national_focus_models.dart';

export 'national_focus_models.dart' show NationalFocusLightingLog;

/// 国策手动点亮日志仓储（R7）。
///
/// 只在用户新点亮或复亮时由界面/调用方追加一条；常规「每日确认」不写。
/// 日期归属由账号显示时区在写入时算好并随行保存，之后切换时区不会移动
/// 已经记下的历史日期。
abstract interface class NationalFocusLightingLogRepository {
  /// 追加一条点亮日志；[litAt] 缺省取当前时刻。
  Future<NationalFocusLightingLog> append({
    required String cardId,
    DateTime? litAt,
  });

  /// 读取 `[fromDateKey, toDateKey]` 内的日志（含首尾），按日期与时刻排序。
  Future<List<NationalFocusLightingLog>> listByDateRange({
    required String fromDateKey,
    required String toDateKey,
  });

  /// 与 [listByDateRange] 同口径的实时流：新点亮/复亮写入后立即推给数据页。
  Stream<List<NationalFocusLightingLog>> watchByDateRange({
    required String fromDateKey,
    required String toDateKey,
  });
}

class LocalNationalFocusLightingLogRepository
    implements NationalFocusLightingLogRepository {
  LocalNationalFocusLightingLogRepository({
    required this.database,
    required this.userId,
    UserLifecycleAccess? lifecycleAccess,
    DateTime Function()? now,
    this.writeGate,
  }) : lifecycleAccess =
           lifecycleAccess ?? const AlwaysActiveUserLifecycleAccess(),
       _now = now ?? DateTime.now {
    if (userId.trim().isEmpty) {
      throw ArgumentError.value(userId, 'userId', '用户标识不能为空。');
    }
  }

  final PactaDatabase database;
  final String userId;
  final UserLifecycleAccess lifecycleAccess;
  final BusinessWriteGate? writeGate;
  final DateTime Function() _now;
  final _uuid = const Uuid();

  @override
  Future<NationalFocusLightingLog> append({
    required String cardId,
    DateTime? litAt,
  }) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final cardRow =
        await (database.select(database.localNationalFocusCards)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.id.equals(cardId)))
            .getSingleOrNull();
    if (cardRow == null) {
      throw StateError('国策卡不存在或不属于当前用户。');
    }
    final accountRow = await (database.select(
      database.localProfileAccounts,
    )..where((row) => row.userId.equals(userId))).getSingleOrNull();
    final timestamp = (litAt ?? _now()).toUtc();
    final log = NationalFocusLightingLog(
      id: _uuid.v4(),
      cardId: cardId,
      litAt: timestamp,
      dateKey: AccountTimeZones.civilDateKey(
        timestamp,
        accountTimeZoneId: accountRow?.timeZoneId,
      ),
    );
    await database
        .into(database.localNationalFocusLightingLogs)
        .insertOnConflictUpdate(
          LocalNationalFocusLightingLogsCompanion.insert(
            userId: userId,
            id: log.id,
            cardId: log.cardId,
            litAt: log.litAt,
            dateKey: log.dateKey,
          ),
        );
    return log;
  }

  @override
  Future<List<NationalFocusLightingLog>> listByDateRange({
    required String fromDateKey,
    required String toDateKey,
  }) async {
    requirePactaDateKey(fromDateKey);
    requirePactaDateKey(toDateKey);
    if (toDateKey.compareTo(fromDateKey) < 0) {
      throw ArgumentError('结束日期不能早于开始日期。');
    }
    final rows = await _rangeQuery(fromDateKey, toDateKey).get();
    return [for (final row in rows) _fromRow(row)];
  }

  @override
  Stream<List<NationalFocusLightingLog>> watchByDateRange({
    required String fromDateKey,
    required String toDateKey,
  }) {
    requirePactaDateKey(fromDateKey);
    requirePactaDateKey(toDateKey);
    if (toDateKey.compareTo(fromDateKey) < 0) {
      throw ArgumentError('结束日期不能早于开始日期。');
    }
    return _rangeQuery(
      fromDateKey,
      toDateKey,
    ).watch().map((rows) => [for (final row in rows) _fromRow(row)]);
  }

  SimpleSelectStatement<
    $LocalNationalFocusLightingLogsTable,
    LocalNationalFocusLightingLog
  >
  _rangeQuery(String fromDateKey, String toDateKey) {
    return database.select(database.localNationalFocusLightingLogs)
      ..where((row) => row.userId.equals(userId))
      ..where((row) => row.dateKey.isBiggerOrEqualValue(fromDateKey))
      ..where((row) => row.dateKey.isSmallerOrEqualValue(toDateKey))
      ..orderBy([
        (row) => OrderingTerm.asc(row.dateKey),
        (row) => OrderingTerm.asc(row.litAt),
        (row) => OrderingTerm.asc(row.id),
      ]);
  }

  NationalFocusLightingLog _fromRow(LocalNationalFocusLightingLog row) =>
      NationalFocusLightingLog(
        id: row.id,
        cardId: row.cardId,
        litAt: row.litAt,
        dateKey: row.dateKey,
      );
}
