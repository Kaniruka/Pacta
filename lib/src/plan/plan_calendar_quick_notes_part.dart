part of 'plan_calendar_view.dart';

/// 可见月份内随手记的读取与刷新（R2）。
///
/// 随手记是独立业务表，不并入日程流：一个月只做一次区间读取，保存、编辑或
/// 删除后按同一个月重读。读失败不会被渲染成“这一天没有记录”，而是把错误交给
/// 日历里的可见重试入口。
extension _PlanCalendarQuickNotes on _PlanCalendarViewState {
  /// 读取身份：仓储与可见月份两者都没变时复用同一份结果。
  void _ensureQuickNotes() {
    final repository = widget.quickNoteRepository;
    if (repository == null) {
      if (_monthNotes.isNotEmpty || _notesError != null || _loadingNotes) {
        _monthNotes = const <QuickNote>[];
        _notesError = null;
        _loadingNotes = false;
      }
      _quickNoteSource = null;
      _quickNoteMonth = null;
      return;
    }
    final sameSource =
        identical(_quickNoteSource, repository) &&
        _quickNoteMonth == _visibleMonth;
    if (sameSource) return;
    _quickNoteSource = repository;
    _quickNoteMonth = _visibleMonth;
    _monthNotes = const <QuickNote>[];
    _notesError = null;
    _loadingNotes = true;
    unawaited(_readQuickNotes(repository, _visibleMonth));
  }

  Future<void> _readQuickNotes(
    QuickNoteRepository repository,
    DateTime month,
  ) async {
    final generation = ++_notesGeneration;
    try {
      final notes = await repository.listByDateRange(
        fromDateKey: _dayStorageKey(DateTime(month.year, month.month, 1)),
        toDateKey: _dayStorageKey(DateTime(month.year, month.month + 1, 0)),
      );
      if (!mounted || generation != _notesGeneration) return;
      updateState(() {
        _monthNotes = notes;
        _notesError = null;
        _loadingNotes = false;
      });
    } catch (error) {
      if (!mounted || generation != _notesGeneration) return;
      updateState(() {
        _monthNotes = const <QuickNote>[];
        _notesError = error;
        _loadingNotes = false;
      });
    }
  }

  /// 保存、编辑或删除后重读当前月份；失败同样由区块自行提示。
  Future<void> _reloadQuickNotes() async {
    final repository = widget.quickNoteRepository;
    if (repository == null) return;
    await _readQuickNotes(repository, _visibleMonth);
  }

  void _retryQuickNotes() {
    final repository = widget.quickNoteRepository;
    if (repository == null) return;
    updateState(() {
      _notesError = null;
      _loadingNotes = true;
    });
    unawaited(_readQuickNotes(repository, _visibleMonth));
  }

  /// 某一天已有的随手记（日期键是账号显示时区的公民日）。
  List<QuickNote> _quickNotesOn(DateTime day) {
    final dateKey = _dayStorageKey(day);
    return [
      for (final note in _monthNotes)
        if (note.dateKey == dateKey) note,
    ];
  }

  /// 月网格用的日期键集合：有记录的日子画主蓝实心微点。
  Set<String> get _quickNoteDateKeys => {
    for (final note in _monthNotes) note.dateKey,
  };
}
