part of 'plan_calendar_view.dart';

const double _narrowHeaderWidth = 480;

extension _PlanCalendarStream on _PlanCalendarViewState {
  DateTime _nowInZone() => timezone.TZDateTime.from(
    (widget.now ?? DateTime.now)().toUtc(),
    _location,
  );

  Future<void> _loadAlmanac() async {
    final almanac = await loadCalendarAlmanac();
    if (!mounted || almanac.isEmpty) return;
    updateState(() => _almanac = almanac);
  }

  /// 用户自己换了日子/月份：通知带来的强调与在途请求一起失效。
  void _clearHighlightedSchedule() {
    _highlightedScheduleId = null;
    _targetRequest += 1;
  }

  /// 通知指向的安排若被改期，就跟它当前所在的账号时区日走。
  ///
  /// 月视图只订阅当前月的窗口，所以这里按 id 做一次**只读**的全量读取：
  /// 命中当前账号的安排就移到它所在的那一天；id 已不存在（删除或不属于
  /// 本账号）时保留负载日期，不猜、不写、不建专注。
  Future<void> _resolveHighlightedSchedule() async {
    final id = _highlightedScheduleId;
    if (id == null) return;
    // 捕获本次请求的来源与代次：等待期间仓储/账号所有者/时区/目标日可能
    // 已经换掉，旧结果即使命中同一个 id 也不能改写新账号的日期。
    final repository = widget.repository;
    final zoneId = widget.displayTimeZoneId;
    final request = ++_targetRequest;
    final List<Schedule> schedules;
    try {
      schedules = await repository.getSchedules();
    } catch (_) {
      return;
    }
    if (!mounted || request != _targetRequest) return;
    if (_highlightedScheduleId != id) return;
    if (!identical(widget.repository, repository)) return;
    if (widget.displayTimeZoneId != zoneId) return;
    Schedule? match;
    for (final schedule in schedules) {
      if (schedule.id != id) continue;
      match = schedule;
      break;
    }
    if (match == null) return;
    final days = scheduleDays(match, widget.displayTimeZoneId);
    if (days.isEmpty || days.contains(_selectedDay)) return;
    final sorted = days.toList()..sort();
    final day = sorted.firstWhere(
      (candidate) =>
          candidate.year == _selectedDay.year &&
          candidate.month == _selectedDay.month,
      orElse: () => sorted.first,
    );
    updateState(() {
      _selectedDay = day;
      _visibleMonth = DateTime(day.year, day.month);
    });
  }

  timezone.TZDateTime _zoned(DateTime date, {int hour = 0, int minute = 0}) =>
      timezone.TZDateTime(
        _location,
        date.year,
        date.month,
        date.day,
        hour,
        minute,
      );

  DateTime _utcStart(DateTime date) => _zoned(date).toUtc();

  void _ensureScheduleStream(_ScheduleSource source) {
    final current = _scheduleSource;
    if (current != null && current.matches(source)) return;
    _scheduleSource = source;
    // 旧 rows 属于上一 owner/窗口：新流首个事件到达前不得继续显示。
    _schedules = const <Schedule>[];
    _schedulesError = null;
    _loadingSchedules = true;
    _subscribe(source);
  }

  void _subscribe(_ScheduleSource source) {
    final previous = _scheduleSubscription;
    _sourceGeneration += 1;
    final generation = _sourceGeneration;
    try {
      _scheduleSubscription = source.repository
          .watchSchedules(from: source.from, to: source.to)
          .listen(
            (rows) => _applySchedules(generation, rows),
            onError: (Object error, StackTrace stackTrace) =>
                _applySchedulesError(generation, error),
            onDone: () => _applySchedulesDone(generation),
          );
    } catch (error) {
      // 已释放或不可用的仓储会在调用时就抛：同样要给可见失败，而不是空安排。
      _scheduleSubscription = null;
      _applySchedulesError(generation, error);
    }
    unawaited(previous?.cancel());
  }

  /// 只接受当前代次的结果：换源后的迟到事件不得回显。
  void _applySchedules(int generation, List<Schedule> rows) =>
      _mutateSchedules(generation, () {
        _schedules = rows;
        _schedulesError = null;
        _loadingSchedules = false;
      });

  void _applySchedulesError(int generation, Object error) =>
      _mutateSchedules(generation, () {
        // 失败不是空内容：清掉上一源的行，把错误留给可见的重试入口。
        _schedules = const <Schedule>[];
        _schedulesError = error;
        _loadingSchedules = false;
      });

  void _applySchedulesDone(int generation) => _mutateSchedules(generation, () {
    _loadingSchedules = false;
  });

  void _mutateSchedules(int generation, VoidCallback change) {
    if (!mounted || generation != _sourceGeneration) return;
    // 同步流可能在 build 期间回灌：推到本帧之后再 setState。
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) {
        if (!mounted || generation != _sourceGeneration) return;
        updateState(change);
      });
      return;
    }
    updateState(change);
  }

  /// 只读重试：重新订阅当前源，不改动任何安排。
  void _retrySchedules() {
    final source = _scheduleSource;
    if (source == null) return;
    updateState(() {
      _schedules = const <Schedule>[];
      _schedulesError = null;
      _loadingSchedules = true;
    });
    _subscribe(source);
  }
}
