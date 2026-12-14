import 'dart:async';

import 'package:drift/drift.dart' as drift;
import 'package:uuid/uuid.dart';

import '../tasks/task_database.dart';
import 'cloud_snapshot_history.dart';
import 'cloud_snapshot_local_state.dart';
import 'cloud_snapshot_payload_codec.dart';

/// Local capture, replacement and reset for one account's database.
///
/// The repository owns cloud transfer and recovery points; this store owns what
/// happens inside SQLite: fingerprinting the current rows, swapping the business
/// tables in one transaction, and the record reset. Keeping the transaction
/// rules here means every destructive path shares one set of safety checks.
class CloudSnapshotLocalStore {
  CloudSnapshotLocalStore({
    required this.database,
    required this.userId,
    required this.codec,
    this.deviceId,
    this.deviceIdLoader,
    this.onRestoreStage,
    required this.now,
  });

  final PactaDatabase database;
  final String userId;
  final CloudSnapshotPayloadCodec codec;
  final String? deviceId;
  final Future<String> Function()? deviceIdLoader;
  final Future<void> Function(CloudRestoreStage stage)? onRestoreStage;
  final DateTime Function() now;

  Future<CloudSnapshotLocalState> captureLocalState() =>
      database.transaction(_captureLocalState);

  /// 轻量预检：只查未结束的预约与专注（各一条 `LIMIT 1`），
  /// 不扫 22 张业务表、不做 JSON 编解码或指纹计算。
  Future<bool> hasUnfinishedFlow() => database.transaction(_hasUnfinishedFlow);

  void _throwIfCancelled(bool Function()? isCancelled) {
    if (isCancelled?.call() == true) throw const CloudRestoreCancelled();
  }

  Future<void> resetRecords({
    required String expectedFingerprint,
    bool Function()? isCancelled,
  }) async {
    await database.transaction(() async {
      // 事务内、删除前再检查一次：预检与删除之间用户可能已经切换账号、
      // 开始了一次专注，或在别处改了数据。此时必须整体放弃。
      final localAtCommit = await _captureLocalState();
      _throwIfCancelled(isCancelled);
      if (localAtCommit.hasUnfinishedFlow) {
        throw StateError('预约或专注尚未结束，暂不能重置数据。');
      }
      if (localAtCommit.fingerprint != expectedFingerprint) {
        throw StateError('本机数据在确认期间发生变化，请重新检查后再重置。');
      }
      await _resetLocalRecords();
      _throwIfCancelled(isCancelled);
    });
  }

  Future<CloudSnapshotLocalState> _captureLocalState() async {
    final captured = await codec.capturePayload();
    final hasUnfinished = await _hasUnfinishedFlow();
    return CloudSnapshotLocalState(
      fingerprint: captured.fingerprint,
      payload: captured.payload,
      rowCount: captured.rowCount,
      dataUpdatedAt: captured.dataUpdatedAt ?? DateTime.now().toUtc(),
      hasUnfinishedFlow: hasUnfinished,
    );
  }

  Future<void> _notifyRestoreStage(CloudRestoreStage stage) async {
    final observer = onRestoreStage;
    if (observer != null) await observer(stage);
  }

  /// Repeat both safety checks immediately before the transaction. Nothing is
  /// deleted until the entire schema and every row has passed validation.
  Future<String> replaceLocalTables({
    required Map<String, List<Map<String, Object?>>> validatedRows,
    required String expectedFingerprint,
    bool Function()? isCancelled,
  }) async {
    late String restoredFingerprint;
    await database.transaction(() async {
      final localAtCommit = await _captureLocalState();
      await _notifyRestoreStage(CloudRestoreStage.beforeReplacement);
      // 事务内、删除前检查：预检与删除之间用户可能已经切换账号或发起取消，
      // 此时必须整体放弃替换。
      _throwIfCancelled(isCancelled);
      if (localAtCommit.hasUnfinishedFlow) {
        throw StateError('预约或专注尚未结束，暂不能覆盖本机数据。');
      }
      if (localAtCommit.fingerprint != expectedFingerprint) {
        throw StateError('本机数据在确认期间发生变化，请重新检查后再同步。');
      }
      final calendarDeviceData = await _localCalendarDeviceData();
      await _notifyRestoreStage(CloudRestoreStage.afterCalendarLookup);
      // 读取本机日历映射又是一次异步等待，删除前必须再检查一次。
      _throwIfCancelled(isCancelled);
      for (final table in CloudSnapshotPayloadCodec.businessTables.reversed) {
        await database.customStatement(
          'DELETE FROM "${codec.quoteIdentifier(table)}" WHERE user_id = ?',
          [userId],
        );
      }
      for (final table in CloudSnapshotPayloadCodec.businessTables) {
        for (final row in validatedRows[table]!) {
          if (table == 'local_calendar_sources') {
            final sourceId = row['source_id'] as String;
            final local = calendarDeviceData[sourceId];
            row['local_calendar_id'] = local?.localCalendarId;
            row['is_selected'] = local?.isSelected == true ? 1 : 0;
          }
          final columns = row.keys.toList();
          final names = columns
              .map((column) => '"${codec.quoteIdentifier(column)}"')
              .join(',');
          final placeholders = List.filled(columns.length, '?').join(',');
          await database.customStatement(
            'INSERT INTO "${codec.quoteIdentifier(table)}" ($names) VALUES ($placeholders)',
            [for (final column in columns) row[column]],
          );
        }
      }
      await _notifyRestoreStage(CloudRestoreStage.afterReplacement);
      // 事务末尾：替换过程中的账号切换或取消必须让整个事务回滚，
      // 不能留下半份或错属主的数据。
      _throwIfCancelled(isCancelled);
      restoredFingerprint = (await _captureLocalState()).fingerprint;
    });
    database.notifyUpdates({
      for (final table in database.allTables)
        if (CloudSnapshotPayloadCodec.businessTables.contains(
          table.actualTableName,
        ))
          drift.TableUpdate.onTable(table),
    });
    return restoredFingerprint;
  }

  Future<Map<String, LocalCalendarSource>> _localCalendarDeviceData() async {
    final rows = await (database.select(
      database.localCalendarSources,
    )..where((row) => row.userId.equals(userId))).get();
    return {for (final row in rows) row.sourceId: row};
  }

  /// 事务内的业务表重置：只清空记录与进度，保留结构与用户写下的内容。
  ///
  /// 引用完整性在最后统一成立：软删除的行先删除，再收拾失去引用的任务、
  /// 强化等级与父节点，因此重置后导出的快照仍能通过 [_validatePayload]。
  Future<void> _resetLocalRecords() async {
    // 直接写 SQLite 的存储表示：时间列是 Unix 秒，布尔列是 0/1。
    final timestamp = now().toUtc().millisecondsSinceEpoch ~/ 1000;

    // 国策树：失败记录与结算进度本身就是“记录”。软删除的卡片连同它的强化
    // 等级一起消失；保留卡的结构（名称、规则、作用范围、树位置、强化等级）
    // 全部留下，只把状态与连续天数归零。
    //
    // 国策组是用户写下的树结构（名称、图标、父节点、容错项数），整表保留；
    // 只有组归因属于运行期记录，随熄灭归因一起清空。
    await database.customStatement(
      'DELETE FROM local_national_focus_failures WHERE user_id = ?',
      [userId],
    );
    // v7 的手动点亮日志是运行期里程碑记录：与失败记录同口径，重置整表清空。
    await database.customStatement(
      'DELETE FROM local_national_focus_lighting_logs WHERE user_id = ?',
      [userId],
    );
    await database.customStatement(
      'DELETE FROM local_national_focus_maintenance WHERE user_id = ?',
      [userId],
    );
    await database.customStatement(
      'DELETE FROM local_national_focus_cards '
      'WHERE user_id = ? AND deleted_at IS NOT NULL',
      [userId],
    );
    await database.customStatement(
      'DELETE FROM local_national_focus_strengthening_levels WHERE user_id = ? '
      'AND card_id NOT IN ('
      'SELECT id FROM local_national_focus_cards WHERE user_id = ?)',
      [userId, userId],
    );
    // 编辑历史与卡片、强化等级同级：属于用户写下的内容，替换本机数据之外的
    // 重置一律整表保留；只有卡片本身被重置删掉时，那些再也解释不了的编辑
    // 记录才随卡一起消失——否则快照会带悬空 card_id 而整体校验失败。
    await database.customStatement(
      'DELETE FROM local_national_focus_card_edits WHERE user_id = ? '
      'AND card_id NOT IN ('
      'SELECT id FROM local_national_focus_cards WHERE user_id = ?)',
      [userId, userId],
    );
    // 组本身一行都不删；只有父卡被删（或本来就不存在）时才回到根，与保留卡
    // 的回根规则一致。留着悬空引用会让整份快照校验失败，组也会变得无法解释。
    await database.customStatement(
      'UPDATE local_national_focus_groups SET parent_card_id = NULL, '
      'updated_at = ? WHERE user_id = ? AND parent_card_id IS NOT NULL '
      'AND parent_card_id NOT IN ('
      'SELECT id FROM local_national_focus_cards WHERE user_id = ?)',
      [timestamp, userId, userId],
    );
    await database.customStatement(
      'UPDATE local_national_focus_groups SET parent_group_id = NULL, '
      'updated_at = ? WHERE user_id = ? AND parent_group_id IS NOT NULL '
      'AND parent_group_id NOT IN ('
      'SELECT id FROM local_national_focus_groups WHERE user_id = ?)',
      [timestamp, userId, userId],
    );

    final retainedRows = await database
        .customSelect(
          'SELECT id, is_in_tree, parent_id, active_strengthening_level '
          'FROM local_national_focus_cards WHERE user_id = ?',
          variables: [drift.Variable<String>(userId)],
        )
        .get();
    final retainedIds = <String>{
      for (final row in retainedRows) row.read<String>('id'),
    };
    final levelRows = await database
        .customSelect(
          'SELECT card_id, level_number, trigger_condition_override, '
          'action_override FROM local_national_focus_strengthening_levels '
          'WHERE user_id = ?',
          variables: [drift.Variable<String>(userId)],
        )
        .get();
    final levels = <String, Map<int, ({String? trigger, String? action})>>{};
    for (final row in levelRows) {
      final cardId = row.read<String>('card_id');
      levels.putIfAbsent(cardId, () => {})[row.read<int>('level_number')] = (
        trigger: row.readNullable<String>('trigger_condition_override'),
        action: row.readNullable<String>('action_override'),
      );
    }
    for (final row in retainedRows) {
      final cardId = row.read<String>('id');
      final parentId = row.readNullable<String>('parent_id');
      // 父节点已被删除（或本来就不存在）时保留卡必须回到根：留着悬空引用
      // 会让整份快照校验失败，树也不再可解释。
      final keepParent = parentId == null || retainedIds.contains(parentId);
      final selected = row.readNullable<int>('active_strengthening_level');
      final level = selected == null ? null : levels[cardId]?[selected];
      final levelNumber = level == null ? null : selected;
      await database.customStatement(
        'UPDATE local_national_focus_cards SET parent_id = ?, '
        'is_in_tree = ?, active_strengthening_level = ?, '
        "state = 'extinguished', successful_days = 0, "
        'current_consecutive_days = 0, best_consecutive_days = 0, '
        'maintenance_cycle_started = 0, failure_reason = NULL, '
        'cascade_source_card_id = NULL, cascade_source_group_id = NULL, '
        'cascade_prior_state = NULL, '
        "review_disposition = 'accepted', updated_at = ? "
        'WHERE user_id = ? AND id = ?',
        [
          keepParent ? parentId : null,
          keepParent ? row.read<int>('is_in_tree') : 0,
          levelNumber,
          timestamp,
          userId,
          cardId,
        ],
      );
    }

    // 专注链：会话、预约、节点、链记录与同步来源都是“记录”，整体清空；
    // 下必为例只删已软删除的条目，有效规则与信号（chain_signals）保留。
    for (final table in const [
      'focus_sessions',
      'focus_appointments',
      'focus_nodes',
      'focus_chain_records',
      'appointment_chain_records',
      'focus_sync_sources',
    ]) {
      await database.customStatement(
        'DELETE FROM "${codec.quoteIdentifier(table)}" WHERE user_id = ?',
        [userId],
      );
    }
    await database.customStatement(
      'DELETE FROM focus_precedent_rules '
      'WHERE user_id = ? AND deleted_at IS NOT NULL',
      [userId],
    );

    // 目标与任务：删除软删除的行，以及归属已删除目标（或目标已不存在）的
    // 孤儿任务。目标本身连同置顶与排序保留，保留任务只把完成状态与进度归零。
    await database.customStatement(
      'DELETE FROM local_tasks WHERE user_id = ? AND deleted_at IS NOT NULL',
      [userId],
    );
    await database.customStatement(
      'DELETE FROM local_goals WHERE user_id = ? AND deleted_at IS NOT NULL',
      [userId],
    );
    await database.customStatement(
      'DELETE FROM local_tasks WHERE user_id = ? AND goal_id NOT IN ('
      'SELECT id FROM local_goals WHERE user_id = ?)',
      [userId, userId],
    );
    await database.customStatement(
      'UPDATE local_tasks SET is_complete = 0, focus_progress_seconds = 0, '
      'updated_at = ? WHERE user_id = ?',
      [timestamp, userId],
    );

    // 日程：自有日程、重复规则与导入副本全部清空；日历来源（本机日历映射与
    // 勾选状态）保留，重新导入时不必再走一次授权。
    for (final table in const [
      'local_schedules',
      'local_schedule_recurrences',
      'local_calendar_blocks',
      // v7 的随手记属于运行期记录，与日程同口径整表清空。
      'local_quick_notes',
    ]) {
      await database.customStatement(
        'DELETE FROM "${codec.quoteIdentifier(table)}" WHERE user_id = ?',
        [userId],
      );
    }
  }

  Future<bool> _hasUnfinishedFlow() async {
    final appointments = await database
        .customSelect(
          'SELECT 1 FROM focus_appointments WHERE user_id = ? AND status = ? LIMIT 1',
          variables: [
            drift.Variable<String>(userId),
            drift.Variable<String>('active'),
          ],
        )
        .get();
    if (appointments.isNotEmpty) return true;
    final sessions = await database
        .customSelect(
          'SELECT 1 FROM focus_sessions WHERE user_id = ? AND status IN (?, ?) LIMIT 1',
          variables: [
            drift.Variable<String>(userId),
            drift.Variable<String>('active'),
            drift.Variable<String>('paused'),
          ],
        )
        .get();
    return sessions.isNotEmpty;
  }

  Future<String> resolveDeviceId() async {
    if (deviceIdLoader case final loader?) return loader();
    return _getDeviceId();
  }

  Future<String> _getDeviceId() async {
    if (deviceId case final provided?) return provided;
    final existing = await (database.select(
      database.focusSourceDevices,
    )..where((row) => row.userId.equals(userId))).getSingleOrNull();
    if (existing != null) return existing.deviceId;
    final generated = const Uuid().v4();
    await database
        .into(database.focusSourceDevices)
        .insertOnConflictUpdate(
          FocusSourceDevicesCompanion.insert(
            userId: userId,
            deviceId: generated,
          ),
        );
    return generated;
  }
}
