import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as timezone;

import '../focus/focus_models.dart';
import '../focus/focus_repository.dart';
import '../national_focus/national_focus_lighting_log_repository.dart';
import '../national_focus/national_focus_models.dart';
import '../national_focus/national_focus_repository.dart';
import '../profile/profile_models.dart';
import '../profile/profile_repository.dart';
import '../schedules/schedule_models.dart';
import '../schedules/schedule_repository.dart';
import '../tasks/task_models.dart';
import '../tasks/task_repository.dart';
import '../time/account_time_zone.dart';
import '../time/pacta_time_zones.dart';

/// 账号显示时区公民日的 `YYYY-MM-DD` 键；随手记与点亮日志共用同一形状。
String boardDateKey(DateTime day, {String? accountTimeZoneId}) {
  final location = PactaTimeZones.location(
    AccountTimeZones.effectiveId(accountTimeZoneId),
  );
  // 以当地正午为锚点，避开夏令时在午夜跳变时可能落到相邻日期的问题。
  final civil = timezone.TZDateTime(location, day.year, day.month, day.day, 12);
  return AccountTimeZones.civilDateKey(
    civil,
    accountTimeZoneId: accountTimeZoneId,
  );
}

/// Immutable board projection for one account and one display month.
///
/// Every value the board renders comes from here: the account zone gate, pinned
/// goals, the focus heat month, the national-focus status for the selected day,
/// and the read-only schedules. Derived day values are computed on this object,
/// so the widget never re-derives a time zone boundary itself.
class BoardCalendarState {
  const BoardCalendarState({
    required this.now,
    this.displayTimeZoneId,
    this.checkpointTimeZoneId,
    this.zoneResolved = false,
    this.goals = const <Goal>[],
    this.accountFailed = false,
    this.goalsFailed = false,
    this.month,
    this.selectedDay,
    this.metrics,
    this.error,
    this.loading = true,
    this.cards,
    this.cardsFailed = false,
    this.failures = const <NationalFocusFailure>[],
    this.failuresFailed = false,
    this.schedules = const <Schedule>[],
    this.schedulesError,
    this.schedulesLoading = true,
    this.lightingLogs = const <NationalFocusLightingLog>[],
    this.lightingLoading = true,
    this.lightingFailed = false,
  });

  final DateTime Function() now;

  /// 账号显示时区；null 表示账号资料尚未解析完成（门禁，不发查询）。
  final String? displayTimeZoneId;

  /// 国策检查点时区（未设账号时区时回落 Asia/Shanghai）；用于对照设备时间。
  final String? checkpointTimeZoneId;

  /// 账号时区是否已经解析（首次值或首次错误都算解析完成）。
  final bool zoneResolved;

  final List<Goal> goals;
  final bool accountFailed;
  final bool goalsFailed;

  /// 当前展示的月份（UTC 日期值，只取年月）与正在查询的月份是同一个；
  /// 账号时区未解析时为 null。
  final DateTime? month;
  final int? selectedDay;
  final FocusMonthMetrics? metrics;
  final Object? error;
  final bool loading;

  final List<NationalFocusCard>? cards;
  final bool cardsFailed;
  final List<NationalFocusFailure> failures;
  final bool failuresFailed;

  final List<Schedule> schedules;
  final Object? schedulesError;
  final bool schedulesLoading;

  /// 当月手动点亮/复亮日志（R7）；只有真实记录，不做任何历史推断。
  final List<NationalFocusLightingLog> lightingLogs;
  final bool lightingLoading;
  final bool lightingFailed;

  DateTime get _instant => now();

  DateTime dayInZone(DateTime instant) {
    final zoneId = displayTimeZoneId;
    if (zoneId == null) {
      final local = instant.toLocal();
      return DateTime.utc(local.year, local.month, local.day);
    }
    final local = timezone.TZDateTime.from(
      instant.toUtc(),
      PactaTimeZones.location(zoneId),
    );
    return DateTime.utc(local.year, local.month, local.day);
  }

  DateTime get todayInZone => dayInZone(_instant);

  DateTime get currentMonthInZone {
    final today = todayInZone;
    return DateTime.utc(today.year, today.month);
  }

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// 顶槽与日期详情共用的选中日：月份还没解析时按账号时区里的今天兜底，
  /// 两处永远指向同一天，不会一个说 12 日、另一个说今天。
  DateTime get selectedDate {
    final shownMonth = month ?? currentMonthInZone;
    final day = selectedDay ?? defaultDayFor(shownMonth, metrics);
    return DateTime.utc(shownMonth.year, shownMonth.month, day);
  }

  /// 默认选中日：本月今天 → 本月最后一个有记录的日子 → 第 1 日。
  int defaultDayFor(DateTime shownMonth, FocusMonthMetrics? metrics) {
    final today = todayInZone;
    if (today.year == shownMonth.year && today.month == shownMonth.month) {
      return today.day;
    }
    final days = metrics?.days ?? const <FocusActivityDay>[];
    for (final day in days.reversed) {
      if (day.activeSeconds > 0 && day.date.month == shownMonth.month) {
        return day.date.day;
      }
    }
    return 1;
  }

  /// 失败记录按账号显示时区归到自然日；检查点时刻本身按账号时区当地 04:00
  /// 结算，设备时区只决定这一行的归类与显示。
  Map<DateTime, List<NationalFocusFailure>> get failuresByDay {
    final grouped = <DateTime, List<NationalFocusFailure>>{};
    for (final failure in failures) {
      final day = dayInZone(failure.checkpointAt);
      grouped.putIfAbsent(day, () => <NationalFocusFailure>[]).add(failure);
    }
    return grouped;
  }

  List<NationalFocusFailure> failuresOn(DateTime day) =>
      failuresByDay[DateTime.utc(day.year, day.month, day.day)] ??
      const <NationalFocusFailure>[];

  /// 某一天的手动点亮记录；日期归属已在写入时按账号显示时区定死。
  List<NationalFocusLightingLog> lightingsOn(DateTime day) {
    final dateKey = boardDateKey(day, accountTimeZoneId: displayTimeZoneId);
    return [
      for (final log in lightingLogs)
        if (log.dateKey == dateKey) log,
    ];
  }

  List<Goal> get pinnedGoals => [
    for (final goal in goals)
      if (goal.isPinned) goal,
  ];
}

/// Owns the board's five repository streams and the selected-day projection.
///
/// Profile, goals, focus month metrics, national-focus cards/failures and
/// schedules are fused here; checkpoint settlement and the one-minute refresh
/// also live here. The board page and the fused card only render [state].
class BoardCalendarController extends ChangeNotifier {
  BoardCalendarController({
    required this.profileRepository,
    required this.taskRepository,
    required this.focusRepository,
    required this.nationalFocusRepository,
    this.scheduleRepository,
    this.lightingLogRepository,
    required this.now,
    DateTime? initialMonth,
  }) : _monthOverride = initialMonth == null
           ? null
           : DateTime.utc(initialMonth.year, initialMonth.month) {
    _subscribeProfile();
    _subscribeGoals();
    _subscribeCards();
    _subscribeFailures();
    _settleDueCheckpoints();
    _checkpointTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshCheckpoint(),
    );
    _restartMonth(notify: false);
  }

  final ProfileRepository profileRepository;
  final TaskRepository taskRepository;
  final FocusRepository focusRepository;
  final NationalFocusRepository nationalFocusRepository;
  final ScheduleRepository? scheduleRepository;
  final NationalFocusLightingLogRepository? lightingLogRepository;
  final DateTime Function() now;

  StreamSubscription<ProfileAccount>? _profileSubscription;
  StreamSubscription<List<Goal>>? _goalsSubscription;
  StreamSubscription<FocusMonthMetrics>? _monthSubscription;
  StreamSubscription<List<NationalFocusCard>>? _cardsSubscription;
  StreamSubscription<List<NationalFocusFailure>>? _failuresSubscription;
  StreamSubscription<List<Schedule>>? _scheduleSubscription;
  StreamSubscription<List<NationalFocusLightingLog>>? _lightingSubscription;
  Timer? _checkpointTimer;

  DateTime? _monthOverride;

  String _displayTimeZoneId = AccountTimeZones.fallbackId;
  String _checkpointTimeZoneId =
      AccountTimeZones.defaultNationalFocusTimeZoneId;
  List<Goal> _goals = const <Goal>[];
  bool _accountFailed = false;
  bool _goalsFailed = false;
  bool _profileResolved = false;

  DateTime? _month;
  int? _selectedDay;
  FocusMonthMetrics? _metrics;
  Object? _error;
  bool _loading = true;
  int _generation = 0;

  List<NationalFocusCard>? _cards;
  bool _cardsFailed = false;
  List<NationalFocusFailure> _failures = const <NationalFocusFailure>[];
  bool _failuresFailed = false;

  List<Schedule> _schedules = const <Schedule>[];
  Object? _schedulesError;
  bool _schedulesLoading = true;
  int _scheduleGeneration = 0;

  List<NationalFocusLightingLog> _lightingLogs =
      const <NationalFocusLightingLog>[];
  bool _lightingLoading = true;
  bool _lightingFailed = false;
  int _lightingGeneration = 0;

  bool _disposed = false;

  BoardCalendarState get state => BoardCalendarState(
    now: now,
    displayTimeZoneId: _profileResolved ? _displayTimeZoneId : null,
    checkpointTimeZoneId: _profileResolved ? _checkpointTimeZoneId : null,
    zoneResolved: _profileResolved,
    goals: _goals,
    accountFailed: _accountFailed,
    goalsFailed: _goalsFailed,
    month: _month,
    selectedDay: _selectedDay,
    metrics: _metrics,
    error: _error,
    loading: _loading,
    cards: _cards,
    cardsFailed: _cardsFailed,
    failures: _failures,
    failuresFailed: _failuresFailed,
    schedules: _schedules,
    schedulesError: _schedulesError,
    schedulesLoading: _schedulesLoading,
    lightingLogs: _lightingLogs,
    lightingLoading: _lightingLoading,
    lightingFailed: _lightingFailed,
  );

  String? get effectiveZoneId => _profileResolved ? _displayTimeZoneId : null;

  void showMonth(int year, int month) {
    _monthOverride = DateTime.utc(year, month);
    _selectedDay = null;
    _restartMonth();
  }

  void selectDay(int? day) {
    if (_selectedDay == day) return;
    _selectedDay = day;
    _notify();
  }

  /// Re-subscribes the visible month's schedules after a read failure.
  void retrySchedules() {
    _restartSchedules();
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _checkpointTimer?.cancel();
    _cancel(_profileSubscription);
    _cancel(_goalsSubscription);
    _cancel(_monthSubscription);
    _cancel(_cardsSubscription);
    _cancel(_failuresSubscription);
    _cancel(_scheduleSubscription);
    _cancel(_lightingSubscription);
    super.dispose();
  }

  void _cancel(StreamSubscription<Object?>? subscription) {
    if (subscription != null) unawaited(subscription.cancel());
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _subscribeProfile() {
    _profileSubscription = profileRepository.watchProfile().listen(
      (profile) {
        _accountFailed = false;
        _profileResolved = true;
        _displayTimeZoneId = AccountTimeZones.effectiveId(
          profile.displayTimeZoneId,
        );
        _checkpointTimeZoneId = AccountTimeZones.checkpointTimeZoneId(
          profile.displayTimeZoneId,
        );
        // 时区门禁变化会改变展示月份与查询身份：按新时区重新订阅。
        _restartMonth();
      },
      onError: (Object error, StackTrace stackTrace) {
        _accountFailed = true;
        _profileResolved = true;
        _restartMonth();
      },
    );
  }

  void _subscribeGoals() {
    _goalsSubscription = taskRepository.watchGoals().listen(
      (goals) {
        _goals = goals;
        _goalsFailed = false;
        _notify();
      },
      onError: (Object error, StackTrace stackTrace) {
        _goals = const <Goal>[];
        _goalsFailed = true;
        _notify();
      },
    );
  }

  void _subscribeCards() {
    _cancel(_cardsSubscription);
    _cardsSubscription = nationalFocusRepository.watchTreeCards().listen(
      (cards) {
        _cards = cards;
        _cardsFailed = false;
        _notify();
      },
      onError: (Object error, StackTrace stackTrace) {
        _cards = null;
        _cardsFailed = true;
        _notify();
      },
    );
  }

  void _subscribeFailures() {
    _cancel(_failuresSubscription);
    _failuresSubscription = nationalFocusRepository.watchFailures().listen(
      (failures) {
        _failures = failures;
        _failuresFailed = false;
        _notify();
      },
      onError: (Object error, StackTrace stackTrace) {
        _failures = const <NationalFocusFailure>[];
        _failuresFailed = true;
        _notify();
      },
    );
  }

  void _settleDueCheckpoints() {
    unawaited(
      nationalFocusRepository.settleDueCheckpoints().catchError((Object _) {}),
    );
  }

  void _refreshCheckpoint() {
    _settleDueCheckpoints();
    _notify();
  }

  /// 丢弃旧月投影并（在账号时区已解析时）重新查询。
  void _restartMonth({bool notify = true}) {
    final generation = ++_generation;
    _cancel(_monthSubscription);
    _monthSubscription = null;

    final zoneId = effectiveZoneId;
    final month = zoneId == null
        ? null
        : (_monthOverride ??
              DateTime.utc(state.todayInZone.year, state.todayInZone.month));
    final monthChanged = month != _month;
    _month = month;

    _loading = true;
    _error = null;
    _metrics = null;
    if (monthChanged) _selectedDay = null;

    // 安排与月投影同属“展示月份 + 账号时区”的一份订阅：这里一起换源。
    _restartSchedules();
    _restartLightingLogs();

    // 账号时区未知：不查询、也不画兜底时区的数字。
    if (zoneId == null || month == null) {
      if (notify) _notify();
      return;
    }

    try {
      _monthSubscription = focusRepository
          .watchMonthMetrics(timeZoneId: zoneId, month: month)
          .listen(
            (metrics) {
              if (_disposed || generation != _generation) return;
              _metrics = metrics;
              _loading = false;
              _error = null;
              _notify();
            },
            onError: (Object error, StackTrace stackTrace) {
              if (_disposed || generation != _generation) return;
              _metrics = null;
              _loading = false;
              _error = error;
              _notify();
            },
          );
    } catch (error) {
      _metrics = null;
      _loading = false;
      _error = error;
    }
    if (notify) _notify();
  }

  /// 订阅展示月份的只读安排。
  ///
  /// 账号时区解析前不查询；仓储、时区或月份一变就先清空旧行并置加载态，
  /// 因此上一账号/上一月的安排标题与格底小点绝不会在首帧闪一下。
  void _restartSchedules() {
    final generation = ++_scheduleGeneration;
    _cancel(_scheduleSubscription);
    _scheduleSubscription = null;
    _schedules = const <Schedule>[];
    _schedulesError = null;
    _schedulesLoading = true;

    final repository = scheduleRepository;
    final zoneId = effectiveZoneId;
    final month = _month;
    if (repository == null || zoneId == null || month == null) return;

    // 与 PlanCalendarView._sourceFor 完全一致的账号时区边界：
    // 月初往前一天、下月初往后两天，覆盖时区偏移与全天日程的 UTC 午夜边界。
    final location = PactaTimeZones.location(zoneId);
    final from = timezone.TZDateTime(
      location,
      month.year,
      month.month,
      1,
    ).toUtc().subtract(const Duration(days: 1));
    final to = timezone.TZDateTime(
      location,
      month.year,
      month.month + 1,
      1,
    ).toUtc().add(const Duration(days: 2));
    try {
      _scheduleSubscription = repository
          .watchSchedules(from: from, to: to)
          .listen(
            (rows) {
              if (_disposed || generation != _scheduleGeneration) return;
              _schedules = rows;
              _schedulesError = null;
              _schedulesLoading = false;
              _notify();
            },
            onError: (Object error, StackTrace stackTrace) {
              if (_disposed || generation != _scheduleGeneration) return;
              // 失败不是空内容：清掉旧行，把错误留给可见的重试入口。
              _schedules = const <Schedule>[];
              _schedulesError = error;
              _schedulesLoading = false;
              _notify();
            },
          );
    } catch (error) {
      // 不可用的仓储会在调用时就抛：同样给可见失败，而不是“没有安排”。
      _schedules = const <Schedule>[];
      _schedulesError = error;
      _schedulesLoading = false;
    }
  }

  /// 订阅展示月份的手动点亮日志（R7）。
  ///
  /// 时区未解析或仓储缺失时不查询，也不把“没有数据”画成“没有点亮”：
  /// 热力月历只会在拿到确定结果后画金点。
  void _restartLightingLogs() {
    final generation = ++_lightingGeneration;
    _cancel(_lightingSubscription);
    _lightingSubscription = null;
    _lightingLogs = const <NationalFocusLightingLog>[];
    _lightingLoading = true;
    _lightingFailed = false;

    final repository = lightingLogRepository;
    final zoneId = effectiveZoneId;
    final month = _month;
    if (repository == null || zoneId == null || month == null) return;

    final from = boardDateKey(
      DateTime(month.year, month.month, 1),
      accountTimeZoneId: zoneId,
    );
    final to = boardDateKey(
      DateTime(month.year, month.month + 1, 0),
      accountTimeZoneId: zoneId,
    );
    try {
      _lightingSubscription = repository
          .watchByDateRange(fromDateKey: from, toDateKey: to)
          .listen(
            (logs) {
              if (_disposed || generation != _lightingGeneration) return;
              _lightingLogs = logs;
              _lightingFailed = false;
              _lightingLoading = false;
              _notify();
            },
            onError: (Object error, StackTrace stackTrace) {
              if (_disposed || generation != _lightingGeneration) return;
              _lightingLogs = const <NationalFocusLightingLog>[];
              _lightingFailed = true;
              _lightingLoading = false;
              _notify();
            },
          );
    } catch (error) {
      _lightingLogs = const <NationalFocusLightingLog>[];
      _lightingFailed = true;
      _lightingLoading = false;
    }
  }
}
