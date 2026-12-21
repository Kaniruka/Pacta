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
      // 改动前先取出该系列仍存活的规则与全部实例（含墓碑与例外）。
      final seriesRules = await _rulesForSeries(seriesId);
      final rulesById = <String, ScheduleRepeatRule>{
        for (final seriesRule in seriesRules) seriesRule.id: seriesRule,
        rule.id: rule,
      };
      final seriesRows = await _seriesRows(seriesId);
      final nowUtc = _now().toUtc();
      final newRuleId = _uuid.v4();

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
      final seriesEndDate = _seriesEndDate(rulesById.values);
      String? extendEnd(String? end) =>
          end != null && end.compareTo(draftFirstDate) < 0
          ? draftFirstDate
          : end;
      final resolvedEnd = repeat != null
          ? extendEnd(repeat.endDate)
          : extendEnd(seriesEndDate);
      final spec = repeat != null
          ? repeat.copyWith(endDate: resolvedEnd)
          : ScheduleRepeatSpec(
              frequency: rule.frequency,
              weekdays: incrementalShift == 0
                  ? rule.weekdays
                  : {
                      for (final day in rule.weekdays)
                        ((day - 1 + incrementalShift) % 7) + 1,
                    },
              endDate: resolvedEnd,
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

      // 旧分段只保留同时满足"可见日期早于新首日"且"身份日期早于当前实例"
      // 的实例；两个域都收紧，既避免改到更早日期时与旧分段同日重影，也避免
      // 改到更晚日期时旧规则把已经移走的身份重新生成出来。
      final dayBeforeSplit = shiftRecurrenceDate(originalDate, -1);
      final visibleCutoff = shiftRecurrenceDate(draftFirstDate, -1);
      final truncatedRules = <String, ScheduleRepeatRule>{};
      for (final oldRule in rulesById.values) {
        final identityCutoff = shiftRecurrenceDate(
          dayBeforeSplit,
          oldRule.shiftDays,
        );
        final cutoff = identityCutoff.compareTo(visibleCutoff) <= 0
            ? identityCutoff
            : visibleCutoff;
        if (oldRule.firstDate.compareTo(cutoff) > 0) continue;
        final oldEnd = oldRule.endDate;
        if (oldEnd == null || oldEnd.compareTo(cutoff) > 0) {
          truncatedRules[oldRule.id] = oldRule.copyWith(endDate: cutoff);
        }
      }

      // 切点之后的实例属于本次改动：尚未开始的硬删除，由新规则重建；墓碑与
      // 已经开始的历史实例保留，内容、完成状态与取消语义不变。
      final rowsToDelete = <String>[];
      final preservedRows = <Schedule>[];
      for (final row in seriesRows) {
        if (row.id == existing.id) continue;
        final rowRuleId = row.recurrenceId;
        final rowDate = row.recurrenceDate;
        if (rowRuleId == null || rowDate == null) continue;
        final owner = rulesById[rowRuleId];
        final slotVisible = shiftRecurrenceDate(
          rowDate,
          owner?.shiftDays ?? rule.shiftDays,
        );
        final replaced =
            rowDate.compareTo(originalDate) >= 0 ||
            slotVisible.compareTo(draftFirstDate) >= 0;
        if (!replaced) continue;
        if (row.isRecurrenceCancelled ||
            row.startsAt.toUtc().isBefore(nowUtc)) {
          preservedRows.add(row);
        } else {
          rowsToDelete.add(row.id);
        }
      }

      for (final truncated in truncatedRules.values) {
        await _saveRule(truncated, _nextTimestamp());
      }
      await _deleteScheduleRows(rowsToDelete);
      await _saveRule(newRule, _nextTimestamp());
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
      await _saveSchedule(updated);

      // 保留的墓碑与历史行必须挂在覆盖其可见日期的规则上：优先归入新规则；
      // 超出新规则范围的行单独保留历史规则，不硬塞给范围更窄的新规则。
      final uncoveredByOwner = <String, List<Schedule>>{};
      for (final row in preservedRows) {
        final slotNew = shiftRecurrenceDate(row.recurrenceDate!, shiftDays);
        final coveredByNew =
            slotNew.compareTo(newRule.firstDate) >= 0 &&
            (newRule.endDate == null ||
                slotNew.compareTo(newRule.endDate!) <= 0);
        if (coveredByNew) {
          await _assignRowToRule(row.id, newRule);
        } else {
          final ownerId = row.recurrenceId ?? rule.id;
          uncoveredByOwner.putIfAbsent(ownerId, () => []).add(row);
        }
      }
      for (final entry in uncoveredByOwner.entries) {
        final owner = rulesById[entry.key] ?? rule;
        final dated = <({Schedule row, String date})>[
          for (final row in entry.value)
            (
              row: row,
              date: shiftRecurrenceDate(row.recurrenceDate!, owner.shiftDays),
            ),
        ]..sort((left, right) => left.date.compareTo(right.date));
        var start = 0;
        while (start < dated.length) {
          var end = start;
          while (end + 1 < dated.length &&
              dated[end + 1].date == shiftRecurrenceDate(dated[end].date, 1)) {
            end++;
          }
          final chunk = dated.sublist(start, end + 1);
          final historyRule = ScheduleRepeatRule(
            id: _uuid.v4(),
            frequency: ScheduleRepeatFrequency.daily,
            weekdays: const {},
            firstDate: chunk.first.date,
            endDate: chunk.last.date,
            timeZoneId: owner.timeZoneId,
            allDay: owner.allDay,
            startMinutesOfDay: owner.startMinutesOfDay,
            durationMinutes: owner.durationMinutes,
            daySpan: owner.daySpan,
            shiftDays: owner.shiftDays,
            title: owner.title.trim().isNotEmpty
                ? owner.title
                : chunk.first.row.title,
            notes: owner.notes,
            taskId: owner.taskId,
            nationalFocusCardId: owner.nationalFocusCardId,
            reminderMinutesBefore: owner.reminderMinutesBefore,
          );
          await _saveRule(historyRule, _nextTimestamp());
          for (final item in chunk) {
            await _assignRowToRule(item.row.id, historyRule);
          }
          start = end + 1;
        }
      }

      // 被替换或已无任何行引用的旧规则不再参与懒展开，直接删除。
      for (final oldRuleId in rulesById.keys) {
        if (await _rowCountForRule(oldRuleId) == 0) {
          await _deleteRule(oldRuleId);
        }
      }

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
        truncatedRule: truncatedRules[rule.id],
      );
    });
    _markPlanChanged();
    return result;
  }
}
