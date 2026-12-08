import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'notification_delivery.dart';

/// The Android channel ids and rendering details for every notification kind.
///
/// Pure rendering: nothing here talks to the platform. The adapter owns delivery
/// and capability probing; this module owns what a delivered notification looks
/// like on Android (channel, importance, chronometer, tag).
abstract final class AndroidNotificationRendering {
  // v2：渠道的重要性创建后不可改，升级强提醒只能换新 id 并重建。
  static const String statusChannelId = 'pacta_focus_status_v2';
  static const String eventChannelId = 'pacta_focus_events_v2';
  static const String nationalFocusReminderChannelId =
      'pacta_national_focus_reminders_v2';
  static const String dailyOpenReminderChannelId =
      'pacta_daily_open_reminders_v2';
  static const String scheduleReminderChannelId = 'pacta_schedule_reminders_v2';

  /// 旧 v1 渠道：创建时按"默认重要性"落地，无法原地升级，初始化时删掉。
  static const List<String> legacyChannelIds = <String>[
    'pacta_focus_status',
    'pacta_focus_events',
    'pacta_national_focus_reminders',
    'pacta_daily_open_reminders',
    'pacta_schedule_reminders',
  ];

  static List<AndroidNotificationChannel> channels() => const [
    AndroidNotificationChannel(
      statusChannelId,
      '专注状态',
      description: '显示正在进行的预约或专注倒计时。',
      importance: Importance.defaultImportance,
      playSound: false,
      enableVibration: false,
      showBadge: false,
    ),
    AndroidNotificationChannel(
      eventChannelId,
      '专注转换提醒',
      description: '预约进入专注或专注会话结束时提醒。',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    ),
    AndroidNotificationChannel(
      nationalFocusReminderChannelId,
      '国策待确认',
      description: '有国策待确认时提醒。',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    ),
    AndroidNotificationChannel(
      dailyOpenReminderChannelId,
      '每日打开提醒',
      description: '每天在本机当地时间提醒打开 Pacta 看板。',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    ),
    AndroidNotificationChannel(
      scheduleReminderChannelId,
      '日程提醒',
      description: '普通日程到点时提醒；不开始专注，也不改变链记录。',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    ),
  ];

  /// Details for one scheduled notification, including its countdown surface.
  static NotificationDetails scheduled(
    PactaScheduledNotification notification, {
    required DateTime now,
  }) {
    // 常驻状态通知（预约转入专注时的 2201）沿用状态渠道的计时渲染。
    if (notification.kind == PactaNotificationKind.focusStatus) {
      final endAt = notification.endsAt;
      if (endAt != null) {
        // Registered ahead of the transition instant: the platform shows it at
        // notification.at, so the countdown timeout is the whole focus window.
        return status(
          endAt: endAt,
          timeoutAfter: endAt.difference(notification.at),
          now: now,
        );
      }
      return status(
        endAt: notification.at,
        timeoutAt: notification.at,
        now: now,
      );
    }
    return ofKind(notification.kind, tag: notification.detailTag, now: now);
  }

  static NotificationDetails immediate(
    PactaNotification notification, {
    required DateTime now,
  }) => ofKind(notification.kind, tag: notification.tag, now: now);

  static NotificationDetails ofKind(
    PactaNotificationKind kind, {
    String? tag,
    required DateTime now,
  }) {
    switch (kind) {
      case PactaNotificationKind.focusEvent:
        return event(tag: tag ?? '');
      case PactaNotificationKind.scheduleReminder:
        return scheduleReminder();
      case PactaNotificationKind.nationalFocusReminder:
        return nationalFocusReminder();
      case PactaNotificationKind.dailyOpenReminder:
        return dailyOpenReminder();
      case PactaNotificationKind.focusStatus:
        return status(now: now);
    }
  }

  static NotificationDetails scheduleReminder() => NotificationDetails(
    android: AndroidNotificationDetails(
      scheduleReminderChannelId,
      '日程提醒',
      channelDescription: '普通日程到点时提醒；不开始专注，也不改变链记录。',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
      playSound: true,
      enableVibration: true,
      autoCancel: true,
    ),
  );

  static NotificationDetails nationalFocusReminder() => NotificationDetails(
    android: AndroidNotificationDetails(
      nationalFocusReminderChannelId,
      '国策待确认',
      channelDescription: '有国策待确认时提醒。',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
      playSound: true,
      enableVibration: true,
      autoCancel: true,
      onlyAlertOnce: true,
    ),
  );

  static NotificationDetails dailyOpenReminder() => NotificationDetails(
    android: AndroidNotificationDetails(
      dailyOpenReminderChannelId,
      '每日打开提醒',
      channelDescription: '每天在本机当地时间提醒打开 Pacta 看板。',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
      playSound: true,
      enableVibration: true,
      autoCancel: true,
    ),
  );

  static NotificationDetails event({required String tag}) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          eventChannelId,
          '专注转换提醒',
          channelDescription: '预约进入专注或专注会话结束时提醒。',
          // 进入专注与自然完成是必须打断用户的时刻：最高重要性 + alarm 类别，
          // 锁屏上也完整可见，不能被降级成静默更新。
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          playSound: true,
          enableVibration: true,
          autoCancel: true,
          onlyAlertOnce: true,
          tag: tag,
        ),
      );

  static NotificationDetails status({
    DateTime? endAt,
    DateTime? timeoutAt,
    Duration? timeoutAfter,
    bool showProgress = false,
    int maxProgress = 0,
    int progress = 0,
    required DateTime now,
  }) {
    final timeout =
        timeoutAfter?.inMilliseconds ??
        timeoutAt?.difference(now).inMilliseconds;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        statusChannelId,
        '专注状态',
        channelDescription: '显示正在进行的预约或专注倒计时。',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        silent: true,
        playSound: false,
        enableVibration: false,
        ongoing: true,
        autoCancel: false,
        onlyAlertOnce: true,
        visibility: NotificationVisibility.public,
        showProgress: showProgress,
        maxProgress: maxProgress,
        progress: progress,
        // Android 只在 showWhen 为 true 时才渲染 usesChronometer 的倒计时，
        // 这不是"显示时间戳"，而是倒计时的开关。
        showWhen: endAt != null,
        usesChronometer: endAt != null,
        chronometerCountDown: endAt != null,
        when: endAt?.millisecondsSinceEpoch,
        timeoutAfter: timeout == null || timeout <= 0 ? null : timeout,
      ),
    );
  }
}
