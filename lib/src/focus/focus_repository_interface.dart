import 'dart:async';

import 'focus_models.dart';

abstract interface class FocusRepository {
  Stream<List<FocusSession>> watchSessions();
  Stream<List<FocusClockReviewCase>> watchClockReviewCases();
  Future<List<FocusClockReviewCase>> getClockReviewCases();
  Future<void> deferClockReviewCase(String caseId);
  Future<void> resolveClockReviewCase({
    required String caseId,
    required FocusClockReviewDecision decision,
  });

  /// Watches dashboard metrics projected into the account display time zone
  /// [timeZoneId] (from `user_profiles`, falling back to `Etc/UTC`).
  Stream<FocusDashboardMetrics> watchDashboardMetrics({
    required String timeZoneId,
  });
  Future<FocusDashboardMetrics> getDashboardMetrics({
    required String timeZoneId,
  });

  /// Projects settled focus activity into the calendar month containing
  /// [month] using the account display time zone [timeZoneId].
  ///
  /// Only `month.year` and `month.month` are used.
  Future<FocusMonthMetrics> getMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  });

  /// Watches the calendar-month projection for [month] in [timeZoneId].
  Stream<FocusMonthMetrics> watchMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  });
  Future<List<FocusSession>> getSessions();
  Future<FocusSession?> getSession(String sessionId);
  Future<FocusSession?> getActiveSession();
  Future<List<AppointmentPreparation>> getAppointments();
  Future<AppointmentPreparation?> getAppointment(String appointmentId);
  Future<AppointmentPreparation?> getActiveAppointment();
  Stream<AppointmentPreparation?> watchActiveAppointment();
  Future<AppointmentChainRecord> getAppointmentChainRecord();
  Future<FocusSession> startSession({
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
  });
  Future<AppointmentPreparation> startAppointment({
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
    Duration preparation = AppointmentPreparationDuration.defaultDuration,
  });
  Future<AppointmentPreparation> updateAppointment({
    required String appointmentId,
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
  });
  Future<FocusSession> enterAppointmentEarly(String appointmentId);
  Future<AppointmentPreparation> cancelAppointment({
    required String appointmentId,
    required String failureReason,
  });
  Future<void> settleDueAppointments();
  Future<void> settleDueSessions();
  Future<FocusSession> pauseSession(
    String sessionId, {
    required String ruleText,
  });
  Future<FocusSession> resumeSession(String sessionId);
  Future<FocusSession> completeEarlySession({
    required String sessionId,
    required String ruleText,
  });
  Future<FocusSession> abandonSession({
    required String sessionId,
    required String failureReason,
  });

  /// 把一条进行中或已完成的专注单向判为失败。
  ///
  /// 事后改判回收该会话生成的专注节点并按完整历史重算链连击，同时保留
  /// 原本累计的任务专注时长与有效区间；失败不可逆，已是失败的会话幂等
  /// 返回原记录。
  Future<FocusSession> markSessionFailed({
    required String sessionId,
    required String failureReason,
  });
  Future<void> updateFailureReason({
    required String sessionId,
    required String failureReason,
  });
  Future<void> updateNodeNote({required String nodeId, required String note});
  Future<List<FocusNode>> getNodes();
  Future<List<FocusChainRecord>> getChainRecords();
  Future<List<PrecedentRule>> getPrecedentRules();
  Future<PrecedentRule> createPrecedentRule({required String text});
  Future<PrecedentRule> updatePrecedentRule({
    required String ruleId,
    required String text,
  });
  Future<void> deletePrecedentRule(String ruleId);
  Future<FocusChainMode> getLastMode();
  Future<void> dispose();
}
