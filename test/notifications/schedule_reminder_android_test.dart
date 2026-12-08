import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/notifications/android_notification_adapter.dart';
import 'package:pacta/src/notifications/focus_device_preferences.dart';
import 'package:pacta/src/notifications/focus_notification_service.dart';
import 'package:pacta/src/notifications/schedule_reminder_plan.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

/// Android 日程提醒的排程契约：精确闹钟能力进出注册身份、逐条异常隔离、
/// 与「专注流程通知」开关解耦、0 分钟准时提醒。
///
/// 全部用例跨平台执行：服务接受 [FocusNotificationService.androidPlatformOverride]，
/// 桌面宿主上也能真实走一遍 Android 分支，因此没有 skip 条件。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    timezone_data.initializeTimeZones();
    timezone.setLocalLocation(timezone.getLocation('Asia/Shanghai'));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // 让插件解析到 Android 实现（真机上的同一条代码路径），平台判定仍由
    // androidPlatformOverride 接管，dart:io 不受影响。
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    // registerWith 只替换全局实例；重复注册同一份实现是幂等的。
    AndroidFlutterLocalNotificationsPlugin.registerWith();
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  // 排程时刻相对真实挂钟取，固定在注入的 now 之后、90 天窗口之内：
  // 插件自己会对「过去时刻」直接抛错，写死的日期迟早会过期。
  final startedAt = DateTime.now().toUtc();
  final now = startedAt.subtract(const Duration(hours: 1));
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');

  /// 相对挂钟的锚点：今天起第 [days] 天的 [hour] 点（UTC）。
  DateTime dayAt(int days, int hour) {
    final base = DateTime.utc(
      startedAt.year,
      startedAt.month,
      startedAt.day,
      hour,
    );
    return base.add(Duration(days: days));
  }

  Schedule schedule({
    String id = 's-1',
    DateTime? startsAt,
    int? reminderMinutesBefore = 10,
    String title = '取快递',
  }) => Schedule(
    id: id,
    title: title,
    startsAt: startsAt ?? dayAt(3, 10),
    endsAt: (startsAt ?? dayAt(3, 10)).add(const Duration(hours: 1)),
    createdAt: DateTime.utc(2026, 11, 1),
    updatedAt: DateTime.utc(2026, 11, 1),
    reminderMinutesBefore: reminderMinutesBefore,
  );

  /// 记录每一次 zonedSchedule 的实参，并可按需抛出一次异常。
  AndroidScheduleRecorder installChannel() {
    final recorder = AndroidScheduleRecorder();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, recorder.handle);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    return recorder;
  }

  _ProbeService buildService({bool exactAllowed = false}) {
    final service = _ProbeService(exactAllowed: exactAllowed, now: () => now);
    addTearDown(service.dispose);
    return service;
  }

  Future<void> signIn(FocusNotificationService service) async {
    await service.updatePreferences(
      const FocusDevicePreferences(
        notificationsEnabled: true,
        backgroundRunningEnabled: true,
      ),
    );
    await service.setUserId('user-a');
  }

  test(
    'Android zonedSchedule carries the stored instant, exact mode and id',
    () async {
      final recorder = installChannel();
      final service = buildService(exactAllowed: true);
      await signIn(service);

      await service.syncScheduleReminders(
        schedules: [schedule()],
        timeZoneId: 'Asia/Tokyo',
      );

      expect(recorder.calls, hasLength(1));
      final call = recorder.calls.single;
      expect(
        call.id,
        greaterThanOrEqualTo(ScheduleReminderPlanner.idSpaceBase),
        reason: '保留命名空间',
      );
      expect(
        ScheduleReminderPlanner.ownsNotificationId(call.id),
        isTrue,
        reason: '日程提醒只能落在 230000 起的保留区间',
      );
      expect(call.title, '日程提醒');
      expect(call.body, contains('取快递（'));
      expect(
        call.scheduledDate.toUtc(),
        dayAt(3, 10).subtract(const Duration(minutes: 10)),
        reason: '按存储时刻减偏移投递',
      );
      expect(call.scheduleMode, 'exactAllowWhileIdle');
      expect(call.payload, startsWith(ScheduleReminderRequest.payloadPrefix));
    },
  );

  test(
    'without the exact capability the same reminder is registered inexactly',
    () async {
      final recorder = installChannel();
      final service = buildService(exactAllowed: false);
      await signIn(service);

      await service.syncScheduleReminders(
        schedules: [schedule()],
        timeZoneId: 'Asia/Tokyo',
      );

      expect(recorder.calls.single.scheduleMode, 'inexactAllowWhileIdle');
    },
  );

  test(
    'granting exact alarms upgrades an already registered reminder',
    () async {
      final recorder = installChannel();
      final service = buildService(exactAllowed: false);
      await signIn(service);

      await service.syncScheduleReminders(
        schedules: [schedule()],
        timeZoneId: 'Asia/Tokyo',
      );
      expect(recorder.calls.single.scheduleMode, 'inexactAllowWhileIdle');

      // 用户在系统设置里允许精确提醒后恢复应用：能力进入注册身份，同一批
      // 提醒必须以 exact 重新登记一次。
      service.exactAllowed = true;
      await service.reconcileSchedulesNow();

      expect(recorder.calls, hasLength(2));
      expect(
        recorder.calls.last.id,
        recorder.calls.first.id,
        reason: '升级沿用同一个 id，队列里不会留下两张',
      );
      expect(recorder.calls.last.scheduleMode, 'exactAllowWhileIdle');
      expect(
        recorder.calls.last.scheduledDate.toUtc(),
        recorder.calls.first.scheduledDate.toUtc(),
        reason: '升级只改精度，不改投递时刻',
      );
    },
  );

  test('an unchanged reminder is not re-registered twice', () async {
    final recorder = installChannel();
    final service = buildService(exactAllowed: true);
    await signIn(service);

    final target = schedule();
    await service.syncScheduleReminders(
      schedules: [target],
      timeZoneId: 'Asia/Tokyo',
    );
    await service.syncScheduleReminders(
      schedules: [target],
      timeZoneId: 'Asia/Tokyo',
    );

    expect(recorder.calls, hasLength(1), reason: '缓存命中不该重复排程');
  });

  test(
    'one failing boundary reminder does not abort the rest of the queue',
    () async {
      final recorder = installChannel();
      final service = buildService(exactAllowed: true);
      await signIn(service);

      final early = schedule(id: 'a-ok', startsAt: dayAt(3, 8), title: '早会');
      final broken = schedule(
        id: 'b-broken',
        startsAt: dayAt(3, 9),
        title: '坏掉的边界',
      );
      final late = schedule(id: 'c-ok', startsAt: dayAt(3, 12), title: '午后');

      // 正文由显示时区渲染；断言只看哪几条排上了，不重复渲染一次时钟。
      final earlyBody = recorder.bodyFor(early, 'Asia/Tokyo');
      final brokenBody = recorder.bodyFor(broken, 'Asia/Tokyo');
      final lateBody = recorder.bodyFor(late, 'Asia/Tokyo');
      // 只让中间那一条抛错：其余两条必须照常排上。
      recorder.failForTitle = brokenBody;
      await service.syncScheduleReminders(
        schedules: [early, broken, late],
        timeZoneId: 'Asia/Tokyo',
      );

      expect(recorder.attemptedBodies, hasLength(3));
      expect(
        recorder.calls.map((call) => call.body),
        containsAll(<String>[earlyBody, lateBody]),
        reason: '单条异常只影响它自己',
      );
      expect(recorder.calls.any((call) => call.body == brokenBody), isFalse);
    },
  );

  test(
    'schedule reminders stay armed while the focus-flow toggle is off',
    () async {
      final recorder = installChannel();
      final service = buildService(exactAllowed: true);
      await service.setUserId('user-a');
      await service.updatePreferences(
        const FocusDevicePreferences(
          notificationsEnabled: false,
          backgroundRunningEnabled: false,
        ),
      );

      await service.syncScheduleReminders(
        schedules: [schedule()],
        timeZoneId: 'Asia/Tokyo',
      );

      expect(recorder.calls, hasLength(1), reason: '日程提醒按自己的开关排程，与专注流程通知解耦');
    },
  );

  test(
    'a 0-minute reminder fires exactly at the stored start instant',
    () async {
      final recorder = installChannel();
      final service = buildService(exactAllowed: true);
      await signIn(service);

      await service.syncScheduleReminders(
        schedules: [schedule(reminderMinutesBefore: 0)],
        timeZoneId: 'Asia/Tokyo',
      );

      expect(
        recorder.calls.single.scheduledDate.toUtc(),
        dayAt(3, 10),
        reason: '准时（0 分钟）就在开始那一刻提醒',
      );
    },
  );

  test(
    'a reminder that already passed is skipped without cancelling others',
    () async {
      final recorder = installChannel();
      final service = buildService(exactAllowed: true);
      await signIn(service);

      await service.syncScheduleReminders(
        schedules: [
          // 开始时刻在 now 之前：这条没有可投递的点了。
          schedule(id: 'past', startsAt: dayAt(-1, 10)),
          schedule(id: 'future'),
        ],
        timeZoneId: 'Asia/Tokyo',
      );

      expect(recorder.calls, hasLength(1));
      expect(recorder.calls.single.body, contains('（'));
    },
  );
}

/// 只记录平台调用的排程记录器；可以按正文让某一条抛错。
class AndroidScheduleRecorder {
  final List<RecordedSchedule> calls = [];
  final List<String> attemptedBodies = [];

  /// 命中该正文的那一条会在平台层被拒绝。
  String? failForTitle;

  /// 与 [ScheduleReminderPlanner] 同一份正文口径，用来定位要打断的那一条。
  String bodyFor(Schedule schedule, String timeZoneId) {
    final plans = ScheduleReminderPlanner.plan(
      schedules: [schedule],
      now: schedule.startsAt.subtract(const Duration(days: 1)),
      timeZoneId: timeZoneId,
      ownerId: 'user-a',
    );
    return plans.single.body;
  }

  Future<Object?> handle(MethodCall call) async {
    // 系统队列的只读视图：插件用它判断这条还在不在，必须回真实内容，
    // 否则缓存命中判定永远落空，同一批提醒会被反复重排。
    if (call.method == 'pendingNotificationRequests') {
      return [
        for (final scheduled in calls)
          <String, Object?>{
            'id': scheduled.id,
            'title': scheduled.title,
            'body': scheduled.body,
            'payload': scheduled.payload,
          },
      ];
    }
    if (call.method != 'zonedSchedule') return null;
    final arguments = call.arguments as Map<Object?, Object?>;
    final body = arguments['body'] as String? ?? '';
    attemptedBodies.add(body);
    if (failForTitle != null && body == failForTitle) {
      throw PlatformException(code: 'exact-alarm-refused', message: body);
    }
    final specifics =
        (arguments['platformSpecifics'] as Map<Object?, Object?>?) ??
        const <Object?, Object?>{};
    calls.add(
      RecordedSchedule(
        id: arguments['id']! as int,
        title: arguments['title'] as String? ?? '',
        body: body,
        payload: arguments['payload'] as String? ?? '',
        scheduleMode: specifics['scheduleMode'] as String? ?? '',
        // 插件按 timeZoneName + 本地钟面下发；解析回绝对时刻再断言。
        scheduledDate: timezone.TZDateTime.parse(
          timezone.getLocation(arguments['timeZoneName'] as String),
          arguments['scheduledDateTimeISO8601'] as String,
        ),
      ),
    );
    return null;
  }
}

class RecordedSchedule {
  const RecordedSchedule({
    required this.id,
    required this.title,
    required this.body,
    required this.payload,
    required this.scheduleMode,
    required this.scheduledDate,
  });

  final int id;
  final String title;
  final String body;
  final String payload;
  final String scheduleMode;
  final timezone.TZDateTime scheduledDate;
}

/// 在桌面宿主上真实执行 Android 分支：平台判定由注入值接管。
class _ProbeService extends FocusNotificationService {
  factory _ProbeService({
    required bool exactAllowed,
    required DateTime Function() now,
  }) {
    // The adapter factory runs from `super`, before any field of this subclass
    // exists; a pre-built mutable box carries the verdict into the closure.
    final verdict = _ExactVerdict(exactAllowed);
    return _ProbeService._(verdict: verdict, now: now);
  }

  _ProbeService._({
    required _ExactVerdict verdict,
    required DateTime Function() now,
  }) : _verdict = verdict,
       super(
         androidPlatformOverride: true,
         preferencesStore: null,
         now: now,
         localTimeZone: () async => 'Asia/Shanghai',
         // 桌面宿主上真实驱动 Android 适配器：平台判定由注入值接管。
         adapterFactory: () => AndroidNotificationDeliveryAdapter(
           now: now,
           exactAlarmsAllowedOverride: () async => verdict.value,
         ),
       );

  final _ExactVerdict _verdict;

  bool get exactAllowed => _verdict.value;

  set exactAllowed(bool value) => _verdict.value = value;
  FocusDevicePreferences _preferences = const FocusDevicePreferences(
    notificationsEnabled: true,
    backgroundRunningEnabled: true,
  );

  @override
  Future<FocusDevicePreferences> getPreferences() async => _preferences;

  @override
  Future<void> updatePreferences(FocusDevicePreferences preferences) async {
    _preferences = preferences;
    await super.updatePreferences(preferences);
  }

  @override
  Future<bool> notificationsAllowed() async => true;

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<bool> exactAlarmsAllowed() async => _verdict.value;

  @override
  Future<bool> requestExactAlarmPermission() async => _verdict.value;
}

class _ExactVerdict {
  _ExactVerdict(this.value);

  bool value;
}
