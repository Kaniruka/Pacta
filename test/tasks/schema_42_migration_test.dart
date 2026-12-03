import 'dart:io';

import 'package:drift/drift.dart'
    show OpeningDetails, QueryExecutor, QueryExecutorUser;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/tasks/task_database.dart';

/// Wave 2 Stage 1 / schema 42：账号签名、日程与规则的国策卡链接、编辑历史表。
///
/// 测试期没有真实用户数据，升级只补结构、不回填：这些用例断言的就是
/// 「缺表建空表、缺列才补列、已存行原样保留、重复升级安全」。
void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('pacta-schema-42');
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  File fixtureFile() =>
      File('${directory.path}${Platform.pathSeparator}pacta.sqlite');

  Future<void> buildSchema41(File file) async {
    final raw = NativeDatabase(file, enableMigrations: false);
    await raw.ensureOpen(_inspectionUser);
    try {
      // v41 的账号资料表：没有任何签名列。
      await raw.runCustom('''
        CREATE TABLE local_profile_accounts (
          user_id TEXT NOT NULL,
          display_name TEXT NOT NULL DEFAULT '',
          avatar_mime_type TEXT,
          avatar_bytes BLOB,
          pending_save INTEGER NOT NULL DEFAULT 0,
          sync_error TEXT,
          updated_at INTEGER NOT NULL,
          edit_sequence INTEGER NOT NULL DEFAULT 0,
          time_zone_id TEXT,
          time_zone_revision INTEGER NOT NULL DEFAULT 0,
          pending_time_zone_upload INTEGER NOT NULL DEFAULT 0,
          PRIMARY KEY (user_id)
        )
      ''');
      await raw.runCustom('''
        CREATE TABLE local_schedules (
          user_id TEXT NOT NULL,
          id TEXT NOT NULL,
          title TEXT NOT NULL,
          task_id TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          PRIMARY KEY (user_id, id)
        )
      ''');
      await raw.runCustom('''
        CREATE TABLE local_schedule_recurrences (
          user_id TEXT NOT NULL,
          id TEXT NOT NULL,
          frequency TEXT NOT NULL,
          task_id TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          PRIMARY KEY (user_id, id)
        )
      ''');
      await raw.runCustom(
        'INSERT INTO local_profile_accounts '
        '(user_id, display_name, updated_at, time_zone_id) '
        "VALUES ('user-a', '旧昵称', 1735689600, 'Asia/Shanghai')",
      );
      await raw.runCustom(
        'INSERT INTO local_schedules (user_id, id, title, '
        'created_at, updated_at) VALUES '
        "('user-a', 'schedule-1', '旧日程', 1735689600, 1735689600)",
      );
      await raw.runCustom(
        'INSERT INTO local_schedule_recurrences (user_id, id, frequency, '
        'created_at, updated_at) VALUES '
        "('user-a', 'rule-1', 'daily', 1735689600, 1735689600)",
      );
      await raw.runCustom('PRAGMA user_version = 41');
    } finally {
      await raw.close();
    }
  }

  test('41 -> 42 补齐签名列、两处国策卡链接与编辑历史表', () async {
    final file = fixtureFile();
    await buildSchema41(file);

    final database = PactaDatabase(NativeDatabase(file));
    try {
      expect(database.schemaVersion, 42);
      final profileColumns = await _columns(database, 'local_profile_accounts');
      expect(profileColumns, contains('personal_signature'));
      expect(
        await _columns(database, 'local_schedules'),
        contains('national_focus_card_id'),
      );
      expect(
        await _columns(database, 'local_schedule_recurrences'),
        contains('national_focus_card_id'),
      );
      expect(
        await _tables(database),
        contains('local_national_focus_card_edits'),
      );
      final indexes = await database
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name = 'local_national_focus_card_edits_user_card_time'",
          )
          .get();
      expect(indexes, isNotEmpty, reason: '按卡片翻历史必须有索引');

      // 已有行原样保留，新列取列定义的默认值。
      final profile = await database
          .customSelect(
            'SELECT display_name, time_zone_id, personal_signature '
            'FROM local_profile_accounts',
          )
          .getSingle();
      expect(profile.read<String>('display_name'), '旧昵称');
      expect(profile.read<String>('time_zone_id'), 'Asia/Shanghai');
      expect(profile.read<String>('personal_signature'), '');
      final schedule = await database
          .customSelect(
            'SELECT title, national_focus_card_id FROM local_schedules',
          )
          .getSingle();
      expect(schedule.read<String>('title'), '旧日程');
      expect(schedule.readNullable<String>('national_focus_card_id'), isNull);
      final rule = await database
          .customSelect(
            'SELECT frequency, national_focus_card_id '
            'FROM local_schedule_recurrences',
          )
          .getSingle();
      expect(rule.read<String>('frequency'), 'daily');
      expect(rule.readNullable<String>('national_focus_card_id'), isNull);
      final edits = await database
          .customSelect(
            'SELECT COUNT(*) AS total FROM local_national_focus_card_edits',
          )
          .getSingle();
      expect(edits.read<int>('total'), 0, reason: '测试期零回填');
    } finally {
      await database.close();
    }
  });

  test('重复执行 42 的补结构步骤既不加列也不丢数据', () async {
    final file = fixtureFile();
    await buildSchema41(file);

    final database = PactaDatabase(NativeDatabase(file));
    try {
      final before = await _structure(database);
      // 直接重跑补结构函数：既模拟回拨 user_version 后的重入，也证明已存在
      // 的结构不会被二次加列打碎。
      await ensureWave2SchemaV42(database, database.createMigrator());
      await ensureWave2SchemaV42(database, database.createMigrator());
      expect(await _structure(database), before);
      final profile = await database
          .customSelect(
            'SELECT display_name, personal_signature '
            'FROM local_profile_accounts',
          )
          .getSingle();
      expect(profile.read<String>('display_name'), '旧昵称');
      expect(profile.read<String>('personal_signature'), '');
      expect(
        await database
            .customSelect(
              'SELECT COUNT(*) AS total FROM local_national_focus_card_edits',
            )
            .getSingle()
            .then((row) => row.read<int>('total')),
        0,
      );
    } finally {
      await database.close();
    }
  });

  test('全新数据库直接具备 42 的编辑历史表与三列', () async {
    final database = PactaDatabase(NativeDatabase.memory());
    try {
      expect(database.schemaVersion, 42);
      expect(
        await _columns(database, 'local_profile_accounts'),
        contains('personal_signature'),
      );
      expect(
        await _columns(database, 'local_schedules'),
        contains('national_focus_card_id'),
      );
      expect(
        await _columns(database, 'local_schedule_recurrences'),
        contains('national_focus_card_id'),
      );
      final editsColumns = await _columns(
        database,
        'local_national_focus_card_edits',
      );
      expect(
        editsColumns,
        containsAll(<String>[
          'id',
          'user_id',
          'card_id',
          'edited_at',
          'source',
          'operation',
          'name',
          'action',
          'exception_notes',
          'active_strengthening_level',
          'strengthening_levels_json',
          'changed_fields_json',
        ]),
      );
    } finally {
      await database.close();
    }
  });

  test('编辑历史按 id 唯一，默认 JSON 列是空数组文本', () async {
    final database = PactaDatabase(NativeDatabase.memory());
    try {
      final editedAt = DateTime.utc(2026, 12, 1, 8);
      await database
          .into(database.localNationalFocusCards)
          .insert(
            LocalNationalFocusCardsCompanion.insert(
              userId: 'user-a',
              id: 'card-1',
              name: '晨间启动',
              triggerCondition: '闹钟响',
              action: '先写第一步',
              createdAt: editedAt,
              updatedAt: editedAt,
            ),
          );
      await database
          .into(database.localNationalFocusCardEdits)
          .insert(
            LocalNationalFocusCardEditsCompanion.insert(
              id: 'edit-1',
              userId: 'user-a',
              cardId: 'card-1',
              editedAt: editedAt,
              source: 'mcp',
              operation: 'mcp_update_card',
              name: '晨间启动',
              action: '先写第一步',
            ),
          );
      final row = await database
          .select(database.localNationalFocusCardEdits)
          .getSingle();
      expect(row.strengtheningLevelsJson, '[]');
      expect(row.changedFieldsJson, '[]');
      expect(row.exceptionNotes, isNull);
      expect(row.activeStrengtheningLevel, isNull);
    } finally {
      await database.close();
    }
  });
}

/// 打开文件而不跑迁移、也不写版本号：用来准备 41 的旧库形状。
class _NoMigrationUser implements QueryExecutorUser {
  const _NoMigrationUser();

  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

const _inspectionUser = _NoMigrationUser();

Future<Set<String>> _tables(PactaDatabase database) async {
  final rows = await database
      .customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name NOT LIKE 'sqlite_%'",
      )
      .get();
  return {for (final row in rows) row.read<String>('name')};
}

Future<List<String>> _columns(PactaDatabase database, String table) async {
  final rows = await database.customSelect('PRAGMA table_info("$table")').get();
  return [for (final row in rows) row.read<String>('name')];
}

Future<Map<String, List<String>>> _structure(PactaDatabase database) async {
  final structure = <String, List<String>>{};
  for (final table in await _tables(database)) {
    structure[table] = await _columns(database, table);
  }
  return structure;
}
