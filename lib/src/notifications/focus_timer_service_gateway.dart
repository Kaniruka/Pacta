import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// 一次专注 / 预约准备的前台计时请求。
///
/// 时间用绝对毫秒交给原生侧：Dart 与 Kotlin 之间不做时区换算，剩余时间由同一
/// 个结束时刻推导，界面与通知因此不会出现一秒的偏差。
class FocusTimerRequest {
  const FocusTimerRequest({
    required this.notificationId,
    required this.titlePrefix,
    required this.taskTitle,
    required this.modeLabel,
    required this.startedAt,
    required this.endsAt,
    required this.totalSeconds,
    required this.payload,
    this.preparing = false,
    this.endsAtLabel = '',
  });

  final int notificationId;
  final String titlePrefix;
  final String taskTitle;
  final String modeLabel;
  final DateTime startedAt;
  final DateTime endsAt;

  /// 进度条分母；必须为正，服务端会再兜一次底。
  final int totalSeconds;

  /// 点按通知时回传给 Dart 的会话负载。
  final String payload;

  /// 预约准备阶段为 true。
  ///
  /// 原生侧据此选择固定标题（[titlePrefix] 只作旧调用方的兜底），不再从文案
  /// 反推阶段。
  final bool preparing;

  /// 账号时区下的静态预计时刻文案，例如「预计 09:30 进入专注」。
  ///
  /// 由 [FocusNotificationService] 用账号时区渲染成完整句子，原生侧原样放进
  /// 正文；空串时原生侧按本机时区渲染同一个绝对时刻。两种来源都只有一个
  /// 绝对时刻，不会出现第二套时间口径。
  final String endsAtLabel;
}

/// 专注进度前台服务的可测试边界。
///
/// 生产只在 Android 上调用真实通道；桌面端与测试注入的假实现都是空操作，
/// 因此 [FocusNotificationService] 的任何计划逻辑都不依赖真实服务。
abstract interface class FocusTimerServiceGateway {
  Future<void> startOrUpdate(FocusTimerRequest request);

  Future<void> stop();

  /// 精确闹钟能力被系统改写后的事件流（C2），只在能力变为可用时发出。
  ///
  /// 默认没有任何事件：桌面端没有这个概念，测试替身也不必实现它。
  Stream<bool> get exactAlarmPermissionChanges => const Stream.empty();

  /// 取走进程内留存的"精确闹钟能力刚被授予"回执。
  ///
  /// 广播可能早于 Dart 初始化，原生侧先把它记成待办，这里一次性取回。
  Future<bool?> takePendingExactAlarmPermissionChange() async => null;
}

FocusTimerServiceGateway createFocusTimerServiceGateway() => Platform.isAndroid
    ? MethodChannelFocusTimerServiceGateway()
    : const NoopFocusTimerServiceGateway();

/// 非 Android 平台的实现：没有前台服务，也没有任何副作用。
class NoopFocusTimerServiceGateway implements FocusTimerServiceGateway {
  const NoopFocusTimerServiceGateway();

  @override
  Future<void> startOrUpdate(FocusTimerRequest request) async {}

  @override
  Future<void> stop() async {}

  @override
  Stream<bool> get exactAlarmPermissionChanges => const Stream.empty();

  @override
  Future<bool?> takePendingExactAlarmPermissionChange() async => null;
}

/// 生产实现：`com.pacta/focus_timer_service`。
///
/// 启动与更新共用一条通道方法族：[startOrUpdate] 第一次发 `start`，之后的
/// 刷新发 `update`，原生侧两者都按"重绘同一张通知"处理。点按通知由原生侧
/// 反向推送 `notificationTapped`，冷启动的点击则通过
/// [takePendingLaunchPayload] 取走。
class MethodChannelFocusTimerServiceGateway
    implements FocusTimerServiceGateway {
  MethodChannelFocusTimerServiceGateway({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.pacta/focus_timer_service';

  final MethodChannel _channel;

  bool _handlerAttached = false;
  bool _running = false;
  void Function(String payload)? _onTapped;
  final StreamController<bool> _exactAlarmChanges =
      StreamController<bool>.broadcast();

  @override
  Stream<bool> get exactAlarmPermissionChanges => _exactAlarmChanges.stream;

  /// 连接原生侧的点击回调；重复调用只替换回调，不重复注册 handler。
  void attach({void Function(String payload)? onTapped}) {
    _onTapped = onTapped;
    if (_handlerAttached) return;
    _handlerAttached = true;
    _channel.setMethodCallHandler(_handlePlatformCall);
  }

  void detach() {
    if (!_handlerAttached) return;
    _handlerAttached = false;
    _onTapped = null;
    _channel.setMethodCallHandler(null);
  }

  Future<Object?> _handlePlatformCall(MethodCall call) async {
    switch (call.method) {
      case 'notificationTapped':
        final payload = call.arguments;
        if (payload is! String || payload.isEmpty) return null;
        _onTapped?.call(payload);
        return null;
      case 'exactAlarmPermissionChanged':
        // 只转发"能力现在可用"的回执：收回时没有可升级的目标，下一次恢复
        // 或显式重排自然落到 inexact 分支。
        if (call.arguments != true) return null;
        if (!_exactAlarmChanges.isClosed) _exactAlarmChanges.add(true);
        return null;
      default:
        return null;
    }
  }

  /// 冷启动时被通知点按拉起：原生侧留存的一次性负载。
  Future<String?> takePendingLaunchPayload() async {
    try {
      return await _channel.invokeMethod<String>('takePendingLaunchPayload');
    } catch (_) {
      // 宿主没有该能力时等同"没有待处理点击"。
      return null;
    }
  }

  @override
  Future<bool?> takePendingExactAlarmPermissionChange() async {
    try {
      return await _channel.invokeMethod<bool>(
        'takePendingExactAlarmPermissionChange',
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> startOrUpdate(FocusTimerRequest request) async {
    await _channel.invokeMethod<void>(_running ? 'update' : 'start', {
      'notificationId': request.notificationId,
      'titlePrefix': request.titlePrefix,
      'taskTitle': request.taskTitle,
      'modeLabel': request.modeLabel,
      'startedAtMs': request.startedAt.millisecondsSinceEpoch,
      'endsAtMs': request.endsAt.millisecondsSinceEpoch,
      'totalSeconds': request.totalSeconds,
      'payload': request.payload,
      'preparing': request.preparing,
      'endsAtLabel': request.endsAtLabel,
    });
    _running = true;
  }

  @override
  Future<void> stop() async {
    _running = false;
    await _channel.invokeMethod<void>('stop');
  }

  /// 释放事件流；服务 dispose 时调用一次。
  Future<void> dispose() async {
    detach();
    await _exactAlarmChanges.close();
  }
}
