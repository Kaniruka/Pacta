part of 'plan_calendar_view.dart';

extension _PlanCalendarActions on _PlanCalendarViewState {
  Future<void> _importFromCalendar() async {
    final calendar = widget.calendarRepository;
    if (calendar == null) return;
    final message = await runManualCalendarImport(
      context,
      calendar: calendar,
      schedules: widget.repository,
      now: (widget.now ?? DateTime.now)(),
      displayTimeZoneId: widget.displayTimeZoneId,
      initialDay: _selectedDay,
    );
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setCompletion(Schedule schedule, bool value) async {
    try {
      await widget.repository.setScheduleCompletion(
        schedule.id,
        isCompleted: value,
      );
    } catch (_) {
      if (!mounted) return;
      _showError(context, '安排没有更新，请稍后重试。');
    }
  }

  Future<void> _createSchedule({DateTime? day}) async {
    final result = await showScheduleEditor(
      context,
      goals: widget.goals,
      displayTimeZoneId: widget.displayTimeZoneId,
      initialDay: day ?? _selectedDay,
      now: widget.now,
      nationalFocusCards: widget.nationalFocusCards,
    );
    if (result == null) return;
    // 带提醒的安排在保存前先确认权限：否则用户以为设了提醒，系统却排不下。
    await _ensureReminderPermissions(result.reminderMinutesBefore);
    if (!mounted) return;
    try {
      final spec = result.repeat.spec;
      if (spec != null) {
        // 重复规则自带时区、窗口模板与提醒偏移；实例由仓储按规则生成。
        await widget.repository.createRecurringSchedule(
          draft: result.draft,
          repeat: spec,
          timeZoneId: widget.displayTimeZoneId,
          reminderMinutesBefore: result.reminderMinutesBefore,
        );
        return;
      }
      final created = await widget.repository.createSchedule(result.draft);
      await widget.repository.setScheduleReminder(
        created.id,
        minutesBefore: result.reminderMinutesBefore,
      );
    } catch (_) {
      if (!mounted) return;
      _showError(context, '安排没有保存，请稍后重试。');
    }
  }

  /// 创建或编辑带提醒的安排时主动申请通知权限。
  ///
  /// 权限不可用不写任何失败：安排照样保存，用户收到一条非阻塞提示，提示里
  /// 有直达系统设置的入口。没有注入回调时这里什么都不做。
  Future<void> _ensureReminderPermissions(int? reminderMinutesBefore) async {
    if (reminderMinutesBefore == null) return;
    final request = widget.onReminderPermissionNeeded;
    if (request == null) return;
    bool granted;
    try {
      granted = await request();
    } catch (_) {
      granted = false;
    }
    if (granted || !mounted) return;
    _showReminderPermissionNotice();
  }

  /// 非阻塞提示：提醒已保存，但系统还没允许它按时送达。
  void _showReminderPermissionNotice() {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: const Text('安排已保存。系统还未允许通知或精确提醒，这条提醒可能不会按时送达。'),
        action: SnackBarAction(
          label: '前往设置',
          onPressed: () {
            // 直达系统设置：通知与精确闹钟都在同一个应用设置页里。
            widget.onOpenNotificationSettings?.call();
          },
        ),
      ),
    );
  }

  /// 既有重复实例所属规则：重复设置与规则级提醒；规则缺失时返回 null。
  Future<({ScheduleRepeatSelection selection, int? reminder})?> _ruleStateFor(
    Schedule schedule,
  ) async {
    if (!schedule.isRecurring) return null;
    try {
      final rules = await widget.repository.getRecurrenceRules();
      for (final rule in rules) {
        if (rule.id != schedule.recurrenceId) continue;
        return (
          selection: ScheduleRepeatSelection.repeating(
            frequency: rule.frequency,
            weekdays: rule.weekdays,
            endDate: rule.endDate,
          ),
          reminder: rule.reminderMinutesBefore,
        );
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> _editSchedule(Schedule schedule) async {
    final ruleState = await _ruleStateFor(schedule);
    if (!mounted) return;
    if (schedule.isRecurring && ruleState == null) {
      _showError(context, '这条重复安排的规则暂时读不到，请稍后再试。');
      return;
    }
    final result = await showScheduleEditor(
      context,
      goals: widget.goals,
      displayTimeZoneId: widget.displayTimeZoneId,
      initial: schedule,
      initialDay: _selectedDay,
      now: widget.now,
      existingRepeat: ruleState?.selection,
      existingRuleReminder: ruleState?.reminder,
      nationalFocusCards: widget.nationalFocusCards,
    );
    if (result == null) return;
    await _ensureReminderPermissions(result.reminderMinutesBefore);
    if (!mounted) return;
    if (schedule.isRecurring) {
      try {
        // 界面总是显式提交可见的提醒选择：整数或清除，从不依赖省略。
        await widget.repository.editRecurringSchedule(
          schedule.id,
          draft: result.draft,
          scope: result.scope,
          repeat: result.scope == ScheduleRepeatScope.thisAndFuture
              ? result.repeat.spec
              : null,
          reminderMinutesBefore: result.reminderMinutesBefore,
          clearReminder: result.reminderMinutesBefore == null,
        );
      } catch (_) {
        if (!mounted) return;
        _showError(context, '安排没有更新，请稍后重试。');
      }
      return;
    }
    try {
      await widget.repository.updateSchedule(schedule.id, result.draft);
      await widget.repository.setScheduleReminder(
        schedule.id,
        minutesBefore: result.reminderMinutesBefore,
      );
    } catch (_) {
      if (!mounted) return;
      _showError(context, '安排没有更新，请稍后重试。');
    }
  }

  Future<void> _reschedule(Schedule schedule) async {
    var scope = ScheduleRepeatScope.onlyThis;
    if (schedule.isRecurring) {
      final chosen = await showRepeatScopeDialog(context);
      if (chosen == null || !mounted) return;
      scope = chosen;
    }
    final window = await showRescheduleDialog(
      context,
      schedule: schedule,
      displayTimeZoneId: widget.displayTimeZoneId,
    );
    if (window == null) return;
    try {
      if (schedule.isRecurring) {
        // 重复实例改期同样走实例/系列编辑：仅本次会留下持久例外，
        // 本次及以后才截断规则，历史实例不被当前规则重算。
        await widget.repository.editRecurringSchedule(
          schedule.id,
          draft: ScheduleDraft(
            title: schedule.title,
            notes: schedule.notes,
            window: window,
            taskId: schedule.taskId,
            nationalFocusCardId: schedule.nationalFocusCardId,
          ),
          scope: scope,
        );
      } else {
        await widget.repository.rescheduleSchedule(schedule.id, window);
      }
    } catch (_) {
      if (!mounted) return;
      _showError(context, '新的时间没有保存，请稍后重试。');
    }
  }

  Future<void> _confirmDelete(Schedule schedule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这条安排？'),
        content: Text(
          '“${schedule.title}”将从计划日历移除。'
          '任务、专注记录和链记录都不受影响，已完成的专注仍然保留。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: pactaDestructiveFilledButtonStyle(context),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.repository.deleteSchedule(schedule.id);
    } catch (_) {
      if (!mounted) return;
      _showError(context, '安排没有删除，请稍后重试。');
    }
  }
}
