part of 'app_shell.dart';

/// 通知与跳转编排：日程提醒、通知点击、国策 AI 面板入口。
///
/// 这些方法只读 provider 与当前目的地状态；拆到 part 里让外壳本体专注
/// 生命周期与页面装配。
extension _AppShellNotifications on _AppShellState {
  Future<void> _openScheduleReminder(ScheduleReminderRequest request) async {
    if (!mounted) return;
    _focusNotificationService.takePendingScheduleRequest();
    final userId = ref.read(authRepositoryProvider).currentUserId;
    // A notification shown before an account switch must never open the next
    // account's data: the payload carries the owner that registered it.
    if (userId == null || request.ownerId != userId) return;
    final repository = ref.read(scheduleRepositoryProvider);
    final date = DateTime.tryParse(request.dateKey);
    if (date == null) return;
    List<Schedule> rows;
    try {
      rows = await repository.getSchedules(
        from: date.subtract(const Duration(days: 1)),
        to: date.add(const Duration(days: 2)),
      );
    } catch (_) {
      // A reminder whose rows cannot be read must not navigate to a guess.
      return;
    }
    final owned = rows.any(
      (row) => row.id == request.scheduleId && !row.isRecurrenceCancelled,
    );
    if (!owned) return;
    if (!mounted) return;
    final handler = ref.read(scheduleReminderOpenHandlerProvider);
    if (handler != null) {
      await handler(request);
      return;
    }
    // 计划目的地已集成：按真正的日历日与已拥有安排定位，不进入专注流程。
    final day = DateTime(date.year, date.month, date.day);
    _openPlanTarget(PlanTarget(day: day, scheduleId: request.scheduleId));
  }

  Future<void> _openFocusFlow(String payload) async {
    if (!mounted) return;
    // 普通安排提醒只打开计划页的日历日/安排，不进入专注流程。
    final planTarget = PlanTarget.tryParse(payload);
    if (planTarget != null) {
      _openPlanTarget(planTarget);
      return;
    }
    if (payload.startsWith('daily-open-reminder:')) {
      _selectDestination(PactaDestination.plan);
      return;
    }
    if (payload.startsWith('national-focus-reminder:')) {
      _openNationalFocus();
      return;
    }
    final separator = payload.indexOf(':');
    if (separator <= 0 || separator == payload.length - 1) return;
    final kind = payload.substring(0, separator);
    final id = payload.substring(separator + 1);
    final focusRepository = ref.read(focusRepositoryProvider);
    final taskRepository = ref.read(taskRepositoryProvider);
    try {
      FocusSession? session;
      AppointmentPreparation? appointment;
      if (kind == 'session') {
        session = await focusRepository.getSession(id);
      } else if (kind == 'appointment') {
        await focusRepository.settleDueAppointments();
        appointment = await focusRepository.getAppointment(id);
        final sessionId = appointment?.sessionId;
        if (sessionId != null) {
          session = await focusRepository.getSession(sessionId);
        }
      }
      final taskId = session?.taskId ?? appointment?.taskId;
      if (taskId == null || !mounted) return;
      final goals = await taskRepository.getGoals();
      if (!mounted) return;
      final title = findTaskTitle(goals, taskId) ?? '已删除的任务';
      if (session != null) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) =>
                FocusSessionPage(session: session!, taskTitle: title),
          ),
        );
      } else if (appointment != null && appointment.isActive) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => AppointmentPreparationPage(
              appointment: appointment!,
              taskTitle: title,
            ),
          ),
        );
      }
    } catch (_) {
      // Opening a stale notification never changes a settled focus record.
    }
  }

  void _openNationalFocusAiAnalysis() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => NationalFocusAiAnalysisPage(
          mcpUrl: ref.read(nationalFocusMcpUrlProvider),
          repository: ref.read(nationalFocusAiGrantRepositoryProvider),
          cloudSyncRepository: ref.read(cloudSnapshotRepositoryProvider),
          cloudSyncVersionCheck: ref.read(cloudVersionCheckProvider),
          cloudSyncAutoUpload: ref.read(cloudAutoUploadCoordinatorProvider),
          cloudSyncFocusRepository: ref.read(focusRepositoryProvider),
          cloudSyncOnDownloaded: () async {
            ref.invalidate(taskRepositoryProvider);
            ref.invalidate(focusRepositoryProvider);
            ref.invalidate(nationalFocusRepositoryProvider);
            ref.invalidate(calendarRepositoryProvider);
            await ref
                .read(nationalFocusRepositoryProvider)
                .settleDueCheckpoints();
          },
          personalMemoryRepository: ref.read(personalMemoryRepositoryProvider),
          accountTimeZoneIdLoader: () async =>
              (await ref.read(profileRepositoryProvider).getProfile())
                  .displayTimeZoneId,
        ),
      ),
    );
  }
}
