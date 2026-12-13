part of 'task_database.dart';

/// 向前单向自动迁移（v40–v42 → v43）：按当前 Drift 结构就地补全缺表、缺列、
/// 索引并规范化已废弃格式，绝不保留旧页面或旧数据结构运行期兼容分支。
Future<void> upgradePactaDatabaseForward(
  PactaDatabase database,
  Migrator migrator, {
  required int from,
  required int to,
}) async {
  if (from < 40) {
    throw StateError(
      '不支持过早版本本地数据库自动迁移（v$from → v$to）；'
      '请先从云端恢复或重置后重建 v$to。',
    );
  }
  final tableRows = await database
      .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
      .get();
  final existingTables = {
    for (final row in tableRows) row.read<String>('name'),
  };

  for (final table in database.allTables) {
    final tableName = table.actualTableName;
    if (!existingTables.contains(tableName)) {
      await migrator.createTable(table);
      continue;
    }
    final columnRows = await database
        .customSelect('PRAGMA table_info("$tableName")')
        .get();
    final existingColumns = {
      for (final row in columnRows) row.read<String>('name'),
    };
    for (final column in table.$columns) {
      if (!existingColumns.contains(column.$name)) {
        await migrator.addColumn(table, column);
      }
    }
  }

  await database.customStatement(
    'CREATE INDEX IF NOT EXISTS '
    'local_national_focus_card_edits_user_card_time '
    'ON local_national_focus_card_edits (user_id, card_id, edited_at)',
  );

  // 将 v7 起已收窄的旧分类与 v4 失败树裸数组就地规范化为当前唯一格式。
  await database.customStatement(
    "UPDATE local_goals SET classification = 'regular' WHERE classification = 'both'",
  );
  await database.customStatement(
    "UPDATE local_tasks SET classification = 'regular' WHERE classification = 'both'",
  );

  final legacyFailures = await database
      .customSelect(
        'SELECT user_id, id, tree_snapshot '
        'FROM local_national_focus_failures',
      )
      .get();
  for (final row in legacyFailures) {
    final raw = row.read<String>('tree_snapshot');
    if (!raw.trimLeft().startsWith('[')) continue;
    final decoded = jsonDecode(raw);
    if (decoded is! List<Object?>) continue;
    final upgraded = jsonEncode({
      'cards': decoded,
      'groups': const <Object?>[],
    });
    await database.customStatement(
      'UPDATE local_national_focus_failures SET tree_snapshot = ? '
      'WHERE user_id = ? AND id = ?',
      [upgraded, row.read<String>('user_id'), row.read<String>('id')],
    );
  }
}
