part of 'schedule_editor_dialogs.dart';

class _PactaEditorSheetFrame extends StatelessWidget {
  const _PactaEditorSheetFrame({
    required this.sheetKey,
    required this.title,
    required this.scrollController,
    required this.content,
    required this.actions,
    required this.topInset,
  });

  final Key sheetKey;
  final String title;
  final ScrollController scrollController;
  final Widget content;
  final Widget actions;
  final double topInset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    return PactaTapToDismissKeyboard(
      child: SafeArea(
        key: sheetKey,
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: media.size.height * 0.92),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    PactaSpacing.xl,
                    0,
                    PactaSpacing.md,
                    PactaSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(title, style: theme.textTheme.titleLarge),
                      ),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close,
                          size: PactaIconSizes.compact,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: EdgeInsets.fromLTRB(
                      PactaSpacing.xl,
                      topInset,
                      PactaSpacing.xl,
                      PactaSpacing.sm,
                    ),
                    child: content,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    PactaSpacing.xl,
                    PactaSpacing.xs,
                    PactaSpacing.xl,
                    PactaSpacing.md,
                  ),
                  child: actions,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScheduleEditorSheet extends StatefulWidget {
  const _ScheduleEditorSheet({
    required this.goals,
    required this.displayTimeZoneId,
    required this.initialDay,
    this.initial,
    this.now,
    this.initialRepeat,
    this.existingRepeat,
    this.existingRuleReminder,
    this.nationalFocusCards = const [],
    this.initialNationalFocusCardId,
  });

  final List<Goal> goals;
  final String displayTimeZoneId;
  final DateTime initialDay;
  final Schedule? initial;
  final DateTime Function()? now;

  /// 编辑既有重复项时从规则还原的当前设置。
  final ScheduleRepeatSelection? existingRepeat;

  /// 规则模板自身的提醒偏移；"本次及以后"用它作为可见初值。
  final int? existingRuleReminder;

  /// 新建时的初始重复选择（默认不重复）。
  final ScheduleRepeatSelection? initialRepeat;

  /// 可关联的国策卡（含已软删除的卡，用于保留既有链接的身份）。
  ///
  /// 为空时不显示「关联国策卡」这一档：没有卡片的账号看不到一个永远选不
  /// 出结果的选项。
  final List<NationalFocusCard> nationalFocusCards;

  /// 从国策卡详情页发起「安排点亮计划」时预置的关联卡。
  final String? initialNationalFocusCardId;

  @override
  State<_ScheduleEditorSheet> createState() => _ScheduleEditorSheetState();
}

/// 改期：只选新的时间窗口，保留名称、备注、任务关联与提醒配置。
Future<ScheduleWindow?> showRescheduleDialog(
  BuildContext context, {
  required Schedule schedule,
  required String displayTimeZoneId,
}) {
  return showModalBottomSheet<ScheduleWindow>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: pactaSheetConstraints(context),
    builder: (_) => _RescheduleSheet(
      schedule: schedule,
      displayTimeZoneId: displayTimeZoneId,
    ),
  );
}

class _RescheduleSheet extends StatefulWidget {
  const _RescheduleSheet({
    required this.schedule,
    required this.displayTimeZoneId,
  });

  final Schedule schedule;
  final String displayTimeZoneId;

  @override
  State<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends State<_RescheduleSheet> {
  late DateTime _day;
  late DateTime _endDay;
  late TimeOfDay _start;
  late TimeOfDay _end;
  late Duration _duration;
  final ScrollController _scrollController = ScrollController();

  static const Duration _defaultDuration = Duration(hours: 1);

  bool get _allDay => widget.schedule.allDay;

  @override
  void initState() {
    super.initState();
    // 改期同样按安排自己的日历边界还原：全天用公历日期，定时用当地日期，
    // 多天窗口原样保留，不压回一天。
    final bounds = scheduleCalendarBounds(
      widget.schedule,
      widget.displayTimeZoneId,
    );
    _day = bounds.startDay;
    _endDay = bounds.endDay;
    _start = bounds.start;
    _end = bounds.end;
    final duration = scheduleDraftDuration(
      allDay: bounds.allDay,
      startDay: _day,
      endDay: _endDay,
      start: _start,
      end: _end,
    );
    _duration = duration > Duration.zero ? duration : _defaultDuration;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String? get _rangeError => scheduleRangeValidation(
    allDay: _allDay,
    startDay: _day,
    endDay: _endDay,
    start: _start,
    end: _end,
  );

  void _applyStartChange({DateTime? day, TimeOfDay? time}) {
    setState(() {
      _day = day ?? _day;
      _start = time ?? _start;
      if (_allDay) {
        if (!_endDay.isAfter(_day)) {
          _endDay = DateTime(_day.year, _day.month, _day.day + 1);
        }
        return;
      }
      final shifted = shiftScheduleMoment(
        day: _day,
        time: _start,
        duration: _duration,
      );
      _endDay = shifted.day;
      _end = shifted.time;
    });
  }

  void _applyEndChange({DateTime? day, TimeOfDay? time}) {
    setState(() {
      _endDay = day ?? _endDay;
      _end = time ?? _end;
      if (_allDay) return;
      final duration = scheduleDraftDuration(
        allDay: false,
        startDay: _day,
        endDay: _endDay,
        start: _start,
        end: _end,
      );
      if (duration > Duration.zero) _duration = duration;
    });
  }

  void _save() {
    if (_rangeError != null) return;
    final ScheduleWindow window;
    try {
      window = buildScheduleWindow(
        displayTimeZoneId: widget.displayTimeZoneId,
        bounds: ScheduleCalendarBounds(
          allDay: _allDay,
          startDay: _day,
          endDay: _endDay,
          start: _start,
          end: _end,
        ),
      );
    } on ArgumentError catch (error) {
      _showError(context, '${error.message}');
      return;
    }
    Navigator.pop(context, window);
  }

  Future<void> _pickStartDay() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    _applyStartChange(day: _dateOnly(picked));
  }

  Future<void> _pickEndDay() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDay.isAfter(_day)
          ? _endDay
          : DateTime(_day.year, _day.month, _day.day + 1),
      firstDate: _day,
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    _applyEndChange(day: _dateOnly(picked));
  }

  Future<void> _pickStartTime() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showPactaTimePicker(
      context: context,
      initialTime: _start,
      title: '开始时间',
    );
    if (picked == null) return;
    _applyStartChange(time: picked);
  }

  Future<void> _pickEndTime() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showPactaTimePicker(
      context: context,
      initialTime: _end,
      title: '结束时间',
    );
    if (picked == null) return;
    _applyEndChange(time: picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _PactaEditorSheetFrame(
      sheetKey: const ValueKey('reschedule-sheet'),
      title: '改期',
      scrollController: _scrollController,
      topInset: 0,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            key: const ValueKey('reschedule-start-day'),
            onPressed: _pickStartDay,
            icon: const Icon(Icons.event),
            label: Text('开始 ${_civilDateText(_day)}'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('reschedule-end-day'),
            onPressed: _pickEndDay,
            icon: const Icon(Icons.event_available),
            label: Text(
              _allDay
                  ? '结束（不含） ${_civilDateText(_endDay)}'
                  : '结束 ${_civilDateText(_endDay)}',
            ),
          ),
          if (!_allDay) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('reschedule-start-time'),
                    onPressed: _pickStartTime,
                    child: Text('开始 ${pactaClockLabel(_start)}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('reschedule-end-time'),
                    onPressed: _pickEndTime,
                    child: Text('结束 ${pactaClockLabel(_end)}'),
                  ),
                ),
              ],
            ),
          ],
          if (_rangeError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _rangeError!,
                key: const ValueKey('reschedule-range-error'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
      actions: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              key: const ValueKey('reschedule-cancel'),
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              key: const ValueKey('reschedule-save'),
              onPressed: _save,
              child: const Text('保存'),
            ),
          ),
        ],
      ),
    );
  }
}
