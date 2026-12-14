part of 'schedule_editor_dialogs.dart';

extension _ScheduleEditorActions on _ScheduleEditorSheetState {
  ScheduleCalendarBounds get _bounds => ScheduleCalendarBounds(
    allDay: _allDay,
    startDay: _day,
    endDay: _endDay,
    start: _start,
    end: _end,
  );

  /// 内联校验结果：非 null 即为非法区间，保存被拦下。
  String? get _rangeError => scheduleRangeValidation(
    allDay: _allDay,
    startDay: _day,
    endDay: _endDay,
    start: _start,
    end: _end,
  );

  /// 所选提醒时刻是否已经过去。
  ///
  /// 只用显示时区的墙钟比较：安排本身可能排在未来，提醒却早于此刻，用户
  /// 需要看到一句温和的说明，而不是等提醒不响时才发现。
  bool get _reminderAlreadyPast {
    final minutes = _reminderMinutesBefore;
    if (minutes == null) return false;
    final clock = (widget.now ?? DateTime.now)();
    final location = PactaTimeZones.location(widget.displayTimeZoneId);
    final DateTime target;
    if (_allDay) {
      // 全天安排没有自己的钟点：基准就是显示时区里的 09:00。
      target = timezone.TZDateTime(
        location,
        _day.year,
        _day.month,
        _day.day,
        ScheduleReminderPlanner.allDayBaselineHour,
      );
    } else {
      target = timezone.TZDateTime(
        location,
        _day.year,
        _day.month,
        _day.day,
        _start.hour,
        _start.minute,
      );
    }
    return target.subtract(Duration(minutes: minutes)).isBefore(clock);
  }

  /// 本次是否会写出重复规则：新建重复，或既有重复项改到"本次及以后"。
  bool get _writesRepeatRule => _isExistingRecurring
      ? _scope == ScheduleRepeatScope.thisAndFuture
      : _repeat.repeats;

  /// 开始日期/时间变化：按当前跨度整体平移结束，跨午夜自动推进日期。
  void _applyStartChange({DateTime? day, TimeOfDay? time}) {
    updateState(() {
      _day = day ?? _day;
      _start = time ?? _start;
      if (_allDay) {
        // 全天按日历日保存，结束日不含当天：跨度不足一天时补足一天，
        // 已有多天范围原样保留。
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

  /// 结束日期/时间被手动改动：跨度以用户的选择为准重新记录。
  void _applyEndChange({DateTime? day, TimeOfDay? time}) {
    updateState(() {
      _endDay = day ?? _endDay;
      _end = time ?? _end;
      if (_allDay) return;
      // 只有合法的结束才改写跨度：非法区间交给内联校验，保留上一次的跨度，
      // 用户修正开始时间时仍能按原跨度平移。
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
    final title = _title.text.trim();
    if (title.isEmpty) {
      _showError(context, '安排需要一个名称。');
      return;
    }
    if (_writesRepeatRule && !_repeat.isValid) {
      _showError(context, '每周重复至少要选一天，结束日期要用有效日历日。');
      return;
    }
    // 非法区间由内联提示说明，保存被拦在这里，不再静默推到次日。
    if (_rangeError != null) return;
    final ScheduleWindow window;
    try {
      window = buildScheduleWindow(
        displayTimeZoneId: widget.displayTimeZoneId,
        bounds: _bounds,
      );
    } on ArgumentError catch (error) {
      _showError(context, '${error.message}');
      return;
    }
    Navigator.pop(
      context,
      ScheduleEditorResult(
        draft: ScheduleDraft(
          title: title,
          notes: _notes.text.trim(),
          window: window,
          taskId: _taskId,
          // 旧数据里的悬空卡链接不再写回：编辑一次即规范化为独立事项。
          nationalFocusCardId: _knownLinkedCardId(_nationalFocusCardId),
        ),
        reminderMinutesBefore: _reminderMinutesBefore,
        repeat: _repeat,
        scope: _writesRepeatRule
            ? ScheduleRepeatScope.thisAndFuture
            : ScheduleRepeatScope.onlyThis,
        isExistingRecurring: _isExistingRecurring,
      ),
    );
  }

  /// 既有链接若指向已删除任务，返回可读标签；指向在用任务时返回 null。
  String? _linkedTaskLabel() {
    final taskId = _taskId;
    if (taskId == null) return null;
    for (final goal in widget.goals) {
      for (final task in goal.tasks) {
        if (task.id != taskId) continue;
        return task.isDeleted ? '已删除的任务：${task.title}' : null;
      }
    }
    return '已删除的任务（保留原关联）';
  }

  /// 关联目标的三选一。
  ///
  /// 一条安排只能挂在任务或国策卡其中之一上：两者都表示"这件事服务于哪
  /// 个上层目标"，同时挂两个会让进度归属含糊。切换到其中一档时清空另一档，
  /// 而不是让两个下拉各自保留上一次的选择。
  Widget _linkSelector(
    List<({Goal goal, Task task})> tasks,
    String? linkedTaskLabel,
    ThemeData theme,
  ) {
    final cards = [
      for (final card in widget.nationalFocusCards)
        if (!card.isDeleted) card,
    ];
    // 原关联卡已被删除时保留只读身份，与已删除任务的处理一致。
    // 树、卡片库、已删除列表都查不到的 id 是旧数据里的悬空链接：
    // `_linkedNationalFocusCard` 返回 null，不进入分段档位，也不作为下拉
    // 初值（否则 DropdownButtonFormField 会因初值不在选项里触发断言）。
    final linkedCard = _linkedNationalFocusCard;
    final mode =
        linkedCard == null &&
            _nationalFocusCardId != null &&
            _linkMode == _LinkMode.nationalFocusCard
        ? _LinkMode.standalone
        : _linkMode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<_LinkMode>(
          key: const ValueKey('schedule-editor-link-mode'),
          showSelectedIcon: false,
          segments: [
            const ButtonSegment<_LinkMode>(
              value: _LinkMode.standalone,
              label: Text('独立事项'),
            ),
            const ButtonSegment<_LinkMode>(
              value: _LinkMode.task,
              label: Text('关联任务'),
            ),
            if (cards.isNotEmpty || linkedCard != null)
              const ButtonSegment<_LinkMode>(
                value: _LinkMode.nationalFocusCard,
                label: Text('关联国策卡'),
              ),
          ],
          selected: {mode},
          onSelectionChanged: (selection) {
            final next = selection.single;
            updateState(() {
              _linkMode = next;
              switch (next) {
                case _LinkMode.standalone:
                  _taskId = null;
                  _nationalFocusCardId = null;
                case _LinkMode.task:
                  _nationalFocusCardId = null;
                case _LinkMode.nationalFocusCard:
                  _taskId = null;
              }
            });
          },
        ),
        if (mode == _LinkMode.task) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            // 上一档的选择会替换初值；用档位作 key 让字段按新初值重建。
            key: const ValueKey('schedule-editor-task-link'),
            initialValue: _taskId,
            isExpanded: true,
            decoration: pactaCardInputDecoration(context, labelText: '任务'),
            // 下拉层是模态的：先清掉输入框焦点，菜单收起后键盘不会弹回。
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('不关联任务', overflow: TextOverflow.ellipsis),
              ),
              for (final entry in tasks)
                DropdownMenuItem<String?>(
                  value: entry.task.id,
                  child: Text(
                    entry.task.title,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (linkedTaskLabel != null)
                DropdownMenuItem<String?>(
                  value: _taskId,
                  enabled: false,
                  child: Text(linkedTaskLabel, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => updateState(() => _taskId = value),
          ),
        ],
        if (mode == _LinkMode.nationalFocusCard) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            key: const ValueKey('schedule-editor-card-link'),
            initialValue: linkedCard?.id,
            isExpanded: true,
            decoration: pactaCardInputDecoration(context, labelText: '国策卡'),
            // 下拉层是模态的：先清掉输入框焦点，菜单收起后键盘不会弹回。
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            items: [
              for (final card in cards)
                DropdownMenuItem<String?>(
                  value: card.id,
                  child: Text(card.name, overflow: TextOverflow.ellipsis),
                ),
              if (linkedCard != null && linkedCard.isDeleted)
                DropdownMenuItem<String?>(
                  value: linkedCard.id,
                  enabled: false,
                  child: Text(
                    '已删除的国策卡：${linkedCard.name}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) =>
                updateState(() => _nationalFocusCardId = value),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '关联只表示这张卡的服务对象；点亮与否仍由你在国策页决定。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// 打开日期选择器前先收起键盘并清焦点：选择器是模态的，残留焦点会让
  /// 返回后键盘又自动弹回。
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
}
