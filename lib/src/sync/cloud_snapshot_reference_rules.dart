import 'dart:convert';

import '../schedules/schedule_models.dart';
import '../schedules/schedule_repeat.dart';
import '../time/pacta_time_zones.dart';

part 'cloud_snapshot_reference_rules_v7_part.dart';

/// 快照时间戳列的可接受区间（Unix 秒）：1970-01-01 起，到 9999-12-31 止。
///
/// SQLite 里日期列是整数秒；超出这个区间的值无法还原成公历时间，会在恢复
/// 后把 DateTime 构造炸掉，因此在写入本机之前就整体拒绝。
const int _minSnapshotTimestampSeconds = 0;
const int _maxSnapshotTimestampSeconds = 253402300799;

/// Shape and cross-reference rules for a downloaded snapshot payload.
///
/// Pure over the parsed table rows: the caller resolves column names and value
/// types before handing the rows here, so these rules stay an in-process unit
/// test surface with no database behind them.
class CloudSnapshotReferenceRules {
  Future<void> validateReferences(
    Map<String, List<Map<String, Object?>>> tables,
  ) async {
    Set<Object?> ids(String table) => {
      for (final row in tables[table]!) row['id'],
    };
    final goalIds = ids('local_goals');
    final taskIds = ids('local_tasks');
    final cardIds = ids('local_national_focus_cards');
    final groupIds = ids('local_national_focus_groups');
    final sessionIds = ids('focus_sessions');
    final appointmentIds = ids('focus_appointments');
    final sourceIds = {
      for (final row in tables['local_calendar_sources']!) row['source_id'],
    };
    void requireReference(bool valid, String label) {
      if (!valid) throw StateError('Snapshot contains an unknown $label.');
    }

    // v5 的结构规则：不是“找不到引用”，而是形状本身不成立。单独给出中文
    // 消息，恢复失败时用户能看出是国策组结构坏了。
    void requireRule(bool valid, String message) {
      if (!valid) throw StateError(message);
    }

    for (final row in tables['local_tasks']!) {
      requireReference(goalIds.contains(row['goal_id']), 'Goal reference');
    }
    for (final table in const [
      'local_national_focus_strengthening_levels',
      'local_national_focus_failures',
    ]) {
      for (final row in tables[table]!) {
        requireReference(
          cardIds.contains(row['card_id']),
          'National Focus card reference',
        );
      }
    }
    for (final row in tables['local_national_focus_cards']!) {
      final name = row['name'];
      requireReference(
        name is String && name.trim().isNotEmpty,
        'National Focus card name',
      );
      // 自定义图标键可为 null；有值时必须是已去首尾空白的非空字符串，
      // 否则跨端会同步出一个渲染端无法解析、又永远清不掉的脏键。
      final iconKey = row['icon_key'];
      requireReference(
        iconKey == null ||
            (iconKey is String &&
                iconKey.isNotEmpty &&
                iconKey == iconKey.trim()),
        'National Focus card icon key',
      );
      final parentId = row['parent_id'];
      if (parentId != null) {
        requireReference(cardIds.contains(parentId), 'parent card reference');
      }
      // v5：组成员 / 组下游 / 组归因三列。值只能是 null 或已去首尾空白的
      // 非空字符串；非空 group_id 的卡是组内单层原子成员（没有私有父节点，
      // 也不挂在组下），parent_id 与 parent_group_id 互斥，两条熄灭归因也
      // 互斥——同一次熄灭不可能既归因于卡片又归因于组。
      final groupId = row['group_id'];
      requireRule(
        groupId == null ||
            (groupId is String &&
                groupId.isNotEmpty &&
                groupId == groupId.trim()),
        '快照中的国策组引用格式无效，已整体拒绝；请重新上传完整快照。',
      );
      if (groupId != null) {
        requireReference(groupIds.contains(groupId), 'group reference');
        requireRule(
          parentId == null &&
              row['parent_group_id'] == null &&
              row['is_in_tree'] == 1,
          '快照里的国策组成员不是树上的单层原子卡，已整体拒绝；'
          '请重新上传完整快照。',
        );
      }
      final parentGroupId = row['parent_group_id'];
      requireRule(
        parentGroupId == null ||
            (parentGroupId is String &&
                parentGroupId.isNotEmpty &&
                parentGroupId == parentGroupId.trim()),
        '快照中的父国策组引用格式无效，已整体拒绝；请重新上传完整快照。',
      );
      if (parentGroupId != null) {
        requireReference(
          groupIds.contains(parentGroupId),
          'parent group reference',
        );
        requireRule(
          parentId == null,
          '快照里的国策卡同时挂在卡片与国策组下，已整体拒绝；'
          '请重新上传完整快照。',
        );
      }
      final cascadeSourceGroupId = row['cascade_source_group_id'];
      requireRule(
        cascadeSourceGroupId == null ||
            (cascadeSourceGroupId is String &&
                cascadeSourceGroupId.isNotEmpty &&
                cascadeSourceGroupId == cascadeSourceGroupId.trim()),
        '快照中的国策组熄灭归因格式无效，已整体拒绝；请重新上传完整快照。',
      );
      if (cascadeSourceGroupId != null) {
        requireRule(
          row['cascade_source_card_id'] == null,
          '快照里的熄灭归因同时指向卡片与国策组，已整体拒绝；'
          '请重新上传完整快照。',
        );
      }
    }
    for (final row in tables['local_national_focus_groups']!) {
      final groupId = row['id'];
      requireRule(
        groupId is String && groupId.trim().isNotEmpty,
        '快照里的国策组缺少标识，已整体拒绝；请重新上传完整快照。',
      );
      final name = row['name'];
      requireRule(
        name is String && name.trim().isNotEmpty,
        '快照里的国策组名称为空，已整体拒绝；请重新上传完整快照。',
      );
      final iconKey = row['icon_key'];
      requireRule(
        iconKey == null ||
            (iconKey is String &&
                iconKey.isNotEmpty &&
                iconKey == iconKey.trim()),
        '快照里的国策组图标键无效，已整体拒绝；请重新上传完整快照。',
      );
      final allowedFailures = row['allowed_failures'];
      requireRule(
        allowedFailures is int && allowedFailures >= 0,
        '快照里的国策组容错项数为负，已整体拒绝；请重新上传完整快照。',
      );
      final parentCardId = row['parent_card_id'];
      final parentGroupId = row['parent_group_id'];
      requireRule(
        parentCardId == null || parentGroupId == null,
        '快照里的国策组同时挂在卡片与国策组下，已整体拒绝；'
        '请重新上传完整快照。',
      );
      if (parentCardId != null) {
        requireReference(cardIds.contains(parentCardId), 'group parent card');
      }
      if (parentGroupId != null) {
        requireReference(
          groupIds.contains(parentGroupId),
          'group parent group',
        );
      }
    }
    // v6：卡片编辑历史。纯追加的记录表，逐字段成立才写回本机；任何一条
    // 形状不成立都整体拒绝，避免把无法解释的历史同步到别的设备。
    for (final row in tables['local_national_focus_card_edits']!) {
      final editId = row['id'];
      requireRule(
        editId is String && editId.trim().isNotEmpty,
        '快照里的国策卡编辑记录缺少标识，已整体拒绝；请重新上传完整快照。',
      );
      final editOwner = row['user_id'];
      requireRule(
        editOwner is String && editOwner.isNotEmpty,
        '快照里的国策卡编辑记录缺少归属账号，已整体拒绝；请重新上传完整快照。',
      );
      final editCardId = row['card_id'];
      requireRule(
        editCardId is String && editCardId.isNotEmpty,
        '快照里的国策卡编辑记录缺少卡片标识，已整体拒绝；请重新上传完整快照。',
      );
      requireReference(
        cardIds.contains(editCardId),
        'National Focus card edit reference',
      );
      // 来源只有本机界面与 MCP 两条写入路径；其它值无法解释这次改动是谁做的。
      final editSource = row['source'];
      requireRule(
        editSource == 'app' || editSource == 'mcp',
        '快照里的国策卡编辑来源不是 app 或 mcp，已整体拒绝；请重新上传完整快照。',
      );
      final editOperation = row['operation'];
      requireRule(
        editOperation is String && editOperation.trim().isNotEmpty,
        '快照里的国策卡编辑操作名为空，已整体拒绝；请重新上传完整快照。',
      );
      final editName = row['name'];
      requireRule(
        editName is String && editName.trim().isNotEmpty,
        '快照里的国策卡编辑记录卡名为空，已整体拒绝；请重新上传完整快照。',
      );
      final editAction = row['action'];
      requireRule(
        editAction is String && editAction.trim().isNotEmpty,
        '快照里的国策卡编辑记录行动内容为空，已整体拒绝；请重新上传完整快照。',
      );
      // 时间列在 SQLite 里是 Unix 秒；只接受能还原成公历时间的整数。
      final editedAt = row['edited_at'];
      requireRule(
        editedAt is int &&
            editedAt >= _minSnapshotTimestampSeconds &&
            editedAt <= _maxSnapshotTimestampSeconds,
        '快照里的国策卡编辑时间不是合法时间戳，已整体拒绝；请重新上传完整快照。',
      );
      // 强化等级与卡片主表同一契约：null 或 1..5。
      final editLevel = row['active_strengthening_level'];
      requireRule(
        editLevel == null ||
            (editLevel is int && editLevel >= 1 && editLevel <= 5),
        '快照里的国策卡编辑强化等级越界，已整体拒绝；请重新上传完整快照。',
      );
      requireRule(
        isJsonArray(row['strengthening_levels_json']),
        '快照里的国策卡编辑强化等级内容不是 JSON 数组，已整体拒绝；'
        '请重新上传完整快照。',
      );
      requireRule(
        isJsonArray(row['changed_fields_json']),
        '快照里的国策卡编辑改动字段不是 JSON 数组，已整体拒绝；'
        '请重新上传完整快照。',
      );
    }
    _requireV7Rows(tables, cardIds, requireRule, requireReference);
    // 失败记录冻结的是 v5 的整棵树对象：{"cards": [...], "groups": [...]}。
    // 裸数组是已废弃的 v4 形状，按脏数据整体拒绝，不做兼容读取。
    for (final row in tables['local_national_focus_failures']!) {
      requireRule(
        isNationalFocusTreeSnapshot(row['tree_snapshot']),
        '快照里的国策失败树快照不是 v5 结构，已整体拒绝；'
        '请重新上传完整快照。',
      );
    }
    for (final row in tables['focus_appointments']!) {
      requireReference(
        taskIds.contains(row['task_id']),
        'appointment Task reference',
      );
    }
    for (final row in tables['focus_sessions']!) {
      requireReference(
        taskIds.contains(row['task_id']),
        'Session Task reference',
      );
      final appointmentId = row['appointment_id'];
      if (appointmentId != null) {
        requireReference(
          appointmentIds.contains(appointmentId),
          'Appointment reference',
        );
      }
    }
    for (final row in tables['focus_nodes']!) {
      requireReference(
        sessionIds.contains(row['session_id']),
        'Focus Session reference',
      );
      requireReference(
        taskIds.contains(row['task_id']),
        'Focus Node Task reference',
      );
    }
    for (final row in tables['local_calendar_blocks']!) {
      requireReference(
        sourceIds.contains(row['source_id']),
        'calendar source reference',
      );
    }
    final recurrenceIds = <Object?>{
      for (final row in tables['local_schedule_recurrences']!) row['id'],
    };
    final ruleZones = <Object?, Object?>{
      for (final row in tables['local_schedule_recurrences']!)
        row['id']: row['time_zone_id'],
    };
    // 稳定身份（系列 + 原始发生日期）在一份载荷里必须唯一：同一期既是活实例
    // 又是墓碑会同时取消并展示它，恢复后无法解释。
    final occurrences = <String>{};
    for (final row in tables['local_schedule_recurrences']!) {
      final frequency = row['frequency'];
      final weekly = frequency == 'weekly';
      requireReference(
        frequency == 'daily' || weekly,
        'Schedule recurrence frequency',
      );
      final weekdays = decodeWeekdays(row['weekdays']);
      requireReference(weekdays != null, 'Schedule recurrence weekdays');
      requireReference(
        weekly ? weekdays!.isNotEmpty : weekdays!.isEmpty,
        'Schedule recurrence weekday set',
      );
      final firstDate = row['first_date'];
      requireReference(
        isCalendarDate(firstDate),
        'Schedule recurrence first date',
      );
      final endDate = row['end_date'];
      requireReference(
        endDate == null ||
            (isCalendarDate(endDate) &&
                (endDate as String).compareTo(firstDate as String) >= 0),
        'Schedule recurrence end date',
      );
      final zone = row['time_zone_id'];
      // 只接受客户端真正能展开的 IANA 时区：Mars/Olympus 这类字符串会让
      // getRecurrenceRules 在恢复后直接抛错，必须在替换本机数据之前整体拒绝。
      requireReference(
        zone is String && isSupportedTimeZone(zone),
        'Schedule recurrence time zone',
      );
      final shiftDays = row['shift_days'];
      requireReference(
        shiftDays is int && shiftDays.abs() <= maxRecurrenceShiftDays,
        'Schedule recurrence shift',
      );
      final ruleTitle = row['title'];
      requireReference(
        ruleTitle is String && ruleTitle.trim().isNotEmpty,
        'Schedule recurrence title',
      );
      requireReference(row['notes'] is String, 'Schedule recurrence notes');
      final ruleTaskId = row['task_id'];
      requireReference(
        ruleTaskId == null || taskIds.contains(ruleTaskId),
        'Schedule recurrence Task reference',
      );
      // v6：规则模板同样可以挂国策卡，契约与实例一致。
      requireNationalFocusCardLink(row, cardIds, requireRule, requireReference);
      // 规则模板的提醒偏移与普通实例共用同一契约：null 或 0..10080 分钟。
      // 类型（小数/字符串）与缺键已由 SQLite 列类型和严格列集合提前拒绝；
      // 这里补上范围，避免越界值在恢复后随懒展开扩散到实例。
      final ruleReminder = row['reminder_minutes_before'];
      if (ruleReminder != null) {
        requireReference(
          ruleReminder is int &&
              ruleReminder >= 0 &&
              ruleReminder <= maxScheduleReminderMinutesBefore,
          'Schedule recurrence reminder offset',
        );
      }
      final allDay = row['all_day'];
      requireReference(
        allDay == 0 || allDay == 1,
        'Schedule recurrence all-day',
      );
      final startMinutes = row['start_minutes_of_day'];
      final duration = row['duration_minutes'];
      final daySpan = row['day_span'];
      if (allDay == 1) {
        requireReference(
          daySpan is int && daySpan >= 1,
          'Schedule recurrence day span',
        );
      } else {
        requireReference(
          startMinutes is int && startMinutes >= 0 && startMinutes < 24 * 60,
          'Schedule recurrence start minute',
        );
        requireReference(
          duration is int && duration >= 1,
          'Schedule recurrence duration',
        );
      }
    }
    for (final row in tables['local_schedules']!) {
      final taskId = row['task_id'];
      if (taskId != null) {
        requireReference(taskIds.contains(taskId), 'Schedule Task reference');
      }
      // v6：日程可以改成挂国策卡。值只能是 null 或已去首尾空白的非空字符串，
      // 非空时必须指向本份载荷里的卡片，且与 task_id 互斥——一条日程不可能
      // 同时是一条任务和一张国策卡的执行项。
      requireNationalFocusCardLink(row, cardIds, requireRule, requireReference);
      final title = row['title'];
      requireReference(
        title is String && title.trim().isNotEmpty,
        'Schedule title',
      );
      final startsAt = row['starts_at'];
      final endsAt = row['ends_at'];
      requireReference(
        startsAt is int && endsAt is int && endsAt > startsAt,
        'Schedule time range',
      );
      if (row['all_day'] == 1) {
        final startDate = row['all_day_start_date'];
        final endDate = row['all_day_end_date_exclusive'];
        requireReference(
          startDate is String &&
              endDate is String &&
              endDate.compareTo(startDate) > 0,
          'Schedule all-day range',
        );
      }
      final reminder = row['reminder_minutes_before'];
      if (reminder != null) {
        requireReference(
          reminder is int && reminder >= 0 && reminder <= 7 * 24 * 60,
          'Schedule reminder offset',
        );
      }
      final origin = row['origin'];
      requireReference(
        origin is String &&
            ScheduleOrigin.values.any((known) => known.storageValue == origin),
        'Schedule origin',
      );
      final recurrenceId = row['recurrence_id'];
      final exception = row['is_recurrence_exception'];
      final cancelled = row['is_recurrence_cancelled'];
      requireReference(
        (exception == 0 || exception == 1) &&
            (cancelled == 0 || cancelled == 1),
        'Schedule recurrence flags',
      );
      if (recurrenceId == null) {
        // 非重复日程不能带重复领域的一半字段：宁可整体拒绝，也不接受
        // 归属不明、无法安全展开的实例。
        requireReference(
          row['recurrence_series_id'] == null &&
              row['recurrence_date'] == null &&
              row['recurrence_time_zone_id'] == null &&
              row['recurrence_start_minutes'] == null &&
              exception == 0 &&
              cancelled == 0,
          'Schedule recurrence linkage',
        );
        continue;
      }
      requireReference(recurrenceIds.contains(recurrenceId), 'recurrence rule');
      requireReference(
        row['recurrence_series_id'] is String &&
            (row['recurrence_series_id'] as String).trim().isNotEmpty,
        'Schedule recurrence series identity',
      );
      requireReference(
        isCalendarDate(row['recurrence_date']),
        'Schedule recurrence date',
      );
      final instanceZone = row['recurrence_time_zone_id'];
      requireReference(
        instanceZone is String &&
            isSupportedTimeZone(instanceZone) &&
            instanceZone == ruleZones[recurrenceId],
        'Schedule recurrence instance zone',
      );
      // 结构性键必须逐字段读取：字符串插值里的 `$row[...]` 只会插入整张
      // Map，再拼上字面方括号，不同 id 的重复身份因此逃过校验。
      final seriesKey = row['recurrence_series_id'];
      final identityKey = row['recurrence_date'];
      requireReference(
        occurrences.add('$seriesKey@$identityKey'),
        'Schedule recurrence identity',
      );
      final startMinutes = row['recurrence_start_minutes'];
      requireReference(
        startMinutes == null ||
            (startMinutes is int &&
                startMinutes >= 0 &&
                startMinutes < 24 * 60),
        'Schedule recurrence instance start minute',
      );
    }
  }

  /// v6 的国策卡链接契约：`national_focus_card_id` 只能是 null 或合法的
  /// 卡片引用，且与 `task_id` 互斥。
  ///
  /// 日程实例与重复规则模板共用这一份判断：两处写的是同一个业务字段，读回
  /// 时的可接受形状也必须一致，否则恢复后会得到"规则能挂、实例不能挂"的
  /// 半截数据。
  void requireNationalFocusCardLink(
    Map<String, Object?> row,
    Set<Object?> cardIds,
    void Function(bool valid, String message) requireRule,
    void Function(bool valid, String label) requireReference,
  ) {
    final cardId = row['national_focus_card_id'];
    requireRule(
      cardId == null ||
          (cardId is String && cardId.isNotEmpty && cardId == cardId.trim()),
      '快照中的国策卡日程引用格式无效，已整体拒绝；请重新上传完整快照。',
    );
    if (cardId == null) return;
    requireReference(cardIds.contains(cardId), 'National Focus schedule card');
    requireRule(row['task_id'] == null, '快照里的日程同时挂在任务与国策卡上，已整体拒绝；请重新上传完整快照。');
  }

  bool isCalendarDate(Object? value) {
    if (value is! String) return false;
    try {
      parseRecurrenceDate(value, '日期');
      return true;
    } on ArgumentError {
      return false;
    }
  }

  bool isSupportedTimeZone(Object? value) {
    if (value is! String || value.trim().isEmpty) return false;
    try {
      return PactaTimeZones.contains(value);
    } on Object {
      return false;
    }
  }

  /// JSON 数组文本：结构列（强化等级内容、改动字段）只接受可解析的数组。
  bool isJsonArray(Object? value) {
    if (value is! String) return false;
    final Object? decoded;
    try {
      decoded = jsonDecode(value);
    } on FormatException {
      return false;
    }
    return decoded is List;
  }

  /// 星期集合的存储形式：整数数组。非法内容返回 null，由调用方拒绝整份载荷。
  List<int>? decodeWeekdays(Object? value) {
    if (value is! String) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(value);
    } on FormatException {
      return null;
    }
    if (decoded is! List) return null;
    final weekdays = <int>[];
    for (final entry in decoded) {
      if (entry is! int || entry < DateTime.monday || entry > DateTime.sunday) {
        return null;
      }
      weekdays.add(entry);
    }
    return weekdays;
  }

  /// 失败记录冻结的树快照必须是 v5 对象：`cards` 与 `groups` 两个数组。
  ///
  /// 客户端写出的永远是 `{"cards": [...], "groups": [...]}`；v4 的裸数组
  /// 属于已废弃形状，按脏数据整体拒绝，不做兼容读取。
  bool isNationalFocusTreeSnapshot(Object? value) {
    if (value is! String) return false;
    final Object? decoded;
    try {
      decoded = jsonDecode(value);
    } on FormatException {
      return false;
    }
    if (decoded is! Map<String, dynamic>) return false;
    return decoded['cards'] is List && decoded['groups'] is List;
  }
}
