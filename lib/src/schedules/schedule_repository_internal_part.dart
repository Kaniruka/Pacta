part of 'schedule_repository.dart';

extension _ScheduleInternal on LocalScheduleRepository {
  Future<Schedule> _findSchedule(String scheduleId) async {
    final row =
        await (database.select(database.localSchedules)
              ..where((schedule) => schedule.userId.equals(userId))
              ..where((schedule) => schedule.id.equals(scheduleId)))
            .getSingleOrNull();
    if (row == null) throw StateError('日程不存在或已不属于当前用户。');
    return _scheduleFromRow(row);
  }

  /// Keeps identity, completion state and provenance; only the editable fields
  /// change. Provenance must survive an edit so a later import can still skip
  /// the original source occurrence.
  Schedule _replaceFields(
    Schedule existing, {
    required String title,
    required String notes,
    required ScheduleWindow window,
    required String? taskId,
    String? nationalFocusCardId,
    bool clearNationalFocusCardId = false,
  }) {
    return existing.copyWith(
      title: title,
      notes: notes,
      startsAt: window.startsAt,
      endsAt: window.endsAt,
      allDay: window.allDay,
      allDayStartDate: window.allDayStartDate,
      allDayEndDateExclusive: window.allDayEndDateExclusive,
      taskId: taskId,
      clearTaskId: taskId == null,
      nationalFocusCardId: nationalFocusCardId,
      clearNationalFocusCardId: clearNationalFocusCardId,
      updatedAt: _nextTimestamp(existing.updatedAt),
    );
  }

  Future<void> _saveSchedule(Schedule schedule) async {
    await database
        .into(database.localSchedules)
        .insertOnConflictUpdate(
          LocalSchedulesCompanion.insert(
            userId: userId,
            id: schedule.id,
            title: schedule.title,
            notes: Value(schedule.notes),
            startsAt: schedule.startsAt.toUtc(),
            endsAt: schedule.endsAt.toUtc(),
            allDay: Value(schedule.allDay),
            allDayStartDate: Value(schedule.allDayStartDate),
            allDayEndDateExclusive: Value(schedule.allDayEndDateExclusive),
            isCompleted: Value(schedule.isCompleted),
            completedAt: Value(schedule.completedAt),
            taskId: Value(schedule.taskId),
            nationalFocusCardId: Value(schedule.nationalFocusCardId),
            reminderMinutesBefore: Value(schedule.reminderMinutesBefore),
            origin: Value(schedule.origin.storageValue),
            sourceIds: Value(jsonEncode(schedule.sourceIds)),
            sourceNames: Value(jsonEncode(schedule.sourceNames)),
            sourceEventId: Value(schedule.sourceEventId),
            occurrenceId: Value(schedule.occurrenceId),
            eventIdentity: Value(schedule.eventIdentity),
            recurrenceId: Value(schedule.recurrenceId),
            recurrenceSeriesId: Value(schedule.recurrenceSeriesId),
            recurrenceDate: Value(schedule.recurrenceDate),
            recurrenceTimeZoneId: Value(schedule.recurrenceTimeZoneId),
            recurrenceStartMinutes: Value(schedule.recurrenceStartMinutes),
            isRecurrenceException: Value(schedule.isRecurrenceException),
            isRecurrenceCancelled: Value(schedule.isRecurrenceCancelled),
            createdAt: schedule.createdAt.toUtc(),
            updatedAt: schedule.updatedAt.toUtc(),
          ),
        );
  }

  Schedule _scheduleFromRow(LocalSchedule row) => Schedule(
    id: row.id,
    title: row.title,
    notes: row.notes,
    startsAt: row.startsAt.toUtc(),
    endsAt: row.endsAt.toUtc(),
    allDay: row.allDay,
    allDayStartDate: row.allDayStartDate,
    allDayEndDateExclusive: row.allDayEndDateExclusive,
    isCompleted: row.isCompleted,
    completedAt: row.completedAt?.toUtc(),
    taskId: row.taskId,
    nationalFocusCardId: row.nationalFocusCardId,
    reminderMinutesBefore: row.reminderMinutesBefore,
    origin: ScheduleOrigin.fromStorage(row.origin),
    sourceIds: _decodeStrings(row.sourceIds),
    sourceNames: _decodeStrings(row.sourceNames),
    sourceEventId: row.sourceEventId,
    occurrenceId: row.occurrenceId,
    eventIdentity: row.eventIdentity,
    recurrenceId: row.recurrenceId,
    recurrenceSeriesId: row.recurrenceSeriesId,
    recurrenceDate: row.recurrenceDate,
    recurrenceTimeZoneId: row.recurrenceTimeZoneId,
    recurrenceStartMinutes: row.recurrenceStartMinutes,
    isRecurrenceException: row.isRecurrenceException,
    isRecurrenceCancelled: row.isRecurrenceCancelled,
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );

  Future<ScheduleRepeatRule?> _findRule(String ruleId) async {
    final row =
        await (database.select(database.localScheduleRecurrences)
              ..where((rule) => rule.userId.equals(userId))
              ..where((rule) => rule.id.equals(ruleId)))
            .getSingleOrNull();
    if (row == null) return null;
    return _ruleFromRow(row);
  }

  /// 规则此刻是否仍属于本账号。
  ///
  /// 展开只在事务里读写，事务本身已经排除了交错；这一步是写入前的最后一道
  /// 身份检查，让"给已被整份替换掉的旧规则补实例"在结构上不可能发生。
  Future<bool> _ruleExists(String ruleId) async {
    final row =
        await (database.select(database.localScheduleRecurrences)
              ..where((rule) => rule.userId.equals(userId))
              ..where((rule) => rule.id.equals(ruleId)))
            .getSingleOrNull();
    return row != null;
  }

  ScheduleRepeatRule _ruleFromRow(LocalScheduleRecurrence row) =>
      ScheduleRepeatRule(
        id: row.id,
        frequency: ScheduleRepeatFrequency.fromStorage(row.frequency),
        weekdays: {
          for (final value in _decodeIntegers(row.weekdays))
            if (value >= DateTime.monday && value <= DateTime.sunday) value,
        },
        firstDate: row.firstDate,
        endDate: row.endDate,
        timeZoneId: row.timeZoneId,
        allDay: row.allDay,
        startMinutesOfDay: row.startMinutesOfDay,
        durationMinutes: row.durationMinutes,
        daySpan: row.daySpan,
        shiftDays: row.shiftDays,
        title: row.title,
        notes: row.notes,
        taskId: row.taskId,
        nationalFocusCardId: row.nationalFocusCardId,
        reminderMinutesBefore: row.reminderMinutesBefore,
      );

  List<int> _decodeIntegers(String encoded) {
    final decoded = jsonDecode(encoded);
    if (decoded is! List) return const [];
    return [
      for (final value in decoded)
        if (value is int) value,
    ];
  }

  Future<void> _saveRule(ScheduleRepeatRule rule, DateTime timestamp) async {
    await database
        .into(database.localScheduleRecurrences)
        .insertOnConflictUpdate(
          LocalScheduleRecurrencesCompanion.insert(
            userId: userId,
            id: rule.id,
            frequency: rule.frequency.storageValue,
            weekdays: Value(jsonEncode(rule.weekdays.toList()..sort())),
            firstDate: rule.firstDate,
            endDate: Value(rule.endDate),
            timeZoneId: rule.timeZoneId,
            allDay: Value(rule.allDay),
            startMinutesOfDay: Value(rule.startMinutesOfDay),
            durationMinutes: Value(rule.durationMinutes),
            daySpan: Value(rule.daySpan),
            shiftDays: Value(rule.shiftDays),
            title: Value(rule.title),
            notes: Value(rule.notes),
            taskId: Value(rule.taskId),
            nationalFocusCardId: Value(rule.nationalFocusCardId),
            reminderMinutesBefore: Value(rule.reminderMinutesBefore),
            createdAt: timestamp,
            updatedAt: timestamp,
          ),
        );
  }

  Future<void> _assignRowToRule(String rowId, ScheduleRepeatRule rule) async {
    await (database.update(database.localSchedules)
          ..where((row) => row.userId.equals(userId))
          ..where((row) => row.id.equals(rowId)))
        .write(
          LocalSchedulesCompanion(
            recurrenceId: Value(rule.id),
            recurrenceTimeZoneId: Value(rule.timeZoneId),
          ),
        );
  }

  Future<void> _deleteScheduleRows(Iterable<String> rowIds) async {
    final ids = rowIds.toList();
    if (ids.isEmpty) return;
    await (database.delete(database.localSchedules)
          ..where((row) => row.userId.equals(userId))
          ..where((row) => row.id.isIn(ids)))
        .go();
  }

  Future<int> _rowCountForRule(String ruleId) async {
    final rows =
        await (database.select(database.localSchedules)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.recurrenceId.equals(ruleId)))
            .get();
    return rows.length;
  }

  Future<void> _deleteRule(String ruleId) async {
    await (database.delete(database.localScheduleRecurrences)
          ..where((rule) => rule.userId.equals(userId))
          ..where((rule) => rule.id.equals(ruleId)))
        .go();
  }

  /// 系列级结束日期：任一分段不结束则整条系列不结束，否则取最后分段的可见
  /// 结束日期。规则结束日期在可见日期域，可直接比较 ISO 日历日。
  String? _seriesEndDate(Iterable<ScheduleRepeatRule> rules) {
    String? latest;
    for (final rule in rules) {
      final end = rule.endDate;
      if (end == null) return null;
      if (latest == null || end.compareTo(latest) > 0) latest = end;
    }
    return latest;
  }

  /// 系列存活规则按 id 建索引，并以调用方刚读到的当前规则覆盖同 id 条目。
  Map<String, ScheduleRepeatRule> _rulesByIdWith(
    Iterable<ScheduleRepeatRule> seriesRules,
    ScheduleRepeatRule current,
  ) => {
    for (final seriesRule in seriesRules) seriesRule.id: seriesRule,
    current.id: current,
  };

  String _horizonEndDate(ScheduleRepeatRule rule) {
    final first = parseRecurrenceDate(rule.firstDate, '首日');
    final horizon = formatRecurrenceDate(
      DateTime.utc(
        first.year,
        first.month,
        first.day + recurrenceMaterializationHorizonDays - 1,
      ),
    );
    final end = rule.endDate;
    if (end != null && end.compareTo(horizon) < 0) return end;
    return horizon;
  }

  DateTime _zoneDate(DateTime instant, tz.Location location) {
    final local = tz.TZDateTime.from(instant.toUtc(), location);
    return DateTime.utc(local.year, local.month, local.day);
  }

  Future<({Set<String> identities, Set<String> visibleDates})>
  _existingSeriesOccupancy(String seriesId, String timeZoneId) async {
    final rows =
        await (database.select(database.localSchedules)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.recurrenceSeriesId.equals(seriesId)))
            .get();
    final location = PactaTimeZones.location(timeZoneId);
    final identities = <String>{};
    final visibleDates = <String>{};
    for (final row in rows) {
      final identity = row.recurrenceDate;
      if (identity != null) identities.add(identity);
      if (row.isRecurrenceCancelled) continue;
      final visible = row.allDay && row.allDayStartDate != null
          ? row.allDayStartDate!
          : formatRecurrenceDate(_zoneDate(row.startsAt, location));
      visibleDates.add(visible);
    }
    return (identities: identities, visibleDates: visibleDates);
  }

  /// 把新规则的可见区间按历史规则占用的日期切成互不重叠的分段；若新首日
  /// 恰与历史日期重合，先保留目标实例当天的单日段，再跳过历史区间继续。
  List<({String start, String? end})> _newRuleSegmentsExcluding({
    required String start,
    required String? end,
    required List<({String start, String end})> excluded,
  }) {
    if (excluded.isEmpty) return [(start: start, end: end)];
    final sorted = [...excluded]..sort((a, b) => a.start.compareTo(b.start));
    final segments = <({String start, String? end})>[];
    var cursor = start;
    for (final range in sorted) {
      if (end != null && cursor.compareTo(end) > 0) break;
      if (range.end.compareTo(cursor) < 0) continue;
      if (range.start.compareTo(cursor) <= 0) {
        if (cursor == start && segments.isEmpty) {
          segments.add((start: cursor, end: cursor));
        }
        cursor = shiftRecurrenceDate(range.end, 1);
        continue;
      }
      if (end != null && range.start.compareTo(end) > 0) break;
      segments.add((start: cursor, end: shiftRecurrenceDate(range.start, -1)));
      cursor = shiftRecurrenceDate(range.end, 1);
    }
    if (end == null || cursor.compareTo(end) <= 0) {
      segments.add((start: cursor, end: end));
    }
    return segments;
  }

  /// 该系列仍存活的规则：由实例携带的规则归属反查，规则本身不带系列列。
  Future<List<ScheduleRepeatRule>> _rulesForSeries(String seriesId) async {
    final rows =
        await (database.select(database.localSchedules)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.recurrenceSeriesId.equals(seriesId)))
            .get();
    final ruleIds = {
      for (final row in rows)
        if (row.recurrenceId != null) row.recurrenceId!,
    };
    if (ruleIds.isEmpty) return const [];
    return [
      for (final rule in await getRecurrenceRulesImpl())
        if (ruleIds.contains(rule.id)) rule,
    ];
  }

  Future<List<Schedule>> _seriesRows(String seriesId) async {
    final rows =
        await (database.select(database.localSchedules)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.recurrenceSeriesId.equals(seriesId)))
            .get();
    return [for (final row in rows) _scheduleFromRow(row)];
  }

  /// 该规则当前拥有实例时使用的稳定系列身份。
  ///
  /// "本次及以后"截断后新规则会接手原有实例，它们仍带着原系列身份；按系列
  /// 身份去重才能既不重复生成、也不把 UUID 当成标题。没有任何行引用的孤儿
  /// 规则返回 null，由调用方跳过，避免懒展开给它另起一整套系列。
  Future<String?> _seriesIdForRule(String ruleId) async {
    final row =
        await (database.select(database.localSchedules)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.recurrenceId.equals(ruleId))
              ..orderBy([(row) => OrderingTerm(expression: row.startsAt)])
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;
    return row.recurrenceSeriesId ?? ruleId;
  }

  /// 规则自己的内容模板。
  ///
  /// 模板随规则持久化：按范围补齐的实例只从所属规则取内容，"仅本次"例外
  /// 与更早的其它分段都不会污染它。只有模板列出现之前创建的旧规则才回退到
  /// 该系列最早的非例外实例。
  Future<
    ({String title, String notes, String? taskId, String? nationalFocusCardId})?
  >
  _ruleTemplate(ScheduleRepeatRule rule, String seriesId) async {
    if (rule.title.trim().isNotEmpty) {
      return (
        title: rule.title,
        notes: rule.notes,
        taskId: rule.taskId,
        nationalFocusCardId: rule.nationalFocusCardId,
      );
    }
    return _seriesTemplate(seriesId);
  }

  /// 旧规则的兜底模板：该系列最早的一条**非例外**实例。
  ///
  /// 例外实例承载的是用户对某一次的改写，不能当作后续实例的模板。
  Future<
    ({String title, String notes, String? taskId, String? nationalFocusCardId})?
  >
  _seriesTemplate(String seriesId) async {
    final row =
        await (database.select(database.localSchedules)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.recurrenceSeriesId.equals(seriesId))
              ..where((row) => row.isRecurrenceException.equals(false))
              ..orderBy([(row) => OrderingTerm(expression: row.startsAt)])
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;
    return (
      title: row.title,
      notes: row.notes,
      taskId: row.taskId,
      nationalFocusCardId: row.nationalFocusCardId,
    );
  }

  Future<List<Schedule>> _materializeRule({
    required ScheduleRepeatRule rule,
    required String seriesId,
    required String fromDate,
    required String toDate,
  }) async {
    if (!await _ruleExists(rule.id)) return const [];
    final startDate = fromDate.compareTo(rule.firstDate) < 0
        ? rule.firstDate
        : fromDate;
    // 范围整体落在规则开始之前（或结束之后）时没有实例可补：返回空集合，
    // 而不是把反向区间交给严格的日历展开去拒绝。
    if (startDate.compareTo(toDate) > 0) return const [];
    final dates = expandOccurrenceDates(
      rule,
      fromDate: startDate,
      toDate: toDate,
    );
    if (dates.isEmpty) return const [];
    final resolved = await _ruleTemplate(rule, seriesId);
    if (resolved == null) return const [];
    final occupancy = await _existingSeriesOccupancy(seriesId, rule.timeZoneId);
    final created = <Schedule>[];
    for (final date in dates) {
      // 稳定身份 = 可见日期 - 改期位移；去重、取消与例外都按它对齐。
      final occurrenceDate = shiftRecurrenceDate(date, -rule.shiftDays);
      if (occupancy.identities.contains(occurrenceDate) ||
          occupancy.visibleDates.contains(date)) {
        continue;
      }
      final window = resolveOccurrenceWindow(rule, date);
      final timestamp = _nextTimestamp();
      final schedule = Schedule(
        id: _uuid.v4(),
        title: resolved.title,
        notes: resolved.notes,
        startsAt: window.startsAt,
        endsAt: window.endsAt,
        allDay: window.allDay,
        allDayStartDate: window.allDayStartDate,
        allDayEndDateExclusive: window.allDayEndDateExclusive,
        taskId: resolved.taskId,
        nationalFocusCardId: resolved.nationalFocusCardId,
        reminderMinutesBefore: rule.reminderMinutesBefore,
        recurrenceId: rule.id,
        recurrenceSeriesId: seriesId,
        recurrenceDate: occurrenceDate,
        recurrenceTimeZoneId: rule.timeZoneId,
        recurrenceStartMinutes: rule.allDay ? null : rule.startMinutesOfDay,
        createdAt: timestamp,
        updatedAt: timestamp,
      );
      await _saveSchedule(schedule);
      created.add(schedule);
    }
    return created;
  }

  List<String> _decodeStrings(String encoded) {
    final decoded = jsonDecode(encoded);
    if (decoded is! List) return const [];
    return [
      for (final value in decoded)
        if (value is String && value.isNotEmpty) value,
    ];
  }

  String _requiredTitle(String title) {
    final normalized = title.trim();
    if (normalized.isEmpty) throw ArgumentError('日程名称不能为空。');
    return normalized;
  }

  ScheduleWindow _validateWindow(ScheduleWindow window) {
    if (!window.endsAt.isAfter(window.startsAt)) {
      throw ArgumentError('日程结束时间必须晚于开始时间。');
    }
    if (window.allDay &&
        (window.allDayStartDate == null ||
            window.allDayEndDateExclusive == null)) {
      throw ArgumentError('全天日程必须提供日期范围。');
    }
    return window;
  }

  /// 校验关联任务。
  ///
  /// [retainedTaskId] 是这条日程改动前已有的关联：任务被删后，只要用户没有
  /// 改选关联，重复项仍可编辑标题/时间/提醒；但新选一个已删除或不属于当前
  /// 用户的任务一律拒绝，避免新建悬空引用。
  Future<String?> _requiredTaskId(
    String? taskId, {
    String? retainedTaskId,
  }) async {
    final normalized = taskId?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    final row =
        await (database.select(database.localTasks)
              ..where((task) => task.userId.equals(userId))
              ..where((task) => task.id.equals(normalized)))
            .getSingleOrNull();
    if (row == null) throw StateError('任务不存在或已删除。');
    if (row.deletedAt != null && normalized != retainedTaskId) {
      throw StateError('任务不存在或已删除。');
    }
    return normalized;
  }

  /// 关联目标互斥的前置判定。
  ///
  /// 放在两次存在性查询之前：[taskId] 与 [cardId] 同时给出时，用户真正需要
  /// 知道的是"一条安排只能挂一个上层目标"，而不是先被告知某个 id 不存在。
  void _assertSingleLink({String? taskId, String? cardId}) {
    final hasTask = taskId != null && taskId.trim().isNotEmpty;
    final hasCard = cardId != null && cardId.trim().isNotEmpty;
    if (hasTask && hasCard) {
      throw StateError('一次安排只能关联任务或国策卡其中之一。');
    }
  }

  /// 校验并归一化关联国策卡 id。
  ///
  /// 与 [_requiredTaskId] 同一套语义：卡片必须属于当前账号；软删除的卡片只
  /// 在「原本就关联着它」时才允许保留，避免用户编辑别的字段时被一张已删除
  /// 的卡卡住，同时也不让新关联指向已删除的卡。硬删除的卡在库里已经没有行，
  /// 此时**即使身份未变也返回 null**：悬空 id 一旦写回，导出快照会被
  /// 引用校验（及服务端 PT426）整体拒绝，之后每次上传都无法成功；界面上
  /// 看到的旧关联（例如缓存的卡片列表还没刷新）也必须在这里被规范化掉。
  ///
  /// 关联任务与关联国策卡互斥：两者同时存在时直接拒绝，不静默丢弃其中一个。
  /// 这个判定先于任何一次存在性查询，两个参数都填错时先报互斥，语义更直接。
  Future<String?> _requiredNationalFocusCardId(
    String? cardId, {
    String? taskId,
    String? retainedCardId,
  }) async {
    final normalized = cardId?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    if (taskId != null) {
      throw StateError('一次安排只能关联任务或国策卡其中之一。');
    }
    final row =
        await (database.select(database.localNationalFocusCards)
              ..where((card) => card.userId.equals(userId))
              ..where((card) => card.id.equals(normalized)))
            .getSingleOrNull();
    if (row == null) {
      if (normalized == retainedCardId) return null;
      throw StateError('国策卡不存在或已删除。');
    }
    if (row.deletedAt != null && normalized != retainedCardId) {
      throw StateError('国策卡不存在或已删除。');
    }
    return normalized;
  }

  DateTime _nextTimestamp([DateTime? previous]) {
    final candidate = _now().toUtc();
    final second = DateTime.fromMillisecondsSinceEpoch(
      candidate.millisecondsSinceEpoch - candidate.millisecond,
      isUtc: true,
    );
    if (previous == null) return second;
    final previousUtc = previous.toUtc();
    return second.isAfter(previousUtc)
        ? second
        : previousUtc.add(const Duration(seconds: 1));
  }
}
