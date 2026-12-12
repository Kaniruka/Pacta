part of 'task_database.dart';

/// 极简随手记（v7，R2）：挂在账号显示时区的公民日上，不属于日程。
///
/// 一条记录就是一句必填短句，可选一枚轻标签；没有完成勾选、重复规则或
/// 提醒。`date_key` 是账号显示时区下的 `YYYY-MM-DD`，跨端按它归日。
class LocalQuickNotes extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();

  /// 账号显示时区下的公民日，`YYYY-MM-DD`。
  TextColumn get dateKey => text()();

  /// 必填短句。SQLite 列名固定为 `text`；Dart 侧改名以避开继承的
  /// `text()` 列构建方法。
  TextColumn get noteText => text().named('text')();

  /// 可选单枚轻标签：`mood` / `event` / `idea`；空值表示未选。
  TextColumn get tag => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

/// 国策手动点亮日志（v7，R7）：只在用户新点亮或复亮时追加一条。
///
/// 常规「每日确认」不写这张表；`lit_at` 是事件时刻，`date_key` 是同一时刻
/// 在账号时区下的公民日，热力图按它归日，历史日期不做推断。
class LocalNationalFocusLightingLogs extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get cardId => text()();
  DateTimeColumn get litAt => dateTime()();
  TextColumn get dateKey => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

/// 删除 v7 两张业务表里属于该账号的行；调用方负责事务。
Future<void> deleteV7UserRows(PactaDatabase database, String userId) async {
  for (final table in const [
    'local_national_focus_lighting_logs',
    'local_quick_notes',
  ]) {
    await database.customStatement('DELETE FROM "$table" WHERE user_id = ?', [
      userId,
    ]);
  }
}
