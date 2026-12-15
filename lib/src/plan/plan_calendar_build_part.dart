part of 'plan_calendar_view.dart';

extension _PlanCalendarBuild on _PlanCalendarViewState {
  Widget buildCalendar(BuildContext context) {
    // 订阅身份只从渲染输入推导：仓储、显示时区、月窗口任何一处变了，这里
    // 都会先清掉旧数据再订阅新流，不依赖每个改月入口各自记得刷新。
    _ensureScheduleStream(_sourceFor(_visibleMonth));
    _ensureQuickNotes();
    final schedules = _schedules;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(context),
        const SizedBox(height: PactaSpacing.sm),
        _buildMonthGrid(context, schedules),
        _buildDaySection(context, schedules),
      ],
    );
  }

  _ScheduleSource _sourceFor(DateTime month) {
    final nextMonth = DateTime(month.year, month.month + 1);
    return _ScheduleSource(
      repository: widget.repository,
      month: month,
      // 前后各留一天，覆盖时区偏移与全天日程的 UTC 午夜边界。
      from: _utcStart(month).subtract(const Duration(days: 1)),
      to: _utcStart(nextMonth).add(const Duration(days: 2)),
    );
  }

  /// 同一个仓储、同一个月窗口沿用一份订阅；否则换源。
  Widget _buildHeader(BuildContext context) {
    final monthLabel = Text(
      formatPactaChineseYearMonth(_visibleMonth),
      key: const ValueKey('plan-month-label'),
      style: Theme.of(context).textTheme.titleMedium,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
    );
    final previous = IconButton(
      tooltip: '上个月',
      onPressed: () => updateState(() {
        _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month - 1);
        _selectedDay = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
        _clearHighlightedSchedule();
      }),
      icon: const Icon(Icons.chevron_left, size: PactaIconSizes.md),
    );
    final next = IconButton(
      tooltip: '下个月',
      onPressed: () => updateState(() {
        _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1);
        _selectedDay = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
        _clearHighlightedSchedule();
      }),
      icon: const Icon(Icons.chevron_right, size: PactaIconSizes.md),
    );
    // 系统日历只读导入只在 Android 提供（见现行规格「系统日历只读导入」）；
    // Windows 注入的 UnsupportedCalendarProvider 只用来保持跨端状态一致，
    // 不显示入口，避免给出无法兑现的操作。
    final import =
        widget.calendarRepository == null ||
            defaultTargetPlatform != TargetPlatform.android
        ? null
        : IconButton(
            key: const ValueKey('plan-import-open'),
            tooltip: '从系统日历导入',
            onPressed: _importFromCalendar,
            icon: const Icon(Icons.download_outlined, size: PactaIconSizes.md),
          );
    final create = FilledButton.icon(
      onPressed: _createSchedule,
      icon: const Icon(Icons.add, size: PactaIconSizes.sm),
      label: const Text('新建安排'),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // 窄屏把导航和操作分成两行：年月要整段单行可读。挤在同一行会被折成
        // 「2026年11」+「月」，看起来像两个不相干的标签。
        if (constraints.maxWidth < _narrowHeaderWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  previous,
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: PactaSpacing.sm,
                      ),
                      child: Align(
                        alignment: Alignment.center,
                        child: monthLabel,
                      ),
                    ),
                  ),
                  next,
                ],
              ),
              const SizedBox(height: PactaSpacing.xs),
              Row(
                children: [
                  if (import != null)
                    import
                  else
                    const SizedBox(width: PactaSpacing.sm),
                  const Spacer(),
                  create,
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            previous,
            monthLabel,
            next,
            const Spacer(),
            ?import,
            const SizedBox(width: PactaSpacing.sm),
            create,
          ],
        );
      },
    );
  }

  Widget _buildMonthGrid(BuildContext context, List<Schedule> schedules) {
    final dayStates = _dayStates(schedules);
    final noteKeys = _quickNoteDateKeys;
    final firstWeekday = DateTime(
      _visibleMonth.year,
      _visibleMonth.month,
      1,
    ).weekday;
    final daysInMonth = DateTime(
      _visibleMonth.year,
      _visibleMonth.month + 1,
      0,
    ).day;
    final leading = firstWeekday - 1;
    final cells = <Widget>[];
    const labels = ['一', '二', '三', '四', '五', '六', '日'];
    for (final label in labels) {
      cells.add(
        Center(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    for (var index = 0; index < leading + daysInMonth; index++) {
      if (index < leading) {
        cells.add(const SizedBox.shrink());
        continue;
      }
      final day = DateTime(
        _visibleMonth.year,
        _visibleMonth.month,
        index - leading + 1,
      );
      cells.add(
        _buildDayCell(
          context,
          day,
          dayStates[day],
          hasQuickNote: noteKeys.contains(_dayStorageKey(day)),
        ),
      );
    }
    final rows = <Widget>[];
    for (var start = 0; start < cells.length; start += 7) {
      rows.add(
        Row(
          children: [
            for (var offset = 0; offset < 7; offset++)
              Expanded(
                child: start + offset < cells.length
                    ? cells[start + offset]
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      );
    }
    return Column(children: rows);
  }

  /// 三层语义的日格：背景只表达业务（全部完成/有安排/放假日），没有业务
  /// 数据的普通有效日统一铺看板同款 heat0 中性圆角底块；选中与今天都只改
  /// 描边，因此颜色永远不会被选区覆写。今天不再有格内字形：农历/节气槽在
  /// 今天换成主色“今天”，四角保持干净。
  ///
  /// 与数据热力月历共用同一套几何：日期数字 + 固定 20dp 副标签行 + 底部
  /// 2dp 间隔与 8dp 等高等高微点轨。农历/节气行恒定占位，加载前后、有无
  /// 副标签、有无状态点都不会推动公历数字的垂直基线。
  Widget _buildDayCell(
    BuildContext context,
    DateTime day,
    _DayScheduleState? dayState, {
    required bool hasQuickNote,
  }) {
    final theme = Theme.of(context);
    final selected = day == _selectedDay;
    final today = day == _todayKey();
    final calendarColors = PactaCalendarColors.of(context);
    final info = _almanac?.describe(day);
    final holiday = info?.kind == CalendarDayKind.holiday;
    final state = dayState ?? _DayScheduleState.none;
    final hasPlans = state != _DayScheduleState.none;
    final allComplete = state == _DayScheduleState.allComplete;
    final hasIncomplete = state == _DayScheduleState.hasIncomplete;
    // 背景色的唯一优先级：当日安排全部完成 > 有安排 > 放假日兜底 > 普通日
    // 的 heat0 中性底块。选中与今天都不参与背景，蓝/中性语义全部交给单层
    // 描边与今天的文字槽。
    final Color background;
    final Color foreground;
    if (allComplete) {
      background = calendarColors.allCompleteBackground;
      foreground = calendarColors.allCompleteForeground;
    } else if (hasPlans) {
      background = calendarColors.hasPlansBackground;
      foreground = calendarColors.hasPlansForeground;
    } else if (holiday) {
      background = calendarColors.holidayBackground;
      foreground = calendarColors.holidayForeground;
    } else {
      // 普通有效日不再留白：与看板热力 0 档同款中性圆角底块，七列网格
      // 的圆角、间隙与视觉重量才能完全一致。
      background = calendarColors.heat0Background;
      foreground = calendarColors.heat0Foreground;
    }
    final almanacColor = holiday
        ? calendarColors.holidayForeground
        : foreground;
    final markerColor = foreground;
    final stateLabel = switch (state) {
      _DayScheduleState.none => '',
      _DayScheduleState.hasIncomplete => '，有安排',
      _DayScheduleState.allComplete => '，安排已全部完成',
    };
    final todayLabel = today ? '，今天' : '';
    final storageKey = _dayStorageKey(day);
    // 底部统一 5.5dp 微点轨：未完成空心环 / 全部完成实心点 / 主蓝实心点
    // （当天有随手记）。三种标记等比等高，四个角不再挂任何标记。
    final stateDot = allComplete
        ? PactaCalendarMicroDot(
            key: ValueKey('plan-day-complete-$storageKey'),
            style: PactaCalendarMicroDotStyle.solid,
            color: markerColor,
          )
        : hasIncomplete
        ? PactaCalendarMicroDot(
            key: ValueKey('plan-day-dot-$storageKey'),
            style: PactaCalendarMicroDotStyle.hollow,
            color: markerColor,
          )
        : null;
    final noteDot = hasQuickNote
        ? PactaCalendarMicroDot(
            key: ValueKey('plan-day-note-$storageKey'),
            style: PactaCalendarMicroDotStyle.note,
            color: calendarColors.noteDotColor,
          )
        : null;
    final bottomDot = stateDot == null && noteDot == null
        ? null
        : ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?stateDot,
                if (stateDot != null && noteDot != null)
                  const SizedBox(width: 3),
                ?noteDot,
              ],
            ),
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        // 与看板热力月历同一条间隙规则：≥46dp 让出 2dp 视觉间隙，更窄
        // 收到 1dp；360dp 七列（48dp/列）与 320dp（42.3dp/列）都不溢出。
        final gap = constraints.maxWidth >= 46 ? 2.0 : 1.0;
        return Padding(
          padding: EdgeInsets.all(gap),
          child: PactaCalendarDayBox(
            cellKey: ValueKey('plan-day-$storageKey'),
            dayNumber: '${day.day}',
            selected: selected,
            today: today,
            backgroundColor: background,
            foregroundColor: foreground,
            // 定案：日期格第二行 48→64dp，短标签最多 4 字。
            minHeight: 64,
            borderRadius: 12,
            onTap: () => updateState(() {
              _selectedDay = day;
              // 用户自己换了日子，就不再强调通知带来的那一条。
              _clearHighlightedSchedule();
            }),
            // 副标签行恒定占 20dp：加载前后、农历/节气/“今天”都不会推动
            // 公历数字的垂直基线。字号最多放到 1.15x，单行省略不换行，
            // 320dp × 2.0 系统字号下也留在槽内。
            subLabel: SizedBox(
              height: 20,
              child: today
                  ? Center(
                      child: Text(
                        '今天',
                        key: ValueKey('plan-day-today-$storageKey'),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        textScaler: MediaQuery.textScalerOf(context)
                            .clamp(minScaleFactor: 1.0, maxScaleFactor: 1.15),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: PactaFonts.semibold,
                        ),
                      ),
                    )
                  : info == null
                  ? null
                  : Center(
                      child: Text(
                        info.shortLabel,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        textScaler: MediaQuery.textScalerOf(context)
                            .clamp(minScaleFactor: 1.0, maxScaleFactor: 1.15),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: almanacColor,
                        ),
                      ),
                    ),
            ),
            reserveBottomSlot: true,
            bottomDot: bottomDot,
            semanticLabel:
                '${formatPactaChineseMonthDay(day)}'
                '${info == null ? '' : ' ${info.shortLabel}'}'
                '$stateLabel$todayLabel'
                '${hasQuickNote ? '，有随手记' : ''}',
          ),
        );
      },
    );
  }

  Widget _buildDaySection(BuildContext context, List<Schedule> schedules) {
    final daySchedules = schedulesOnDay(
      schedules,
      _selectedDay,
      widget.displayTimeZoneId,
    );
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final almanac = _almanac?.describe(_selectedDay);
    final dayLabel = formatPactaChineseMonthDay(_selectedDay);
    final lunar = almanac?.lunarText.trim() ?? '';
    final shortLabel = almanac?.shortLabel.trim() ?? '';
    final dayTitle = lunar.isEmpty
        ? dayLabel
        : '$dayLabel（$lunar'
              '${shortLabel.isNotEmpty && !lunar.contains(shortLabel) ? '，$shortLabel' : ''}'
              '）';
    // 失败/加载都不冒充"0 项安排"：那不是空内容，是还没读到或读不到。
    final Widget count = _schedulesError != null
        ? Text('读取失败', style: theme.textTheme.labelMedium)
        : _loadingSchedules
        ? Text('正在读取', style: theme.textTheme.labelMedium)
        : Text(
            '${daySchedules.length} 项安排',
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PactaSectionHeader(title: dayTitle, trailing: count),
        if (_schedulesError != null)
          _buildSchedulesError(context)
        else if (_loadingSchedules)
          _buildSchedulesLoading(context)
        else if (daySchedules.isEmpty)
          PactaGroupedList(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PactaSpacing.lg,
                  vertical: PactaSpacing.lg,
                ),
                child: Text(
                  '这一天还没有安排。',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          )
        else
          PactaGroupedList(
            children: [
              for (final schedule in daySchedules)
                _ScheduleTile(
                  key: ValueKey('schedule-${schedule.id}'),
                  schedule: schedule,
                  highlighted: schedule.id == _highlightedScheduleId,
                  timeLabel: scheduleTimeLabel(
                    schedule,
                    widget.displayTimeZoneId,
                  ),
                  taskLabel: _taskLabel(schedule.taskId),
                  cardLabel: _cardLabel(schedule.nationalFocusCardId),
                  onToggleCompletion: (value) =>
                      _setCompletion(schedule, value),
                  onEdit: () => _editSchedule(schedule),
                  onReschedule: () => _reschedule(schedule),
                  onDelete: () => _confirmDelete(schedule),
                ),
            ],
          ),
        if (widget.quickNoteRepository case final quickNotes?)
          PlanQuickNoteSection(
            repository: quickNotes,
            dateKey: _dayStorageKey(_selectedDay),
            notes: _quickNotesOn(_selectedDay),
            loading: _loadingNotes,
            error: _notesError,
            onRetry: _retryQuickNotes,
            onChanged: _reloadQuickNotes,
          ),
      ],
    );
  }

  /// 读取失败：说明没有删除数据，重试只重新读取。
  Widget _buildSchedulesError(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('plan-schedules-error'),
      margin: const EdgeInsets.only(top: PactaSpacing.sm),
      padding: const EdgeInsets.all(PactaSpacing.lg),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(PactaSpacing.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.error_outline,
                color: scheme.onErrorContainer,
                size: PactaIconSizes.md,
              ),
              const SizedBox(width: PactaSpacing.sm),
              Expanded(
                child: Text(
                  '暂时不能读取安排。',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: scheme.onErrorContainer),
                ),
              ),
            ],
          ),
          const SizedBox(height: PactaSpacing.sm),
          Text(
            '安排本身没有被删除；重试只重新读取，不会改动任何安排。',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: scheme.onErrorContainer),
          ),
          const SizedBox(height: PactaSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              key: const ValueKey('plan-schedules-retry'),
              onPressed: _retrySchedules,
              icon: const Icon(Icons.refresh, size: PactaIconSizes.sm),
              label: const Text('重试'),
            ),
          ),
        ],
      ),
    );
  }

  /// 新源首个事件到达前：明确在读取，不显示上一源的行。
  Widget _buildSchedulesLoading(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: PactaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: PactaSpacing.md),
          Text(
            '正在读取安排…',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  DateTime _todayKey() {
    final now = _nowInZone();
    return DateTime(now.year, now.month, now.day);
  }

  String? _taskLabel(String? taskId) {
    if (taskId == null) return null;
    for (final goal in widget.goals) {
      for (final task in goal.tasks) {
        if (task.id != taskId) continue;
        // 任务被删除（墓碑）时链接仍然保留：用可读名称说明它已删除。
        return task.isDeleted ? '已删除的任务：${task.title}' : task.title;
      }
    }
    return '已删除的任务';
  }

  /// 关联国策卡的显示名。
  ///
  /// 卡被软删除时链接仍然保留：用可读名称说明它已删除，不静默退回"独立
  /// 事项"，否则用户会以为关联丢了。
  String? _cardLabel(String? cardId) {
    if (cardId == null) return null;
    final card = _nationalFocusCardById(cardId);
    if (card == null) return '已删除的国策卡';
    return card.isDeleted ? '已删除的国策卡：${card.name}' : card.name;
  }

  NationalFocusCard? _nationalFocusCardById(String cardId) {
    for (final card in widget.nationalFocusCards) {
      if (card.id == cardId) return card;
    }
    return null;
  }

  /// 每天只保留三档事实：无安排、仍有未完成、当天全部完成。
  /// 背景色、微标识与 Semantics 都从这一份投影出，避免每个日期格各自重算。
  Map<DateTime, _DayScheduleState> _dayStates(List<Schedule> schedules) {
    final states = <DateTime, _DayScheduleState>{};
    for (final schedule in schedules) {
      for (final day in scheduleDays(schedule, widget.displayTimeZoneId)) {
        final previous = states[day] ?? _DayScheduleState.none;
        final completed =
            previous != _DayScheduleState.hasIncomplete && schedule.isCompleted;
        states[day] = completed
            ? _DayScheduleState.allComplete
            : _DayScheduleState.hasIncomplete;
      }
    }
    return states;
  }
}
