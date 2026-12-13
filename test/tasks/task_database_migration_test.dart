import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/sync/cloud_snapshot_payload_codec.dart';
import 'package:pacta/src/tasks/task_database.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pacta-db-migration');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<File> buildLegacyDatabaseFile({
    required String name,
    required int userVersion,
    bool withBothClassification = false,
    bool withLegacyFailureArray = false,
  }) async {
    final file = File('${tempDir.path}/$name.sqlite');
    final seedDb = PactaDatabase(NativeDatabase(file));
    try {
      await seedDb.customStatement(
        'INSERT INTO local_profile_accounts (user_id, display_name, time_zone_id, updated_at) '
        "VALUES ('u1', '测试账号', 'Asia/Shanghai', 1765000000)",
      );
      await seedDb.customStatement(
        'INSERT INTO local_goals (user_id, id, title, classification, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, 1765000000, 1765000000)',
        ['u1', 'g1', '主线目标', withBothClassification ? 'both' : 'regular'],
      );
      await seedDb.customStatement(
        'INSERT INTO local_tasks (user_id, id, goal_id, title, classification, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, 1765000000, 1765000000)',
        ['u1', 't1', 'g1', '关键任务', withBothClassification ? 'both' : 'regular'],
      );
      await seedDb.customStatement(
        'INSERT INTO local_national_focus_cards '
        '(user_id, id, name, trigger_condition, action, is_in_tree, state, review_disposition, created_at, updated_at) '
        "VALUES ('u1', 'c1', '早睡', '十一点', '关灯', 1, 'lit', 'pending_review', 1765000000, 1765000000)",
      );
      await seedDb.customStatement(
        'INSERT INTO focus_sessions '
        '(user_id, id, task_id, mode, duration_seconds, started_at, ends_at, status, review_disposition) '
        "VALUES ('u1', 's1', 't1', 'regular', 600, 1765000000, 1765000600, 'completed', 'duplicate')",
      );
      await seedDb.customStatement(
        'INSERT INTO local_schedules '
        '(user_id, id, origin, title, notes, starts_at, ends_at, all_day, task_id, created_at, updated_at) '
        "VALUES ('u1', 'sch1', 'owned', '排期', '', 1765000000, 1765003600, 0, 't1', 1765000000, 1765000000)",
      );
      if (withLegacyFailureArray) {
        final bareArray = jsonEncode([
          {
            'id': 'c1',
            'name': '早睡',
            'triggerCondition': '十一点',
            'action': '关灯',
            'isInTree': true,
            'state': 'extinguished',
          },
        ]);
        await seedDb.customStatement(
          'INSERT INTO local_national_focus_failures '
          '(user_id, id, batch_id, card_id, checkpoint_at, cause, tree_snapshot, review_disposition) '
          'VALUES (?, ?, ?, ?, 1765000000, ?, ?, ?)',
          [
            'u1',
            'f1',
            'b1',
            'c1',
            'missed_confirmation',
            bareArray,
            'accepted',
          ],
        );
      }

      if (userVersion <= 42) {
        await seedDb.customStatement('DROP TABLE local_quick_notes');
        await seedDb.customStatement(
          'DROP TABLE local_national_focus_lighting_logs',
        );
      }
      if (userVersion <= 41) {
        await seedDb.customStatement(
          'DROP TABLE local_national_focus_card_edits',
        );
        await seedDb.customStatement(
          'ALTER TABLE local_schedules DROP COLUMN national_focus_card_id',
        );
        await seedDb.customStatement(
          'ALTER TABLE local_schedule_recurrences DROP COLUMN national_focus_card_id',
        );
        await seedDb.customStatement(
          'ALTER TABLE local_profile_accounts DROP COLUMN personal_signature',
        );
      }
      if (userVersion <= 40) {
        await seedDb.customStatement('DROP TABLE local_national_focus_groups');
        await seedDb.customStatement(
          'ALTER TABLE local_national_focus_cards DROP COLUMN group_id',
        );
        await seedDb.customStatement(
          'ALTER TABLE local_national_focus_cards DROP COLUMN parent_group_id',
        );
        await seedDb.customStatement(
          'ALTER TABLE local_national_focus_cards DROP COLUMN cascade_source_group_id',
        );
      }
      await seedDb.customStatement('PRAGMA user_version = $userVersion');
    } finally {
      await seedDb.close();
    }
    return file;
  }

  test('v42 数据库打开时自动迁移到 v43、保留原有数据并可通过 v7 快照编解码', () async {
    final file = await buildLegacyDatabaseFile(
      name: 'v42',
      userVersion: 42,
      withBothClassification: true,
    );

    final db = PactaDatabase(NativeDatabase(file));
    try {
      expect(db.schemaVersion, 43);
      final tables = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
          .get();
      expect(
        tables.map((row) => row.read<String>('name')),
        containsAll(<String>[
          'local_quick_notes',
          'local_national_focus_lighting_logs',
        ]),
      );

      final goal = await db
          .customSelect(
            "SELECT classification FROM local_goals WHERE id = 'g1'",
          )
          .getSingle();
      final task = await db
          .customSelect(
            "SELECT classification FROM local_tasks WHERE id = 't1'",
          )
          .getSingle();
      expect(goal.read<String>('classification'), 'regular');
      expect(task.read<String>('classification'), 'regular');

      final session = await db
          .customSelect(
            "SELECT review_disposition FROM focus_sessions WHERE id = 's1'",
          )
          .getSingle();
      expect(session.read<String>('review_disposition'), 'accepted');

      final codec = CloudSnapshotPayloadCodec(database: db, userId: 'u1');
      final exported = await codec.exportPayload();
      expect(exported['schemaVersion'], 7);
      final validated = await codec.validatePayload(exported);
      expect(validated['local_goals']!.single['classification'], 'regular');
      expect(validated['local_tasks']!.single['classification'], 'regular');
    } finally {
      await db.close();
    }
  });

  test('v41 数据库打开时补齐 v42+v43 结构、索引并保留数据', () async {
    final file = await buildLegacyDatabaseFile(name: 'v41', userVersion: 41);

    final db = PactaDatabase(NativeDatabase(file));
    try {
      final scheduleColumns = await db
          .customSelect('PRAGMA table_info("local_schedules")')
          .get();
      expect(
        scheduleColumns.map((row) => row.read<String>('name')),
        contains('national_focus_card_id'),
      );
      final profile = await db
          .customSelect(
            "SELECT display_name, personal_signature FROM local_profile_accounts WHERE user_id = 'u1'",
          )
          .getSingle();
      expect(profile.read<String?>('display_name'), '测试账号');
      expect(profile.read<String>('personal_signature'), '');

      final indexes = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'local_national_focus_card_edits_user_card_time'",
          )
          .get();
      expect(indexes, hasLength(1));

      final codec = CloudSnapshotPayloadCodec(database: db, userId: 'u1');
      final exported = await codec.exportPayload();
      await codec.validatePayload(exported);
    } finally {
      await db.close();
    }
  });

  test('v40 数据库打开时自动补齐 v41..v43 并把失败树裸数组升级为 {cards, groups}', () async {
    final file = await buildLegacyDatabaseFile(
      name: 'v40',
      userVersion: 40,
      withBothClassification: true,
      withLegacyFailureArray: true,
    );

    final db = PactaDatabase(NativeDatabase(file));
    try {
      final failure = await db
          .customSelect(
            "SELECT tree_snapshot FROM local_national_focus_failures WHERE id = 'f1'",
          )
          .getSingle();
      final decoded = jsonDecode(failure.read<String>('tree_snapshot'));
      expect(decoded, isA<Map<String, dynamic>>());
      expect((decoded as Map<String, dynamic>)['cards'], hasLength(1));
      expect(decoded['groups'], isEmpty);

      final card = await db
          .customSelect(
            "SELECT name, group_id, parent_group_id, cascade_source_group_id FROM local_national_focus_cards WHERE id = 'c1'",
          )
          .getSingle();
      expect(card.read<String>('name'), '早睡');
      expect(card.read<String?>('group_id'), isNull);

      final codec = CloudSnapshotPayloadCodec(database: db, userId: 'u1');
      final exported = await codec.exportPayload();
      await codec.validatePayload(exported);
    } finally {
      await db.close();
    }
  });

  test('过早版本 (< v40) 仍明确拒绝自动迁移', () async {
    final file = await buildLegacyDatabaseFile(name: 'v39', userVersion: 39);
    final db = PactaDatabase(NativeDatabase(file));
    try {
      await expectLater(
        () => db.customSelect('SELECT 1').get(),
        throwsA(isA<StateError>()),
      );
    } finally {
      await db.close();
    }
  });
}
