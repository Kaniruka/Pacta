import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 探针 SQL 里嵌着的 v6 载荷必须就是客户端真实导出的形状。
///
/// 这里不再逐字比对 SQL 源码，也不镜像 PRAGMA 列名，而是走公共契约：
/// 把 fixture 通过 `InMemoryCloudSnapshotRemote` 上传，再用
/// `CloudSnapshotRepository.downloadCloud` 恢复，最后用公开的
/// `captureLocalState()` 再导出一次，往返结果必须与 fixture 完全一致。
/// 客户端恢复路径本身就是最严格的形状检查——fixture 不真实就会在此失败。
const _fixtureTag = r'$snapshot_v5_fixture$';
const _fixturePath = 'supabase/tests/cloud_snapshot_schema_v7.sql';
const _ownerPlaceholder = '__OWNER_ID__';
const _fixtureOwner = '11111111-2222-3333-4444-555555555555';

/// 客户端导出的一定是这 22 张业务表，与顺序无关。
const _businessTables = <String>{
  'local_goals',
  'local_tasks',
  'local_national_focus_groups',
  'local_national_focus_cards',
  'local_national_focus_lighting_logs',
  'local_national_focus_strengthening_levels',
  'local_national_focus_card_edits',
  'local_national_focus_maintenance',
  'local_national_focus_failures',
  'focus_precedent_rules',
  'focus_appointments',
  'focus_sessions',
  'focus_nodes',
  'focus_chain_records',
  'appointment_chain_records',
  'chain_signals',
  'focus_sync_sources',
  'local_calendar_sources',
  'local_calendar_blocks',
  'local_schedules',
  'local_schedule_recurrences',
  'local_quick_notes',
};

void main() {
  late PactaDatabase database;
  late InMemoryCloudSnapshotRemote remote;
  late CloudSnapshotRepository repository;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = PactaDatabase(NativeDatabase.memory());
    remote = InMemoryCloudSnapshotRemote();
    repository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: _fixtureOwner,
      deviceId: 'device-a',
      deviceName: 'Phone A',
    );
  });

  tearDown(() => database.close());

  test('公开 capture 导出的永远是同一组 22 张业务表', () async {
    final captured = (await repository.captureLocalState()).payload;
    expect(
      (captured['tables'] as Map).keys.cast<String>().toSet(),
      _businessTables,
    );
    expect(_businessTables, hasLength(22));
    expect(captured['schemaVersion'], cloudSnapshotSchemaVersion);
    expect(cloudSnapshotSchemaVersion, 7);
  });

  test('fixture 经公共恢复路径完整往返', () async {
    final fixture = _fixture();
    expect(fixture['userId'], _fixtureOwner);
    expect(fixture['schemaVersion'], cloudSnapshotSchemaVersion);
    expect(
      (fixture['tables'] as Map).keys.cast<String>().toSet(),
      _businessTables,
    );

    await remote.upload(
      userId: _fixtureOwner,
      expectedRevision: 0,
      payload: fixture,
      deviceId: 'device-a',
      deviceName: 'Phone A',
      dataUpdatedAt: DateTime.utc(2026, 11, 15),
      rowCount: 3,
    );

    final before = await repository.captureLocalState();
    await repository.downloadCloud(
      expectedRevision: 1,
      expectedFingerprint: before.fingerprint,
    );
    final after = await repository.captureLocalState();

    expect(after.payload['tables'], equals(fixture['tables']));
    final cards =
        (after.payload['tables'] as Map)['local_national_focus_cards']
            as List<dynamic>;
    expect(
      (cards.first as Map)['icon_key'],
      'lucide:book-open',
      reason: 'v4 快照必须把卡片自定义图标键原样往返',
    );
    final groups =
        (after.payload['tables'] as Map)['local_national_focus_groups']
            as List<dynamic>;
    expect(
      (groups.single as Map)['name'],
      '每日习惯组',
      reason: 'v5 快照必须把国策组结构原样往返',
    );
    expect(
      (cards.first as Map)['group_id'],
      'group-1',
      reason: 'v5 快照必须把卡片组链接原样往返',
    );
    final failures =
        (after.payload['tables'] as Map)['local_national_focus_failures']
            as List<dynamic>;
    expect(
      jsonDecode((failures.single as Map)['tree_snapshot'] as String),
      isA<Map<String, dynamic>>().having(
        (snapshot) => snapshot.keys.toSet(),
        'keys',
        {'cards', 'groups'},
      ),
      reason: 'v5 失败树快照必须是 {cards, groups} 对象',
    );

    // v6：两个关联列必须原样往返。空值也是形状的一部分——恢复路径必须
    // 认出「没有关联」而不是把旧快照当成缺列。
    final schedules =
        (after.payload['tables'] as Map)['local_schedules'] as List<dynamic>;
    expect(
      (schedules.first as Map).containsKey('national_focus_card_id'),
      isTrue,
      reason: 'v6 快照必须带 national_focus_card_id 列',
    );
    expect((schedules.first as Map)['national_focus_card_id'], isNull);
    final rules =
        (after.payload['tables'] as Map)['local_schedule_recurrences']
            as List<dynamic>;
    expect(
      (rules.single as Map).containsKey('national_focus_card_id'),
      isTrue,
      reason: 'v6 重复规则同样必须带 national_focus_card_id 列',
    );
    expect(
      (after.payload['tables'] as Map)['local_national_focus_card_edits'],
      isEmpty,
      reason: 'v6 卡片编辑历史表必须被恢复（本 fixture 为空表）',
    );
  });

  test('v7 快照能携带有关联的点亮计划与卡片编辑历史', () async {
    final fixture = _fixture();
    final tables = fixture['tables'] as Map<String, dynamic>;

    // 把一张已存在的国策卡关联到日程上。
    final schedules = tables['local_schedules'] as List<dynamic>;
    final cardId =
        ((tables['local_national_focus_cards'] as List<dynamic>).first
                as Map<String, dynamic>)['id']
            as String;
    (schedules.first as Map<String, dynamic>)['national_focus_card_id'] =
        cardId;

    // 再落一条编辑历史。
    tables['local_national_focus_card_edits'] = <dynamic>[
      <String, dynamic>{
        'user_id': _fixtureOwner,
        'id': 'edit-1',
        'card_id': cardId,
        'edited_at': 1763251200,
        'source': 'app',
        'operation': 'edit_card',
        'name': '演示卡',
        'action': '动作',
        'exception_notes': null,
        'active_strengthening_level': null,
        'strengthening_levels_json': '[]',
        'changed_fields_json': '["action"]',
      },
    ];

    await remote.upload(
      userId: _fixtureOwner,
      expectedRevision: 0,
      payload: fixture,
      deviceId: 'device-a',
      deviceName: 'Phone A',
      dataUpdatedAt: DateTime.utc(2026, 11, 15),
      rowCount: 4,
    );

    final before = await repository.captureLocalState();
    await repository.downloadCloud(
      expectedRevision: 1,
      expectedFingerprint: before.fingerprint,
    );
    final after = (await repository.captureLocalState()).payload;

    final restoredSchedule =
        ((after['tables'] as Map)['local_schedules'] as List<dynamic>).first
            as Map<String, dynamic>;
    expect(
      restoredSchedule['national_focus_card_id'],
      cardId,
      reason: '关联必须原样恢复',
    );

    final restoredEdit =
        ((after['tables'] as Map)['local_national_focus_card_edits']
                    as List<dynamic>)
                .single
            as Map<String, dynamic>;
    expect(restoredEdit['operation'], 'edit_card');
    expect(restoredEdit['source'], 'app');
    expect(jsonDecode(restoredEdit['changed_fields_json'] as String), [
      'action',
    ]);

    // 恢复出来的关联落在真正的列上，而不是只留在 JSON 里。
    final scheduleRow = await (database.select(
      database.localSchedules,
    )..where((row) => row.userId.equals(_fixtureOwner))).getSingle();
    expect(
      scheduleRow.nationalFocusCardId,
      cardId,
      reason: '恢复后 national_focus_card_id 必须写进 Drift 列，界面才读得到',
    );
  });

  test('v7 快照的关联列拒绝同时挂任务与国策卡', () async {
    final fixture = _fixture();
    final tables = fixture['tables'] as Map<String, dynamic>;
    final schedules = tables['local_schedules'] as List<dynamic>;
    final cardId =
        ((tables['local_national_focus_cards'] as List<dynamic>).first
                as Map<String, dynamic>)['id']
            as String;
    final row = schedules.first as Map<String, dynamic>;
    row['task_id'] = 'task-1';
    row['national_focus_card_id'] = cardId;

    await remote.upload(
      userId: _fixtureOwner,
      expectedRevision: 0,
      payload: fixture,
      deviceId: 'device-a',
      deviceName: 'Phone A',
      dataUpdatedAt: DateTime.utc(2026, 11, 15),
      rowCount: 3,
    );
    final before = await repository.captureLocalState();
    await expectLater(
      repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: before.fingerprint,
      ),
      throwsA(isA<StateError>()),
      reason: '任务与国策卡互斥：整份快照必须被拒绝',
    );
  });

  test('快照替换前拒绝公历之外的 0000 年日期', () async {
    final fixture = _fixture();
    final tables = fixture['tables'] as Map<String, dynamic>;
    final rules = tables['local_schedule_recurrences'] as List<dynamic>;
    (rules.single as Map<String, dynamic>)['first_date'] = '0000-01-01';
    await remote.upload(
      userId: _fixtureOwner,
      expectedRevision: 0,
      payload: fixture,
      deviceId: 'device-a',
      deviceName: 'Phone A',
      dataUpdatedAt: DateTime.utc(2026, 11, 15),
      rowCount: 3,
    );
    final before = await repository.captureLocalState();
    await expectLater(
      repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: before.fingerprint,
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('恢复后的星期集合仍是客户端写出的 JSON 文本', () async {
    final fixture = _fixture();
    await remote.upload(
      userId: _fixtureOwner,
      expectedRevision: 0,
      payload: fixture,
      deviceId: 'device-a',
      deviceName: 'Phone A',
      dataUpdatedAt: DateTime.utc(2026, 11, 15),
      rowCount: 3,
    );
    final before = await repository.captureLocalState();
    await repository.downloadCloud(
      expectedRevision: 1,
      expectedFingerprint: before.fingerprint,
    );
    final captured = (await repository.captureLocalState()).payload;
    final rules =
        (captured['tables'] as Map)['local_schedule_recurrences']
            as List<dynamic>;
    final weekdays = (rules.single as Map)['weekdays'];
    expect(weekdays, isA<String>());
    expect(jsonDecode(weekdays as String), <int>[1]);
  });
}

Map<String, dynamic> _fixture() {
  final sql = File(_fixturePath).readAsStringSync();
  final start = sql.indexOf(_fixtureTag);
  final end = sql.indexOf(_fixtureTag, start + _fixtureTag.length);
  if (start < 0 || end < 0) {
    throw StateError('SQL v7 probe is missing its json fixture block.');
  }
  final raw = sql
      .substring(start + _fixtureTag.length, end)
      .replaceAll(_ownerPlaceholder, _fixtureOwner);
  return jsonDecode(raw) as Map<String, dynamic>;
}
