part of 'plan_page.dart';

extension _PlanPageCalendar on _PlanPageState {
  Future<List<Goal>> _calendarGoals(
    TaskRepository repository,
    List<Goal> goals,
  ) {
    if (!identical(_calendarGoalsSource, goals)) {
      _calendarGoalsSource = goals;
      _calendarGoalsFuture = repository.getGoals(includeDeleted: true);
    }
    return _calendarGoalsFuture!;
  }

  Future<List<NationalFocusCard>> _calendarCards(
    NationalFocusRepository repository,
  ) {
    if (!identical(_calendarCardsSource, repository)) {
      _calendarCardsSource = repository;
      _calendarCardsFuture = _loadAllCards(repository);
    }
    return _calendarCardsFuture!;
  }

  /// 树内 + 卡片库 + 已删除三份合并去重。
  ///
  /// 关联只存 id，重命名与归档都不影响它；把已删除的卡一并带上，卡片块才
  /// 能显示"已删除的国策卡：X"而不是静默退回"独立事项"。
  static Future<List<NationalFocusCard>> _loadAllCards(
    NationalFocusRepository repository,
  ) async {
    final results = await Future.wait([
      repository.getTreeCards(),
      repository.getLibraryCards(),
      repository.getDeletedCards(),
    ]);
    final byId = <String, NationalFocusCard>{};
    for (final cards in results) {
      for (final card in cards) {
        byId[card.id] = card;
      }
    }
    return byId.values.toList(growable: false);
  }

  Widget _buildCalendar(
    BuildContext context,
    TaskRepository taskRepository,
    ScheduleRepository scheduleRepository,
    List<Goal> goals,
    String displayTimeZoneId,
  ) {
    final cardsFuture = _calendarCards(
      ref.watch(nationalFocusRepositoryProvider),
    );
    return FutureBuilder<List<NationalFocusCard>>(
      future: cardsFuture,
      builder: (context, cardSnapshot) => FutureBuilder<List<Goal>>(
        future: _calendarGoals(taskRepository, goals),
        builder: (context, goalSnapshot) => PlanCalendarView(
          // 每次主动跳转（含重复点同一天）都用新请求序号重建日历状态，
          // 保证 didUpdateWidget 判重不会吞掉这次定位。
          key: ValueKey<Object?>(widget.navigationTarget?.requestId ?? 0),
          repository: scheduleRepository,
          goals: goalSnapshot.data ?? goals,
          nationalFocusCards: cardSnapshot.data ?? const [],
          displayTimeZoneId: displayTimeZoneId,
          calendarRepository: ref.watch(calendarRepositoryProvider),
          quickNoteRepository: ref.watch(quickNoteRepositoryProvider),
          initialDay: widget.navigationTarget?.day,
          highlightScheduleId: widget.navigationTarget?.scheduleId,
          // 与专注倒计时共用同一个注入时钟：日期、今天标记和月视图都能
          // 在同一份 fixture 里被固定，页面不各自读取系统时间。
          now: ref.watch(displayClockProvider),
          // 带提醒的安排在保存前确认系统权限；日程提醒与专注流程通知解耦，
          // 所以这里问的是日程提醒自己那条路径。
          onReminderPermissionNeeded: _ensureScheduleReminderPermission,
          onOpenNotificationSettings: _openNotificationSettings,
        ),
      ),
    );
  }

  /// 带提醒的安排需要通知权限，精确闹钟权限决定它是否准时。
  ///
  /// 两个能力都不可用时返回 false，日历给一条非阻塞提示。申请本身对已经
  /// 允许过的设备是空操作，所以每次保存带提醒的安排都可以安全调用。
  Future<bool> _ensureScheduleReminderPermission() async {
    final service = ref.read(focusNotificationServiceProvider);
    try {
      final notificationsAllowed = await service.notificationsAllowed();
      if (!notificationsAllowed) {
        final granted = await service.ensureNotificationPermissionForUse(
          forScheduleReminder: true,
        );
        if (!granted) return false;
      }
      if (Platform.isAndroid && !await service.exactAlarmsAllowed()) {
        // 精确闹钟只是精度：用户拒绝时仍然排程，只提示可能延迟。
        await service.requestExactAlarmPermission();
      }
      await service.reconcileSchedulesNow();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 提示里的「前往设置」：打开系统通知与精确闹钟所在的应用设置页。
  Future<void> _openNotificationSettings() async {
    try {
      await ref
          .read(focusNotificationServiceProvider)
          .openNotificationSettings();
    } catch (_) {
      // 系统屏幕不可用时提示仍然说明情况，不额外弹一个错误。
    }
  }

  Future<void> _createGoal(
    BuildContext context,
    TaskRepository taskRepository,
  ) async {
    final draft = await showGoalDialog(context);
    if (draft != null) await taskRepository.createGoal(draft);
  }
}
