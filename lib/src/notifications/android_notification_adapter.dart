import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import 'android_notification_rendering.dart';
import 'focus_timer_service_gateway.dart';
import 'notification_delivery.dart';

/// The Android delivery adapter over `flutter_local_notifications` and the
/// focus foreground service.
///
/// Channels, importance, chronometer rendering and exact-alarm modes live
/// here; the scheduler above only names what to deliver. A foreground-service
/// start that Android refuses falls back to a static progress notification
/// instead of losing the countdown.
class AndroidNotificationDeliveryAdapter
    implements NotificationDeliveryAdapter {
  AndroidNotificationDeliveryAdapter({
    FlutterLocalNotificationsPlugin? notifications,
    FocusTimerServiceGateway? timerService,
    DateTime Function()? now,
    this.exactAlarmsAllowedOverride,
  }) : _notifications = notifications ?? FlutterLocalNotificationsPlugin(),
       _timerService = timerService ?? createFocusTimerServiceGateway(),
       _now = now ?? DateTime.now;

  /// Test seam: a probe on a desktop host controls the exact-alarm verdict.
  final Future<bool> Function()? exactAlarmsAllowedOverride;

  final FlutterLocalNotificationsPlugin _notifications;
  final FocusTimerServiceGateway _timerService;
  final DateTime Function() _now;
  final _capabilities = StreamController<void>.broadcast();

  bool _timeZonesInitialized = false;
  bool _channelAttached = false;

  @override
  bool get supported => true;

  @override
  bool get schedulingReady => true;

  @override
  bool get needsStatusTicker => false;

  @override
  bool get mirrorsObservedEvents => true;

  @override
  Stream<void> get capabilitiesChanged => _capabilities.stream;

  AndroidFlutterLocalNotificationsPlugin? get _android => _notifications
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> initialize({
    required void Function(NotificationActivation activation) onActivated,
  }) async {
    _initializeTimeZones();
    _onActivated = onActivated;
    try {
      final localTimeZone = await FlutterTimezone.getLocalTimezone();
      timezone.setLocalLocation(timezone.getLocation(localTimeZone.identifier));
    } catch (_) {
      timezone.setLocalLocation(timezone.getLocation('Etc/UTC'));
    }

    await _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('pacta_notification'),
      ),
      onDidReceiveNotificationResponse: (response) =>
          onActivated(_activationOf(response)),
    );
    await _ensureChannels();
    _attachFocusTimerChannel();
    final launchDetails = await _notifications
        .getNotificationAppLaunchDetails();
    final response = launchDetails?.notificationResponse;
    if (launchDetails?.didNotificationLaunchApp == true && response != null) {
      onActivated(_activationOf(response));
    }
  }

  NotificationActivation _activationOf(NotificationResponse response) =>
      NotificationActivation(
        id: response.id,
        payload: response.payload,
        dismissed:
            response.notificationResponseType ==
            NotificationResponseType.notificationDismissed,
      );

  void _initializeTimeZones() {
    if (_timeZonesInitialized) return;
    timezone_data.initializeTimeZones();
    _timeZonesInitialized = true;
  }

  /// 连接前台服务通道：精确闹钟能力变化会触发一次全量重排，点击负载复用
  /// 同一条通知响应路径。
  void _attachFocusTimerChannel() {
    final gateway = _timerService;
    if (gateway is! MethodChannelFocusTimerServiceGateway) return;
    if (_channelAttached) return;
    _channelAttached = true;
    gateway.attach(onTapped: _handleFocusTimerPayload);
    gateway.exactAlarmPermissionChanges.listen((_) {
      if (!_capabilities.isClosed) _capabilities.add(null);
    });
    unawaited(
      gateway.takePendingExactAlarmPermissionChange().then((pending) {
        if (pending == true && !_capabilities.isClosed) _capabilities.add(null);
      }),
    );
    unawaited(
      gateway.takePendingLaunchPayload().then((payload) {
        if (payload != null && payload.isNotEmpty) {
          _handleFocusTimerPayload(payload);
        }
      }),
    );
  }

  void Function(NotificationActivation activation)? _onActivated;

  void _handleFocusTimerPayload(String payload) {
    if (payload.isEmpty) return;
    _onActivated?.call(NotificationActivation(payload: payload));
  }

  /// 删掉 5 个 v1 渠道并预创建 5 个 v2 渠道。
  ///
  /// 渠道重要性一旦创建就不可修改，所以"升级为强提醒"只能换 id：旧渠道删掉
  /// 之后系统设置里不会同时留下两套语义冲突的开关。预创建让用户在第一条通知
  /// 出现之前就能看到并使用最终的重要性、声音与锁屏可见性。
  Future<void> _ensureChannels() async {
    final android = _android;
    if (android == null) return;
    for (final channelId in AndroidNotificationRendering.legacyChannelIds) {
      try {
        await android.deleteNotificationChannel(channelId: channelId);
      } catch (_) {
        // 删除一个从未创建过的渠道不是状态变化。
      }
    }
    for (final channel in AndroidNotificationRendering.channels()) {
      try {
        await android.createNotificationChannel(channel);
      } catch (_) {
        // 宿主不支持渠道管理时，通知自身仍会按详情里的语义创建渠道。
      }
    }
  }

  @override
  Future<bool> notificationsAllowed() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> requestNotificationPermission() async =>
      await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<bool> exactAlarmsAllowed() async {
    final override = exactAlarmsAllowedOverride;
    if (override != null) return override();
    return await _android?.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<bool> requestExactAlarmPermission() async =>
      await _android?.requestExactAlarmsPermission() ?? false;

  @override
  Future<List<int>> pendingIds() async {
    final pending = await _notifications.pendingNotificationRequests();
    return [for (final request in pending) request.id];
  }

  @override
  Future<void> schedule(PactaScheduledNotification notification) async {
    _initializeTimeZones();
    await _notifications.zonedSchedule(
      id: notification.id,
      title: notification.title,
      body: notification.body,
      scheduledDate: _scheduledDate(notification),
      notificationDetails: _detailsFor(notification),
      androidScheduleMode: notification.exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: notification.payload,
      matchDateTimeComponents: notification.repeatDaily
          ? DateTimeComponents.time
          : null,
    );
  }

  timezone.TZDateTime _scheduledDate(PactaScheduledNotification notification) {
    final zoneId = notification.timeZoneId;
    final at = notification.at.toUtc();
    if (zoneId != null) {
      final location = _locationFor(zoneId);
      if (notification.repeatDaily) {
        final local = timezone.TZDateTime.from(at, location);
        return timezone.TZDateTime(
          location,
          local.year,
          local.month,
          local.day,
          local.hour,
          local.minute,
        );
      }
      return timezone.TZDateTime.from(at, location);
    }
    return timezone.TZDateTime.from(at, timezone.local);
  }

  timezone.Location _locationFor(String zoneId) {
    _initializeTimeZones();
    try {
      return timezone.getLocation(zoneId);
    } catch (_) {
      try {
        return timezone.local;
      } catch (_) {
        return timezone.getLocation('Etc/UTC');
      }
    }
  }

  @override
  Future<void> show(PactaNotification notification) async {
    final tag = notification.tag;
    if (tag != null) {
      // The user reached this transition in the foreground: the immediate copy
      // replaces the one the OS would have shown at the same instant, so the
      // alert can never appear twice for one transition.
      final pending = await _notifications.pendingNotificationRequests();
      if (pending.any((item) => item.id == notification.id)) {
        await _notifications.cancel(id: notification.id);
      }
      final visible = await _notifications.getActiveNotifications();
      if (visible.any(
        (item) => item.id == notification.id && item.tag == tag,
      )) {
        return;
      }
    }
    await _notifications.show(
      id: notification.id,
      title: notification.title,
      body: notification.body,
      notificationDetails: _detailsForNotification(notification),
      payload: notification.payload,
    );
  }

  @override
  Future<void> cancel(int id) => _notifications.cancel(id: id);

  @override
  Future<void> cancelOwned(Set<int> ids) async {
    for (final id in await pendingIds()) {
      if (ids.contains(id)) await _notifications.cancel(id: id);
    }
    // 已展示的通知不在"待投递"队列里，必须按 id 再撤一次。
    for (final id in ids) {
      await _notifications.cancel(id: id);
    }
  }

  @override
  Future<void> applyFocusStatus(
    FocusStatusSurface surface, {
    List<PactaScheduledNotification> events = const [],
  }) async {
    if (!surface.showStatus || !surface.hasPlan) {
      // 结束、关闭开关或登出：前台服务与静态状态通知都必须一起消失。
      await _stopTimer();
      await _notifications.cancel(id: FocusNotificationIds.status);
      await _notifications.cancel(id: FocusNotificationIds.appointmentStatus);
      return;
    }
    switch (surface.stage) {
      case FocusStatusStage.preparation:
        // 准备窗口本身就是一段倒计时：交给前台服务按秒刷新进度条。
        await _startTimer(surface, titlePrefix: '预约准备中');
        for (final event in events) {
          await schedule(event);
        }
      case FocusStatusStage.paused:
        // 暂停时不再计时：撤下前台服务，换一张带静态进度条的暂停通知。
        await _stopTimer();
        await _notifications.cancel(id: FocusNotificationIds.appointmentStatus);
        await _notifications.cancel(id: FocusNotificationIds.status);
        await _notifications.show(
          id: FocusNotificationIds.status,
          title: '专注已暂停',
          body: '${surface.taskTitle}，剩余 ${surface.remainingClock}',
          notificationDetails: AndroidNotificationRendering.status(
            showProgress: true,
            maxProgress: surface.progressTotalSeconds,
            progress: surface.elapsedSeconds,
            now: _now(),
          ),
          payload: surface.payload,
        );
      case FocusStatusStage.active:
        await _startTimer(surface, titlePrefix: '专注进行中');
        await _notifications.cancel(id: FocusNotificationIds.appointmentStatus);
        for (final event in events) {
          await schedule(event);
        }
      case FocusStatusStage.none:
        break;
    }
  }

  @override
  Future<void> tickStatus(FocusStatusSurface surface) async {}

  /// 启动或刷新动态进度前台服务。
  ///
  /// Android 12+ 在后台启动前台服务可能被系统拒绝，此时回退到静态进度通知：
  /// 用户仍然看到进度与剩余时间，只是不再按秒刷新。
  Future<void> _startTimer(
    FocusStatusSurface surface, {
    required String titlePrefix,
  }) async {
    try {
      await _timerService.startOrUpdate(
        FocusTimerRequest(
          notificationId: surface.notificationId,
          titlePrefix: titlePrefix,
          taskTitle: surface.taskTitle,
          modeLabel: surface.modeLabel,
          startedAt: surface.startedAt ?? _now(),
          endsAt: surface.endsAt ?? surface.displayEndsAt ?? _now(),
          totalSeconds: surface.progressTotalSeconds,
          payload: surface.payload,
          preparing: surface.stage == FocusStatusStage.preparation,
          endsAtLabel: surface.endsAtLabel,
        ),
      );
    } catch (_) {
      // 回退的静态通知与实时通知同一份正文：任务（模式）加静态预计时刻。
      await _notifications.show(
        id: surface.notificationId,
        title: titlePrefix,
        body:
            '${surface.taskTitle}（${surface.modeLabel}），${surface.endsAtLabel}',
        notificationDetails: AndroidNotificationRendering.status(
          endAt: surface.endsAt,
          timeoutAt: surface.endsAt,
          showProgress: true,
          maxProgress: surface.progressTotalSeconds,
          progress: surface.elapsedSeconds,
          now: _now(),
        ),
        payload: surface.payload,
      );
    }
  }

  Future<void> _stopTimer() async {
    try {
      await _timerService.stop();
    } catch (_) {
      // 服务本来就不在运行时停止是幂等的。
    }
  }

  @override
  Future<void> clearStatus() async {
    await _stopTimer();
    await _notifications.cancel(id: FocusNotificationIds.status);
    await _notifications.cancel(id: FocusNotificationIds.appointmentStatus);
  }

  @override
  Future<void> detachForProcessExit() async {
    final gateway = _timerService;
    if (gateway is MethodChannelFocusTimerServiceGateway) gateway.detach();
    _channelAttached = false;
  }

  @override
  Future<void> dispose() async {
    await detachForProcessExit();
    if (!_capabilities.isClosed) await _capabilities.close();
  }

  /// Exposed for the status-rendering contract test: the platform details of
  /// the ongoing countdown.
  NotificationDetails statusDetails({
    DateTime? endAt,
    DateTime? timeoutAt,
    Duration? timeoutAfter,
    bool showProgress = false,
    int maxProgress = 0,
    int progress = 0,
  }) => AndroidNotificationRendering.status(
    endAt: endAt,
    timeoutAt: timeoutAt,
    timeoutAfter: timeoutAfter,
    showProgress: showProgress,
    maxProgress: maxProgress,
    progress: progress,
    now: _now(),
  );

  NotificationDetails _detailsFor(PactaScheduledNotification notification) =>
      AndroidNotificationRendering.scheduled(notification, now: _now());

  NotificationDetails _detailsForNotification(PactaNotification notification) =>
      AndroidNotificationRendering.immediate(notification, now: _now());
}
