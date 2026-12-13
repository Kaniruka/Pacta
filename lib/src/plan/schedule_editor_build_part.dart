part of 'schedule_editor_dialogs.dart';

extension _ScheduleEditorBuild on _ScheduleEditorSheetState {
  Widget buildSheet(BuildContext context) {
    // 已删除的任务不再出现在可选项里：既不能新建关联，也不能被重新挂上。
    final tasks = [
      for (final goal in widget.goals)
        for (final task in goal.tasks)
          if (!task.isDeleted) (goal: goal, task: task),
    ];
    final linkedLabel = _linkedTaskLabel();
    final theme = Theme.of(context);
    return _PactaEditorSheetFrame(
      sheetKey: const ValueKey('schedule-editor-sheet'),
      title: widget.initial == null ? '新建安排' : '编辑安排',
      scrollController: _scrollController,
      topInset: _ScheduleEditorSheetState._sheetContentTopInset,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _title,
            maxLength: 60,
            decoration: pactaCardInputDecoration(
              context,
              labelText: '名称',
              helperText: '例如：写报告 上半场，或取快递',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _notes,
            minLines: 1,
            maxLines: 3,
            maxLength: 200,
            decoration: pactaCardInputDecoration(
              context,
              labelText: '备注（可选）',
              alignLabelWithHint: true,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _allDay,
            onChanged: (value) => updateState(() {
              _allDay = value;
              // 切到全天时，同一天的定时草稿没有合法的"不含结束日"：
              // 只把这一种情况推进到次日；已有多天范围原样保留。
              if (value && !_endDay.isAfter(_day)) {
                _endDay = DateTime(_day.year, _day.month, _day.day + 1);
              }
            }),
            title: const Text('全天'),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('schedule-editor-start-day'),
                onPressed: _pickStartDay,
                icon: const Icon(Icons.event),
                label: Text('开始 ${_civilDateText(_day)}'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('schedule-editor-end-day'),
                onPressed: _pickEndDay,
                icon: const Icon(Icons.event_available),
                label: Text(
                  _allDay
                      ? '结束（不含） ${_civilDateText(_endDay)}'
                      : '结束 ${_civilDateText(_endDay)}',
                ),
              ),
              if (!_allDay) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('schedule-editor-start-time'),
                        onPressed: _pickStartTime,
                        child: Text('开始 ${pactaClockLabel(_start)}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('schedule-editor-end-time'),
                        onPressed: _pickEndTime,
                        child: Text('结束 ${pactaClockLabel(_end)}'),
                      ),
                    ),
                  ],
                ),
              ],
              if (_allDay)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '全天安排按日历日期保存，结束日期不含当天。',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              if (_rangeError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _rangeError!,
                    key: const ValueKey('schedule-editor-range-error'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isExistingRecurring) ...[
            Text('重复安排', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            ScheduleRepeatScopeSelector(
              value: _scope,
              onChanged: (next) => updateState(() {
                _scope = next;
                // 两种范围各自有一个明确初值：仅本次是这条实例的提醒，
                // 本次及以后是规则模板的提醒。切换时直接换成对应值，
                // 保存时再显式提交，不把实例值悄悄写进规则。
                _reminderMinutesBefore = next == ScheduleRepeatScope.onlyThis
                    ? widget.initial?.reminderMinutesBefore
                    : widget.existingRuleReminder;
              }),
            ),
            if (_scope == ScheduleRepeatScope.onlyThis)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '仅本次只改这一个实例，重复规则和其他实例保持原样。',
                  style: theme.textTheme.bodySmall,
                ),
              )
            else
              ScheduleRepeatEditor(
                value: _repeat,
                onChanged: (next) => updateState(() => _repeat = next),
                firstDate: _day,
                allowDisable: false,
              ),
          ] else
            ScheduleRepeatEditor(
              value: _repeat,
              onChanged: (next) => updateState(() => _repeat = next),
              firstDate: _day,
            ),
          const SizedBox(height: 12),
          _linkSelector(tasks, linkedLabel, theme),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            // 切换修改范围会替换提醒初值；用范围作 key 让表单字段按新初值重建。
            key: ValueKey('schedule-reminder-${_scope.name}'),
            initialValue: _reminderMinutesBefore,
            isExpanded: true,
            decoration: pactaCardInputDecoration(context, labelText: '提醒（可选）'),
            // 下拉层是模态的：先清掉输入框焦点，菜单收起后键盘不会弹回。
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            items: const [
              DropdownMenuItem<int?>(value: null, child: Text('不提醒')),
              // C2：0 分钟是「准时」，与「不提醒」是两件事。
              DropdownMenuItem<int?>(value: 0, child: Text('准时（0 分钟）')),
              DropdownMenuItem<int?>(value: 5, child: Text('提前 5 分钟')),
              DropdownMenuItem<int?>(value: 10, child: Text('提前 10 分钟')),
              DropdownMenuItem<int?>(value: 15, child: Text('提前 15 分钟')),
              DropdownMenuItem<int?>(value: 30, child: Text('提前 30 分钟')),
              DropdownMenuItem<int?>(value: 1440, child: Text('提前 1 天')),
            ],
            onChanged: (value) =>
                updateState(() => _reminderMinutesBefore = value),
          ),
          if (_reminderAlreadyPast) ...[
            const SizedBox(height: 4),
            // 温和提示，不拦保存：提醒时刻已经过去只是不会响，安排本身仍然有效。
            Text(
              '这个提醒时间已经过去，这条提醒不会响；仍可保存安排。',
              key: const ValueKey('schedule-editor-reminder-past'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text('提醒只是提醒：到点不会自动开始专注。', style: theme.textTheme.bodySmall),
        ],
      ),
      actions: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              key: const ValueKey('schedule-editor-cancel'),
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              key: const ValueKey('schedule-editor-save'),
              onPressed: _save,
              child: const Text('保存'),
            ),
          ),
        ],
      ),
    );
  }
}
