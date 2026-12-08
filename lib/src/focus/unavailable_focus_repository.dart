import 'focus_models.dart';
import 'focus_repository.dart';

FocusDashboardMetrics _emptyDashboardMetrics(String timeZoneId) =>
    FocusDashboardMetrics(
      focusProgressSecondsByTask: const {},
      recentActivity: const [],
      totalAcceptedFocusSeconds: 0,
      displayTimeZoneId: timeZoneId,
    );

FocusMonthMetrics _emptyMonthMetrics(String timeZoneId, DateTime month) {
  final monthStart = DateTime.utc(month.year, month.month);
  final dayCount = DateTime.utc(monthStart.year, monthStart.month + 1, 0).day;
  return FocusMonthMetrics(
    displayTimeZoneId: timeZoneId,
    month: monthStart,
    days: List.unmodifiable([
      for (var dayOfMonth = 1; dayOfMonth <= dayCount; dayOfMonth++)
        FocusActivityDay(
          date: DateTime.utc(monthStart.year, monthStart.month, dayOfMonth),
          activeSeconds: 0,
        ),
    ]),
    totalActiveSeconds: 0,
    activeDayCount: 0,
  );
}

class UnavailableFocusRepository implements FocusRepository {
  const UnavailableFocusRepository();

  @override
  Stream<List<FocusSession>> watchSessions() => Stream.value(const []);

  @override
  Stream<AppointmentPreparation?> watchActiveAppointment() =>
      Stream.value(null);

  @override
  Stream<List<FocusClockReviewCase>> watchClockReviewCases() =>
      Stream.value(const []);

  @override
  Future<List<FocusClockReviewCase>> getClockReviewCases() async => const [];

  @override
  Future<void> deferClockReviewCase(String caseId) async {}

  @override
  Future<void> resolveClockReviewCase({
    required String caseId,
    required FocusClockReviewDecision decision,
  }) async {}

  @override
  Stream<FocusDashboardMetrics> watchDashboardMetrics({
    required String timeZoneId,
  }) => Stream.value(_emptyDashboardMetrics(timeZoneId));

  @override
  Future<FocusDashboardMetrics> getDashboardMetrics({
    required String timeZoneId,
  }) async => _emptyDashboardMetrics(timeZoneId);

  @override
  Stream<FocusMonthMetrics> watchMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  }) => Stream.value(_emptyMonthMetrics(timeZoneId, month));

  @override
  Future<FocusMonthMetrics> getMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  }) async => _emptyMonthMetrics(timeZoneId, month);

  @override
  Future<List<FocusSession>> getSessions() async => const [];

  @override
  Future<FocusSession?> getSession(String sessionId) async => null;

  @override
  Future<FocusSession?> getActiveSession() async => null;

  @override
  Future<List<AppointmentPreparation>> getAppointments() async => const [];

  @override
  Future<AppointmentPreparation?> getAppointment(String appointmentId) async =>
      null;

  @override
  Future<AppointmentPreparation?> getActiveAppointment() async => null;

  @override
  Future<AppointmentChainRecord> getAppointmentChainRecord() async =>
      AppointmentChainRecord(
        currentConsecutive: 0,
        bestConsecutive: 0,
        updatedAt: DateTime.now().toUtc(),
      );

  @override
  Future<FocusSession> startSession({
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
  }) => _unavailable();

  @override
  Future<AppointmentPreparation> startAppointment({
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
    Duration preparation = AppointmentPreparationDuration.defaultDuration,
  }) => _unavailable();

  @override
  Future<AppointmentPreparation> updateAppointment({
    required String appointmentId,
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
  }) => _unavailable();

  @override
  Future<FocusSession> enterAppointmentEarly(String appointmentId) =>
      _unavailable();

  @override
  Future<AppointmentPreparation> cancelAppointment({
    required String appointmentId,
    required String failureReason,
  }) => _unavailable();

  @override
  Future<void> settleDueAppointments() async {}

  @override
  Future<void> settleDueSessions() async {}

  @override
  Future<FocusSession> pauseSession(
    String sessionId, {
    required String ruleText,
  }) => _unavailable();

  @override
  Future<FocusSession> resumeSession(String sessionId) => _unavailable();

  @override
  Future<FocusSession> completeEarlySession({
    required String sessionId,
    required String ruleText,
  }) => _unavailable();

  @override
  Future<FocusSession> abandonSession({
    required String sessionId,
    required String failureReason,
  }) => _unavailable();

  @override
  Future<FocusSession> markSessionFailed({
    required String sessionId,
    required String failureReason,
  }) => _unavailable();

  @override
  Future<void> updateFailureReason({
    required String sessionId,
    required String failureReason,
  }) => _unavailable();

  @override
  Future<void> updateNodeNote({required String nodeId, required String note}) =>
      _unavailable();

  @override
  Future<List<FocusNode>> getNodes() async => const [];

  @override
  Future<List<FocusChainRecord>> getChainRecords() async => const [];

  @override
  Future<List<PrecedentRule>> getPrecedentRules() async => const [];

  @override
  Future<PrecedentRule> createPrecedentRule({required String text}) =>
      _unavailable();

  @override
  Future<PrecedentRule> updatePrecedentRule({
    required String ruleId,
    required String text,
  }) => _unavailable();

  @override
  Future<void> deletePrecedentRule(String ruleId) => _unavailable();

  @override
  Future<FocusChainMode> getLastMode() async => FocusChainMode.regular;

  @override
  Future<void> dispose() async {}

  Future<T> _unavailable<T>() async {
    throw StateError('当前用户的专注存储尚未配置。');
  }
}
