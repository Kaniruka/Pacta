part of 'schedule_repository.dart';

extension _ScheduleCrud on LocalScheduleRepository {
  Future<Schedule> createScheduleImpl(ScheduleDraft draft) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final title = _requiredTitle(draft.title);
    final window = _validateWindow(draft.window);
    _assertSingleLink(taskId: draft.taskId, cardId: draft.nationalFocusCardId);
    final taskId = await _requiredTaskId(draft.taskId);
    final cardId = await _requiredNationalFocusCardId(
      draft.nationalFocusCardId,
      taskId: taskId,
    );
    final timestamp = _nextTimestamp();
    final schedule = Schedule(
      id: _uuid.v4(),
      title: title,
      notes: draft.notes.trim(),
      startsAt: window.startsAt,
      endsAt: window.endsAt,
      allDay: window.allDay,
      allDayStartDate: window.allDayStartDate,
      allDayEndDateExclusive: window.allDayEndDateExclusive,
      taskId: taskId,
      nationalFocusCardId: cardId,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
    await _saveSchedule(schedule);
    _markPlanChanged();
    return schedule;
  }

  Future<Schedule> updateScheduleImpl(
    String scheduleId,
    ScheduleDraft draft,
  ) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final existing = await _findSchedule(scheduleId);
    final window = _validateWindow(draft.window);
    _assertSingleLink(taskId: draft.taskId, cardId: draft.nationalFocusCardId);
    // 原关联任务若已被删除（墓碑），未改动就保留链接身份；改指新任务仍要求
    // 目标存在且未删除，因此不会出现"新建链接到已删除任务"。
    final taskId = draft.taskId == existing.taskId
        ? existing.taskId
        : await _requiredTaskId(draft.taskId);
    final cardId = await _requiredNationalFocusCardId(
      draft.nationalFocusCardId,
      taskId: taskId,
      retainedCardId: existing.nationalFocusCardId,
    );
    final updated = _replaceFields(
      existing,
      title: _requiredTitle(draft.title),
      notes: draft.notes.trim(),
      window: window,
      taskId: taskId,
      nationalFocusCardId: cardId,
      clearNationalFocusCardId: cardId == null,
    );
    await _saveSchedule(updated);
    _markPlanChanged();
    return updated;
  }

  Future<Schedule> rescheduleScheduleImpl(
    String scheduleId,
    ScheduleWindow window,
  ) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final existing = await _findSchedule(scheduleId);
    final updated = _replaceFields(
      existing,
      title: existing.title,
      notes: existing.notes,
      window: _validateWindow(window),
      taskId: existing.taskId,
      nationalFocusCardId: existing.nationalFocusCardId,
    );
    await _saveSchedule(updated);
    _markPlanChanged();
    return updated;
  }

  Future<void> deleteScheduleImpl(String scheduleId) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final existing = await _findSchedule(scheduleId);
    if (existing.isRecurring) {
      // 重复实例保留墓碑：否则按范围展开会把它重新生成出来。
      await (database.update(database.localSchedules)
            ..where((row) => row.userId.equals(userId))
            ..where((row) => row.id.equals(scheduleId)))
          .write(
            LocalSchedulesCompanion(
              isRecurrenceCancelled: const Value(true),
              updatedAt: Value(_nextTimestamp(existing.updatedAt)),
            ),
          );
    } else {
      await (database.delete(database.localSchedules)
            ..where((row) => row.userId.equals(userId))
            ..where((row) => row.id.equals(scheduleId)))
          .go();
    }
    _markPlanChanged();
  }

  Future<Schedule> setScheduleCompletionImpl(
    String scheduleId, {
    required bool isCompleted,
  }) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final existing = await _findSchedule(scheduleId);
    if (existing.isCompleted == isCompleted) return existing;
    final completedAt = isCompleted ? _nextTimestamp(existing.updatedAt) : null;
    final updated = existing.copyWith(
      isCompleted: isCompleted,
      completedAt: completedAt,
      clearCompletedAt: !isCompleted,
      updatedAt: completedAt ?? _nextTimestamp(existing.updatedAt),
    );
    await _saveSchedule(updated);
    _markPlanChanged();
    return updated;
  }

  Future<Schedule> setScheduleReminderImpl(
    String scheduleId, {
    int? minutesBefore,
  }) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final offset = _validatedReminder(minutesBefore);
    final existing = await _findSchedule(scheduleId);
    final updated = existing.copyWith(
      reminderMinutesBefore: offset,
      clearReminder: offset == null,
      updatedAt: _nextTimestamp(existing.updatedAt),
    );
    await _saveSchedule(updated);
    _markPlanChanged();
    return updated;
  }

  Future<ScheduleSeries> createRecurringScheduleImpl({
    required ScheduleDraft draft,
    required ScheduleRepeatSpec repeat,
    required String timeZoneId,
    int? reminderMinutesBefore,
  }) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final title = _requiredTitle(draft.title);
    final window = _validateWindow(draft.window);
    _assertSingleLink(taskId: draft.taskId, cardId: draft.nationalFocusCardId);
    final taskId = await _requiredTaskId(draft.taskId);
    final cardId = await _requiredNationalFocusCardId(
      draft.nationalFocusCardId,
      taskId: taskId,
    );
    final reminder = _validatedReminder(reminderMinutesBefore);
    final rule =
        buildRepeatRule(
          id: _uuid.v4(),
          spec: repeat,
          window: window,
          timeZoneId: timeZoneId,
        ).copyWith(
          title: title,
          notes: draft.notes.trim(),
          taskId: taskId,
          nationalFocusCardId: cardId,
          reminderMinutesBefore: reminder,
        );
    late List<Schedule> occurrences;
    await database.transaction(() async {
      await _saveRule(rule, _nextTimestamp());
      occurrences = await _materializeRule(
        rule: rule,
        seriesId: rule.id,
        fromDate: rule.firstDate,
        toDate: _horizonEndDate(rule),
      );
    });
    _markPlanChanged();
    return ScheduleSeries(rule: rule, occurrences: occurrences);
  }

  Future<ScheduleRepeatEditResult> editRecurringScheduleImpl(
    String scheduleId, {
    required ScheduleDraft draft,
    required ScheduleRepeatScope scope,
    ScheduleRepeatSpec? repeat,
    int? reminderMinutesBefore,
    bool clearReminder = false,
  }) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    if (clearReminder && reminderMinutesBefore != null) {
      throw ArgumentError('清除提醒时不能再指定提醒时间。');
    }
    final reminder = _validatedReminder(reminderMinutesBefore);
    final existing = await _findSchedule(scheduleId);
    final ruleId = existing.recurrenceId;
    final originalDate = existing.recurrenceDate;
    if (ruleId == null || originalDate == null) {
      throw StateError('这条日程不是重复日程，请使用普通编辑。');
    }
    final rule = await _findRule(ruleId);
    if (rule == null) throw StateError('重复规则不存在，请重新展开后再修改。');
    final title = _requiredTitle(draft.title);
    final window = _validateWindow(draft.window);
    _assertSingleLink(taskId: draft.taskId, cardId: draft.nationalFocusCardId);
    final taskId = await _requiredTaskId(
      draft.taskId,
      retainedTaskId: existing.taskId,
    );
    final cardId = await _requiredNationalFocusCardId(
      draft.nationalFocusCardId,
      taskId: taskId,
      retainedCardId: existing.nationalFocusCardId ?? rule.nationalFocusCardId,
    );
    final seriesId = existing.recurrenceSeriesId ?? rule.id;

    late ScheduleRepeatEditResult result;
    await database.transaction(() async {
      final instanceReminder = clearReminder
          ? null
          : (reminder ?? existing.reminderMinutesBefore);
      if (scope == ScheduleRepeatScope.onlyThis) {
        final updated = existing.copyWith(
          title: title,
          notes: draft.notes.trim(),
          startsAt: window.startsAt,
          endsAt: window.endsAt,
          allDay: window.allDay,
          allDayStartDate: window.allDayStartDate,
          allDayEndDateExclusive: window.allDayEndDateExclusive,
          taskId: taskId,
          clearTaskId: taskId == null,
          nationalFocusCardId: cardId,
          clearNationalFocusCardId: cardId == null,
          reminderMinutesBefore: instanceReminder,
          clearReminder: instanceReminder == null,
          isRecurrenceException: true,
          updatedAt: _nextTimestamp(existing.updatedAt),
        );
        await _saveSchedule(updated);
        result = ScheduleRepeatEditResult(
          updated: updated,
          rule: rule,
          generated: 0,
        );
        return;
      }

      final splitAt = parseRecurrenceDate(originalDate, '实例日期');
      // 改动前先取出该系列仍存活的规则：本次及以后会接管 split 之后的分段。
      final seriesRules = await _rulesForSeries(seriesId);
      final dayBeforeSplit = formatRecurrenceDate(
        DateTime.utc(splitAt.year, splitAt.month, splitAt.day - 1),
      );
      final keepsEarlierInstances = splitAt.isAfter(
        parseRecurrenceDate(rule.originalFirstDate, '首日'),
      );
      final newRuleId = _uuid.v4();
      final nowUtc = _now().toUtc();
      // 本次改动会整段替换 split 之后的分段规则；被替换规则名下仍保留的行
      // （墓碑、已过去的例外）在删除规则前统一改挂到新规则，保持引用有效。
      final replacedRuleIds = <String>{};
      ScheduleRepeatRule? truncated;
      if (keepsEarlierInstances) {
        // 截断写在可见日期域：身份 splitAt-1 对应的可见日期是它加上位移。
        final truncateAt = shiftRecurrenceDate(dayBeforeSplit, rule.shiftDays);
        final currentEnd = rule.endDate;
        truncated = currentEnd != null && currentEnd.compareTo(truncateAt) <= 0
            ? rule
            : rule.copyWith(endDate: truncateAt);
        await _saveRule(truncated, _nextTimestamp());
      } else {
        // 该实例就是首个实例：原规则不再拥有任何实例，整体移除而不是留下
        // 一条违反"结束日期不早于首日"的空规则。
        replacedRuleIds.add(rule.id);
      }
      // split 之后的分段规则已被这次改动取代：留下它们会在同一段日期上再生成
      // 一套实例，重复展开后出现重影。
      for (final stale in seriesRules) {
        if (stale.id == rule.id) continue;
        if (stale.originalFirstDate.compareTo(originalDate) < 0) continue;
        replacedRuleIds.add(stale.id);
      }

      // 只重写**尚未开始**的实例。身份日期在 cut 之后、但可见时间已经开始的
      // 实例（例如被"仅本次"挪到过去的例外）属于历史：删除它们会丢失例外、
      // 完成状态与到达方式，等于改写已经发生的事。墓碑照旧保留。
      await (database.delete(database.localSchedules)
            ..where((row) => row.userId.equals(userId))
            ..where((row) => row.recurrenceSeriesId.equals(seriesId))
            ..where(
              (row) => row.recurrenceDate.isBiggerOrEqualValue(originalDate),
            )
            ..where((row) => row.isRecurrenceCancelled.equals(false))
            ..where((row) => row.startsAt.isBiggerOrEqualValue(nowUtc)))
          .go();

      // 被替换规则剩下的行（墓碑 + 保留下来的过去实例）改挂到新规则：
      // 身份日期不变，取消语义与完成状态也不变。
      for (final removedRuleId in replacedRuleIds) {
        await _reassignRuleRows(removedRuleId, newRuleId);
        await _deleteRule(removedRuleId);
      }

      final draftFirstDate = window.allDay
          ? window.allDayStartDate!
          : formatRecurrenceDate(
              _zoneDate(
                window.startsAt,
                PactaTimeZones.location(rule.timeZoneId),
              ),
            );
      final shiftDays = parseRecurrenceDate(
        draftFirstDate,
        '草稿日期',
      ).difference(splitAt).inDays;
      // 星期在**已有可见规则**上按增量位移旋转，而不是再叠加一次总位移：
      // rule.weekdays 已经是"当前可见星期"，第二次同日改名/改时的总位移没变，
      // 增量就是 0，星期必须原样保留（否则周三会被再推成周五）。
      final incrementalShift = shiftDays - rule.shiftDays;
      final spec =
          repeat ??
          ScheduleRepeatSpec(
            frequency: rule.frequency,
            weekdays: incrementalShift == 0
                ? rule.weekdays
                : {
                    for (final day in rule.weekdays)
                      ((day - 1 + incrementalShift) % 7) + 1,
                  },
            endDate: rule.endDate,
          );
      // 新规则：可见首日 = 草稿日期，原始发生身份 = 可见日期 - 位移；
      // 内容模板属于规则自身，后续按范围补齐的实例都从它取内容。
      final ruleReminder = clearReminder
          ? null
          : (reminder ?? rule.reminderMinutesBefore);
      final newRule =
          buildRepeatRule(
            id: newRuleId,
            spec: spec,
            window: window,
            timeZoneId: rule.timeZoneId,
          ).copyWith(
            shiftDays: shiftDays,
            title: title,
            notes: draft.notes.trim(),
            taskId: taskId,
            nationalFocusCardId: cardId,
            clearNationalFocusCardId: cardId == null,
            reminderMinutesBefore: ruleReminder,
          );
      final updated = existing.copyWith(
        title: title,
        notes: draft.notes.trim(),
        startsAt: window.startsAt,
        endsAt: window.endsAt,
        allDay: window.allDay,
        allDayStartDate: window.allDayStartDate,
        allDayEndDateExclusive: window.allDayEndDateExclusive,
        taskId: taskId,
        clearTaskId: taskId == null,
        nationalFocusCardId: cardId,
        clearNationalFocusCardId: cardId == null,
        reminderMinutesBefore: instanceReminder,
        clearReminder: instanceReminder == null,
        recurrenceId: newRule.id,
        // 原始发生身份不随改期漂移：取消过的同一期始终是同一身份。
        recurrenceDate: originalDate,
        recurrenceTimeZoneId: newRule.timeZoneId,
        recurrenceStartMinutes: newRule.allDay
            ? null
            : newRule.startMinutesOfDay,
        isRecurrenceException: false,
        updatedAt: _nextTimestamp(existing.updatedAt),
      );
      await _saveRule(newRule, _nextTimestamp());
      await _saveSchedule(updated);
      final generated = await _materializeRule(
        rule: newRule,
        seriesId: seriesId,
        fromDate: newRule.firstDate,
        toDate: _horizonEndDate(newRule),
      );
      result = ScheduleRepeatEditResult(
        updated: updated,
        rule: newRule,
        generated: generated.length,
        truncatedRule: truncated,
      );
    });
    _markPlanChanged();
    return result;
  }
}
