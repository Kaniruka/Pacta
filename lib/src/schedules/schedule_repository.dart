import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:uuid/uuid.dart';

import '../auth/user_lifecycle.dart';
import '../sync/cloud_auto_upload_signal.dart';
import '../tasks/task_database.dart';
import '../time/pacta_time_zones.dart';
import '../update/business_write_gate.dart';
import 'calendar_import_models.dart';
import 'schedule_migration.dart';
import 'schedule_models.dart';
import 'schedule_repeat.dart';
import 'system_calendar/system_calendar_models.dart';

part 'schedule_repository_crud_part.dart';

/// Pacta-owned schedules. Every write goes through the local database and is
/// carried by the whole-account business snapshot; there is no per-entity
/// remote and no system-calendar write path.
part 'schedule_repository_import_part.dart';
part 'schedule_repository_internal_part.dart';
part 'schedule_repository_read_part.dart';

abstract interface class ScheduleRepository {
  /// Reads the selected range and reports which occurrences would be copied.
  ///
  /// Producing a preview writes no schedule, so cancelling leaves nothing
  /// behind.
  Future<CalendarImportPreview> previewCalendarImport(
    CalendarImportRequest request,
  );

  /// Creates owned copies for [preview], skipping occurrences already owned.
  ///
  /// Existing copies are never rewritten: a user edit or a reschedule stays.
  Future<CalendarImportOutcome> confirmCalendarImport(
    CalendarImportPreview preview,
  );

  Future<Schedule> createSchedule(ScheduleDraft draft);

  Future<Schedule> updateSchedule(String scheduleId, ScheduleDraft draft);

  Future<Schedule> rescheduleSchedule(String scheduleId, ScheduleWindow window);

  /// Removes one owned schedule. Deleting a schedule never touches focus data.
  Future<void> deleteSchedule(String scheduleId);

  Future<Schedule> setScheduleCompletion(
    String scheduleId, {
    required bool isCompleted,
  });

  /// Stores (or clears) the optional reminder offset. Delivery is a separate
  /// concern; an unset offset never produces a notification.
  Future<Schedule> setScheduleReminder(String scheduleId, {int? minutesBefore});

  /// 新建重复日程系列：一条规则 + 有界预生成的实例。
  ///
  /// [timeZoneId] 由调用方注入账号时区（例如 07 的账号时区适配器），仓储
  /// 不读取设备或当前显示时区。非法规则整体拒绝，不落库。
  ///
  /// [reminderMinutesBefore] 是整条系列的提醒模板：0 到 10080 分钟，null 或
  /// 省略表示不提醒。懒展开的新实例继承它，不另存一份规则配置。
  Future<ScheduleSeries> createRecurringSchedule({
    required ScheduleDraft draft,
    required ScheduleRepeatSpec repeat,
    required String timeZoneId,
    int? reminderMinutesBefore,
  });

  /// 改写重复日程的一个实例。
  ///
  /// [ScheduleRepeatScope.onlyThis] 只改写该实例并落库为例外；
  /// [ScheduleRepeatScope.thisAndFuture] 截断原规则、从该实例起新建规则，
  /// 已过去的实例原样保留，不会被当前规则重算。
  ///
  /// [reminderMinutesBefore] 省略（null）表示保留当前作用域已有的提醒配置，
  /// 显式整数（0 到 10080）设置，[clearReminder] 为 true 时清除；两者同时给出
  /// 属于矛盾输入，整体拒绝。只改标题或时间不会意外关掉已有提醒。
  Future<ScheduleRepeatEditResult> editRecurringSchedule(
    String scheduleId, {
    required ScheduleDraft draft,
    required ScheduleRepeatScope scope,
    ScheduleRepeatSpec? repeat,
    int? reminderMinutesBefore,
    bool clearReminder = false,
  });

  /// 当前账号的重复规则（供计划页展示重复设置）。
  Future<List<ScheduleRepeatRule>> getRecurrenceRules();

  /// 既有重复实例的系列级重复摘要：频率/星期取当前分段规则，结束日期取
  /// 整个系列所有存活分段的并集（任一分段不结束则为 null）。
  Future<ScheduleRepeatRule?> getSeriesRepeatRule(String scheduleId);

  /// 在查询范围内补齐尚未生成的实例，返回新生成的实例数。
  ///
  /// 范围必须有界：超出上限整体拒绝，绝不静默截断。
  Future<int> expandRecurrences({required DateTime from, required DateTime to});

  Future<List<Schedule>> getSchedules({DateTime? from, DateTime? to});

  Stream<List<Schedule>> watchSchedules({DateTime? from, DateTime? to});

  /// 按关联的国策卡 id 过滤安排（实时）。
  Stream<List<Schedule>> watchSchedulesForNationalFocusCard(String cardId);

  /// Promotes the legacy calendar-block projection into owned schedule copies,
  /// once per account. Repeated calls report the recorded result.
  Future<SchedulePromotionResult> promoteLegacyCalendarBlocks();

  Future<void> dispose();
}

class LocalScheduleRepository implements ScheduleRepository {
  LocalScheduleRepository({
    required this.database,
    required this.userId,
    UserLifecycleAccess? lifecycleAccess,
    DateTime Function()? now,
    this.autoUploadSignal,
    this.writeGate,
  }) : lifecycleAccess =
           lifecycleAccess ?? const AlwaysActiveUserLifecycleAccess(),
       _now = now ?? DateTime.now;

  final PactaDatabase database;
  final String userId;
  final UserLifecycleAccess lifecycleAccess;

  /// 用户新建、编辑或结算日程后报告自动上传意图；日历浏览触发的重复日程
  /// 懒物化与旧日历投影迁移不报告。
  final CloudAutoUploadSignal? autoUploadSignal;

  /// 强制更新锁定期间冻结业务写入的共享闸门。
  final BusinessWriteGate? writeGate;
  final DateTime Function() _now;

  /// 已经真正建立数据库观察的订阅；未订阅的流不在这里。
  final _watches = <_ScheduleWatch>{};
  bool _disposed = false;
  final _uuid = const Uuid();

  void _markPlanChanged() =>
      autoUploadSignal?.call(CloudAutoUploadScope.planScheduleNotes);

  /// 校验提醒偏移并原样返回：0 到 7 天，null 表示不提醒。
  int? _validatedReminder(int? minutesBefore) {
    if (minutesBefore != null &&
        (minutesBefore < 0 ||
            minutesBefore > maxScheduleReminderMinutesBefore)) {
      throw ArgumentError('提醒时间必须介于开始前 0 分钟到 7 天之间。');
    }
    return minutesBefore;
  }

  @override
  Future<CalendarImportPreview> previewCalendarImport(
    CalendarImportRequest request,
  ) => previewCalendarImportImpl(request);

  @override
  Future<CalendarImportOutcome> confirmCalendarImport(
    CalendarImportPreview preview,
  ) => confirmCalendarImportImpl(preview);

  @override
  Future<Schedule> createSchedule(ScheduleDraft draft) =>
      createScheduleImpl(draft);

  @override
  Future<Schedule> updateSchedule(String scheduleId, ScheduleDraft draft) =>
      updateScheduleImpl(scheduleId, draft);

  @override
  Future<Schedule> rescheduleSchedule(
    String scheduleId,
    ScheduleWindow window,
  ) => rescheduleScheduleImpl(scheduleId, window);

  @override
  Future<void> deleteSchedule(String scheduleId) =>
      deleteScheduleImpl(scheduleId);

  @override
  Future<Schedule> setScheduleCompletion(
    String scheduleId, {
    required bool isCompleted,
  }) => setScheduleCompletionImpl(scheduleId, isCompleted: isCompleted);

  @override
  Future<Schedule> setScheduleReminder(
    String scheduleId, {
    int? minutesBefore,
  }) => setScheduleReminderImpl(scheduleId, minutesBefore: minutesBefore);

  @override
  Future<ScheduleSeries> createRecurringSchedule({
    required ScheduleDraft draft,
    required ScheduleRepeatSpec repeat,
    required String timeZoneId,
    int? reminderMinutesBefore,
  }) => createRecurringScheduleImpl(
    draft: draft,
    repeat: repeat,
    timeZoneId: timeZoneId,
    reminderMinutesBefore: reminderMinutesBefore,
  );

  @override
  Future<ScheduleRepeatEditResult> editRecurringSchedule(
    String scheduleId, {
    required ScheduleDraft draft,
    required ScheduleRepeatScope scope,
    ScheduleRepeatSpec? repeat,
    int? reminderMinutesBefore,
    bool clearReminder = false,
  }) => editRecurringScheduleImpl(
    scheduleId,
    draft: draft,
    scope: scope,
    repeat: repeat,
    reminderMinutesBefore: reminderMinutesBefore,
    clearReminder: clearReminder,
  );

  @override
  Future<List<ScheduleRepeatRule>> getRecurrenceRules() =>
      getRecurrenceRulesImpl();

  @override
  Future<ScheduleRepeatRule?> getSeriesRepeatRule(String scheduleId) =>
      getSeriesRepeatRuleImpl(scheduleId);

  @override
  Future<int> expandRecurrences({
    required DateTime from,
    required DateTime to,
  }) => expandRecurrencesImpl(from: from, to: to);

  @override
  Future<List<Schedule>> getSchedules({DateTime? from, DateTime? to}) =>
      getSchedulesImpl(from: from, to: to);

  @override
  Stream<List<Schedule>> watchSchedules({DateTime? from, DateTime? to}) =>
      watchSchedulesImpl(from: from, to: to);

  @override
  Stream<List<Schedule>> watchSchedulesForNationalFocusCard(String cardId) =>
      watchSchedulesForNationalFocusCardImpl(cardId);

  @override
  Future<SchedulePromotionResult> promoteLegacyCalendarBlocks() =>
      promoteLegacyCalendarBlocksImpl();

  @override
  Future<void> dispose() async {
    // 关掉仍存活的观察，之后任何迟到的查询结果都不会再推给已取消/已切号的
    // 订阅者。只有真正订阅过的观察在这里；未订阅的流没有数据库资源可释放，
    // 也不会被等待。
    _disposed = true;
    final watches = _watches.toList();
    _watches.clear();
    for (final watch in watches) {
      await watch.close();
    }
  }
}

/// 一次 [LocalScheduleRepository.watchSchedules] 订阅背后的数据库观察。
///
/// 触发源是 drift 的表变更通知（本仓储写入、同库另一个仓储实例写入，以及云
/// 快照恢复在事务提交后显式发出的 notifyUpdates），因此边界是"这两张表变了"，
/// 具体内容仍以重新查询为准。范围物化会写行，所以查询自身也会被通知：相同
/// 结果按签名去重，不会把同一份旧数据反复推给订阅者，也不会形成自触发循环。
/// 取消订阅、暂停与仓储关闭都会释放观察，查询途中返回的旧结果直接丢弃。
class _ScheduleWatch {
  _ScheduleWatch({required this.repository, this.from, this.to});

  static const _tickQuery = 'SELECT 1 AS tick';

  final LocalScheduleRepository repository;
  final DateTime? from;
  final DateTime? to;

  late final StreamController<List<Schedule>> _controller =
      StreamController<List<Schedule>>(
        onListen: _start,
        onPause: _stopObservation,
        onResume: _start,
        onCancel: () => unawaited(close()),
      );
  StreamSubscription<void>? _changes;
  Future<void>? _pendingCancel;
  Object? _cancelError;
  StackTrace? _cancelStack;
  String? _signature;
  bool _closed = false;
  bool _running = false;
  bool _rerun = false;

  Stream<List<Schedule>> get stream => _controller.stream;

  PactaDatabase get _database => repository.database;

  /// 建立数据库观察（首次订阅与从暂停恢复都走这里）。
  ///
  /// 从未订阅的流不注册、不建连：没有数据库资源可释放，也不会被关闭流程
  /// 等待。
  void _start() {
    if (_closed || _changes != null) return;
    if (repository._disposed) {
      // 仓储已关闭：不再碰数据库，直接把这条流结束掉。
      unawaited(close());
      return;
    }
    repository._watches.add(this);
    _changes = _database
        .customSelect(
          _tickQuery,
          readsFrom: {
            _database.localSchedules,
            _database.localScheduleRecurrences,
          },
        )
        .watch()
        .listen((_) => unawaited(_refresh()), onError: _emitError);
  }

  /// 暂停或关闭时释放数据库观察。
  ///
  /// 暂停的订阅不再占着连接，也不会有新事件排队进来；恢复订阅会重新建连并
  /// 重读一次当前结果，所以暂停期间的变更不会丢，也不会积压成队列。
  void _stopObservation() {
    final changes = _changes;
    _changes = null;
    if (changes == null) return;
    // 取消失败不在这里吞掉：记下来交给 close() 重抛，让生命周期边界看到。
    final cancellation = changes.cancel().catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      _cancelError = error;
      _cancelStack = stackTrace;
    });
    // 上一次（暂停后再暂停）的取消也要结算完，不能因为被覆盖就丢掉失败。
    final previous = _pendingCancel;
    _pendingCancel = previous == null
        ? cancellation
        : previous.then((_) => cancellation);
  }

  Future<void> _refresh() async {
    if (_closed || _controller.isClosed) return;
    if (_running) {
      // 本轮查询自己的物化写入会再发一次通知：合并成一次重读，不排成队列。
      _rerun = true;
      return;
    }
    _running = true;
    try {
      do {
        _rerun = false;
        final List<Schedule> schedules;
        try {
          schedules = await repository.getSchedules(from: from, to: to);
        } catch (error, stackTrace) {
          _emitError(error, stackTrace);
          return;
        }
        // 取消或关闭可能发生在查询途中：旧结果绝不推给已经离开的订阅者。
        if (_closed || _controller.isClosed) return;
        final signature = _signatureOf(schedules);
        if (signature == _signature) continue;
        _signature = signature;
        _controller.add(schedules);
      } while (_rerun);
    } finally {
      _running = false;
    }
  }

  void _emitError(Object error, [StackTrace? stackTrace]) {
    if (_closed || _controller.isClosed) return;
    _controller.addError(error, stackTrace);
  }

  /// 停止观察并结束这条流。
  ///
  /// 数据库观察在这里结算；但控制器的 done 绝不等待：单订阅控制器在从未被
  /// 订阅、或订阅仍处于暂停时，done 事件没有消费者，等它会把 dispose 挂死。
  /// 取消失败不会被当作成功，关闭后原样重抛。
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    repository._forgetWatch(this);
    _stopObservation();
    final pending = _pendingCancel;
    _pendingCancel = null;
    if (pending != null) await pending;
    unawaited(_controller.close());
    final error = _cancelError;
    if (error != null) {
      Error.throwWithStackTrace(error, _cancelStack ?? StackTrace.current);
    }
  }

  /// 完整可观察值的去重签名。
  ///
  /// 只比身份与 updatedAt 不够：updatedAt 是每个客户端本地的写入序号，两台
  /// 设备在同一个受控时钟上各改一次会得到完全相同的值，快照恢复后内容变了
  /// 也不会推送。这里用 jsonEncode 对结构编码，逐字段比较——结构性编码不会
  /// 因为字段里含有分隔符而碰撞，也不会漏掉 notes、taskId、提醒、全天日期、
  /// 完成时间与重复元数据。
  String _signatureOf(List<Schedule> schedules) => jsonEncode([
    for (final schedule in schedules)
      [
        schedule.id,
        schedule.title,
        schedule.notes,
        schedule.startsAt.toUtc().toIso8601String(),
        schedule.endsAt.toUtc().toIso8601String(),
        schedule.allDay,
        schedule.allDayStartDate,
        schedule.allDayEndDateExclusive,
        schedule.isCompleted,
        schedule.completedAt?.toUtc().toIso8601String(),
        schedule.taskId,
        schedule.reminderMinutesBefore,
        schedule.origin.storageValue,
        schedule.sourceIds,
        schedule.sourceNames,
        schedule.sourceEventId,
        schedule.occurrenceId,
        schedule.eventIdentity,
        schedule.recurrenceId,
        schedule.recurrenceSeriesId,
        schedule.recurrenceDate,
        schedule.recurrenceTimeZoneId,
        schedule.recurrenceStartMinutes,
        schedule.isRecurrenceException,
        schedule.isRecurrenceCancelled,
        schedule.createdAt.toUtc().toIso8601String(),
        schedule.updatedAt.toUtc().toIso8601String(),
      ],
  ]);
}

/// Identity sets used to skip already owned import copies.
class _ImportIdentityIndex {
  final Map<String, List<CalendarImportAlias>> aliasesBySchedule = {};
  final Set<String> legacyIdentities = {};

  void addAliases(String scheduleId, Iterable<CalendarImportAlias> aliases) {
    final owned = aliasesBySchedule.putIfAbsent(
      scheduleId,
      () => <CalendarImportAlias>[],
    );
    final known = {for (final alias in owned) alias.encode()};
    for (final alias in aliases) {
      if (known.add(alias.encode())) owned.add(alias);
    }
  }
}

/// 未登录或快照未启用时使用的空实现：页面保持可见，但没有任何写入路径。
class UnavailableScheduleRepository implements ScheduleRepository {
  const UnavailableScheduleRepository();

  @override
  Future<CalendarImportPreview> previewCalendarImport(
    CalendarImportRequest request,
  ) => _unavailable();

  @override
  Future<CalendarImportOutcome> confirmCalendarImport(
    CalendarImportPreview preview,
  ) => _unavailable();

  @override
  Future<ScheduleSeries> createRecurringSchedule({
    required ScheduleDraft draft,
    required ScheduleRepeatSpec repeat,
    required String timeZoneId,
    int? reminderMinutesBefore,
  }) => _unavailable();

  @override
  Future<ScheduleRepeatEditResult> editRecurringSchedule(
    String scheduleId, {
    required ScheduleDraft draft,
    required ScheduleRepeatScope scope,
    ScheduleRepeatSpec? repeat,
    int? reminderMinutesBefore,
    bool clearReminder = false,
  }) => _unavailable();

  @override
  Future<List<ScheduleRepeatRule>> getRecurrenceRules() async => const [];

  @override
  Future<ScheduleRepeatRule?> getSeriesRepeatRule(String scheduleId) async =>
      null;

  @override
  Future<int> expandRecurrences({
    required DateTime from,
    required DateTime to,
  }) async => 0;

  @override
  Future<Schedule> createSchedule(ScheduleDraft draft) => _unavailable();

  @override
  Future<Schedule> updateSchedule(String scheduleId, ScheduleDraft draft) =>
      _unavailable();

  @override
  Future<Schedule> rescheduleSchedule(
    String scheduleId,
    ScheduleWindow window,
  ) => _unavailable();

  @override
  Future<void> deleteSchedule(String scheduleId) => _unavailable();

  @override
  Future<Schedule> setScheduleCompletion(
    String scheduleId, {
    required bool isCompleted,
  }) => _unavailable();

  @override
  Future<Schedule> setScheduleReminder(
    String scheduleId, {
    int? minutesBefore,
  }) => _unavailable();

  @override
  Future<List<Schedule>> getSchedules({DateTime? from, DateTime? to}) async =>
      const [];

  @override
  Stream<List<Schedule>> watchSchedules({DateTime? from, DateTime? to}) =>
      Stream.value(const []);

  @override
  Stream<List<Schedule>> watchSchedulesForNationalFocusCard(String cardId) =>
      Stream.value(const []);

  @override
  Future<SchedulePromotionResult> promoteLegacyCalendarBlocks() =>
      _unavailable();

  @override
  Future<void> dispose() async {}

  Future<T> _unavailable<T>() async => throw StateError('日程功能需要登录后使用。');
}
