import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as timezone;

import '../focus/focus_time_zones.dart';
import '../national_focus/national_focus_models.dart';
import '../notifications/schedule_reminder_plan.dart';
import '../schedules/schedule_models.dart';
import '../schedules/schedule_repeat.dart';
import '../schedules/schedule_repeat_editor.dart';
import '../tasks/task_models.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_time_picker.dart';

/// 起止时间非法时的统一内联文案（编辑器与改期共用同一句）。
const String scheduleRangeErrorMessage = '结束时间必须晚于开始时间。';

const String _allDayRangeErrorMessage = '结束（不含）日期必须晚于开始日期。';

/// 一条安排服务于哪个上层目标：独立、关联任务，或关联国策卡。
///
/// 三档互斥。任务表示可执行的下一步，国策卡表示长期方向；同时挂两个会让
/// 完成度归属含糊，所以切换档位时清空另一侧。
enum _LinkMode { standalone, task, nationalFocusCard }

void _showError(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

/// 编辑器结果：草稿 + 可选提醒 + 重复设置（提醒只存配置，投递由 06 负责）。
class ScheduleEditorResult {
  const ScheduleEditorResult({
    required this.draft,
    required this.reminderMinutesBefore,
    this.repeat = const ScheduleRepeatSelection.none(),
    this.scope = ScheduleRepeatScope.onlyThis,
    this.isExistingRecurring = false,
  });

  final ScheduleDraft draft;
  final int? reminderMinutesBefore;

  /// 新建时的重复选择；编辑既有重复项时，本次及以后使用它的新规则。
  final ScheduleRepeatSelection repeat;

  /// 编辑既有重复项的作用范围；新建或非重复项忽略。
  final ScheduleRepeatScope scope;

  final bool isExistingRecurring;
}

/// 编辑器与改期对话框共用的日历边界。
///
/// 全部是**显示时区**里的公历日期：全天用 allDay 的起止日期原值，定时用
/// 开始/结束在显示时区的当地日期。全程不经过 UTC 反推，负时区的全天安排
/// 因此不会被挪到前一天，多天安排也不会被压回一天。
class ScheduleCalendarBounds {
  const ScheduleCalendarBounds({
    required this.allDay,
    required this.startDay,
    required this.endDay,
    required this.start,
    required this.end,
  });

  final bool allDay;
  final DateTime startDay;
  final DateTime endDay;
  final TimeOfDay start;
  final TimeOfDay end;
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// 把「公历日 + 钟面时刻」合成一个不带时区的挂钟时间。
///
/// 只用于时长与先后比较：纯挂钟差值不会被夏令时切换改写成 0 或 2 小时。
DateTime _civilMoment(DateTime day, TimeOfDay time) =>
    DateTime(day.year, day.month, day.day, time.hour, time.minute);

/// 按 [duration] 从「[day] + [time]」整体平移，跨午夜时把日期一并推进。
///
/// C3：改开始日期或开始时间时用它平移结束，1 小时永远是 1 小时，跨过
/// 午夜就自然落到次日，不再靠"同一天就把结束推到次日"的兜底。
({DateTime day, TimeOfDay time}) shiftScheduleMoment({
  required DateTime day,
  required TimeOfDay time,
  required Duration duration,
}) {
  final shifted = DateTime(
    day.year,
    day.month,
    day.day,
    time.hour,
    time.minute,
  ).add(duration);
  return (
    day: DateTime(shifted.year, shifted.month, shifted.day),
    time: TimeOfDay(hour: shifted.hour, minute: shifted.minute),
  );
}

String _civilDateText(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

DateTime _localToUtc(
  timezone.Location location,
  DateTime day,
  TimeOfDay time,
) => timezone.TZDateTime(
  location,
  day.year,
  day.month,
  day.day,
  time.hour,
  time.minute,
).toUtc();

/// 从既有安排还原编辑器状态：全天读 allDay 的公历日期，定时读当地日期。
ScheduleCalendarBounds scheduleCalendarBounds(
  Schedule schedule,
  String displayTimeZoneId,
) {
  if (schedule.allDay) {
    final startDate = schedule.allDayStartDate;
    final endDate = schedule.allDayEndDateExclusive;
    if (startDate == null || endDate == null) {
      throw StateError('全天安排缺少日期范围。');
    }
    return ScheduleCalendarBounds(
      allDay: true,
      startDay: _dateOnly(DateTime.parse(startDate)),
      endDay: _dateOnly(DateTime.parse(endDate)),
      start: const TimeOfDay(hour: 0, minute: 0),
      end: const TimeOfDay(hour: 0, minute: 0),
    );
  }
  final location = FocusTimeZones.location(displayTimeZoneId);
  final start = timezone.TZDateTime.from(schedule.startsAt.toUtc(), location);
  final end = timezone.TZDateTime.from(schedule.endsAt.toUtc(), location);
  return ScheduleCalendarBounds(
    allDay: false,
    startDay: _dateOnly(start),
    endDay: _dateOnly(end),
    start: TimeOfDay(hour: start.hour, minute: start.minute),
    end: TimeOfDay(hour: end.hour, minute: end.minute),
  );
}

/// 由日历边界构造窗口。
///
/// 全天只用公历日期；定时在显示时区里把「日期 + 时刻」换成 UTC。结束不晚于
/// 开始一律抛 [ArgumentError]：界面先用内联校验拦住非法区间，这里只做最后
/// 一道防线，绝不把同一天的结束静默推到次日（那会凭空造出一条跨夜安排）。
ScheduleWindow buildScheduleWindow({
  required String displayTimeZoneId,
  required ScheduleCalendarBounds bounds,
}) {
  if (bounds.allDay) {
    if (!bounds.endDay.isAfter(bounds.startDay)) {
      throw ArgumentError('全天安排的结束日期必须晚于开始日期。');
    }
    return ScheduleWindow.allDayDates(
      startDate: _civilDateText(bounds.startDay),
      endDateExclusive: _civilDateText(bounds.endDay),
    );
  }
  final location = FocusTimeZones.location(displayTimeZoneId);
  final startUtc = _localToUtc(location, bounds.startDay, bounds.start);
  final endUtc = _localToUtc(location, bounds.endDay, bounds.end);
  if (!endUtc.isAfter(startUtc)) {
    throw ArgumentError(scheduleRangeErrorMessage);
  }
  return ScheduleWindow.timed(startsAt: startUtc, endsAt: endUtc);
}

/// 内联校验：返回 null 表示当前起止区间可以保存。
String? scheduleRangeValidation({
  required bool allDay,
  required DateTime startDay,
  required DateTime endDay,
  required TimeOfDay start,
  required TimeOfDay end,
}) {
  if (allDay) {
    return endDay.isAfter(startDay) ? null : _allDayRangeErrorMessage;
  }
  final startMoment = _civilMoment(startDay, start);
  final endMoment = _civilMoment(endDay, end);
  return endMoment.isAfter(startMoment) ? null : scheduleRangeErrorMessage;
}

/// 当前区间的跨度：定时按挂钟差，全天按天数（结束日不含当天）。
Duration scheduleDraftDuration({
  required bool allDay,
  required DateTime startDay,
  required DateTime endDay,
  required TimeOfDay start,
  required TimeOfDay end,
}) {
  if (allDay) {
    return Duration(days: endDay.difference(startDay).inDays);
  }
  return _civilMoment(endDay, end).difference(_civilMoment(startDay, start));
}

Future<ScheduleEditorResult?> showScheduleEditor(
  BuildContext context, {
  required List<Goal> goals,
  required String displayTimeZoneId,
  required DateTime initialDay,
  Schedule? initial,
  DateTime Function()? now,
  ScheduleRepeatSelection? initialRepeat,
  ScheduleRepeatSelection? existingRepeat,
  int? existingRuleReminder,
  List<NationalFocusCard> nationalFocusCards = const [],
  String? initialNationalFocusCardId,
}) {
  return showModalBottomSheet<ScheduleEditorResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: pactaSheetConstraints(context),
    builder: (_) => _ScheduleEditorSheet(
      goals: goals,
      displayTimeZoneId: displayTimeZoneId,
      initialDay: initialDay,
      initial: initial,
      now: now,
      initialRepeat: initialRepeat,
      existingRepeat: existingRepeat,
      existingRuleReminder: existingRuleReminder,
      nationalFocusCards: nationalFocusCards,
      initialNationalFocusCardId: initialNationalFocusCardId,
    ),
  );
}

/// 重复日程的修改范围选择：先确认「仅本次 / 本次及以后」，再进入具体编辑。
Future<ScheduleRepeatScope?> showRepeatScopeDialog(
  BuildContext context, {
  ScheduleRepeatScope initial = ScheduleRepeatScope.onlyThis,
}) {
  var scope = initial;
  return showDialog<ScheduleRepeatScope>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('修改这条重复安排'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('这次修改要影响哪些实例？'),
            const SizedBox(height: 8),
            ScheduleRepeatScopeSelector(
              value: scope,
              onChanged: (next) => setDialogState(() => scope = next),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('schedule-scope-confirm'),
            onPressed: () => Navigator.of(context).pop(scope),
            child: const Text('继续'),
          ),
        ],
      ),
    ),
  );
}

/// 抽屉外壳：窄屏整屏宽、宽屏居中限宽，键盘弹出时整体上移。
///
/// A5：安排编辑与改期都走同一个底部抽屉，不再用窄而高的 AlertDialog 压在
/// 宽而矮的时钟弹窗下方，两层十字叠压因此从结构上消失。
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
    return SafeArea(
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

class _ScheduleEditorSheetState extends State<_ScheduleEditorSheet> {
  late final TextEditingController _title;
  late final TextEditingController _notes;
  late bool _allDay;
  late DateTime _day;
  late DateTime _endDay;
  late TimeOfDay _start;
  late TimeOfDay _end;

  /// 当前区间的跨度：改开始日期/时间时用它平移结束，改结束时重算它。
  late Duration _duration;
  String? _taskId;
  String? _nationalFocusCardId;

  /// 当前选中的关联档位。
  ///
  /// 不能只从 [_taskId] / [_nationalFocusCardId] 反推：用户刚切到「关联任务」
  /// 但还没选具体任务时，两个 id 都是 null，反推会把界面弹回独立事项，档位
  /// 切换看似无效。档位是独立状态，只有保存时才落到具体 id 上。
  _LinkMode _linkMode = _LinkMode.standalone;
  int? _reminderMinutesBefore;
  late ScheduleRepeatSelection _repeat;
  var _scope = ScheduleRepeatScope.onlyThis;
  final ScrollController _scrollController = ScrollController();
  double _lastViewInsetBottom = 0;

  /// 浮动标签画在字段上沿之外，内容顶部至少留一行标签的高度。
  static const double _sheetContentTopInset = 12;

  /// 新建安排的默认跨度：一小时。
  static const Duration _defaultDuration = Duration(hours: 1);

  bool get _isExistingRecurring => widget.initial?.isRecurring ?? false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _title = TextEditingController(text: initial?.title ?? '');
    _notes = TextEditingController(text: initial?.notes ?? '');
    _taskId = initial?.taskId;
    // 任务与国策卡互斥：既有安排已有关联时按它的值走；从国策卡详情页
    // 发起新建时由 initialNationalFocusCardId 预置，任务保持空。
    _nationalFocusCardId =
        initial?.nationalFocusCardId ??
        (initial == null ? widget.initialNationalFocusCardId : null);
    _linkMode = _nationalFocusCardId != null
        ? _LinkMode.nationalFocusCard
        : (_taskId != null ? _LinkMode.task : _LinkMode.standalone);
    _reminderMinutesBefore = initial?.reminderMinutesBefore;
    _repeat =
        widget.existingRepeat ??
        widget.initialRepeat ??
        const ScheduleRepeatSelection.none();
    if (initial == null) {
      _allDay = false;
      _day = _dateOnly(widget.initialDay);
      _endDay = _day;
      _start = const TimeOfDay(hour: 9, minute: 0);
      _end = const TimeOfDay(hour: 10, minute: 0);
      _duration = _defaultDuration;
      return;
    }
    // 既有安排按它自己的日历边界还原：全天读公历日期，定时读当地日期，
    // 不改写、不压缩多天安排。
    final bounds = scheduleCalendarBounds(initial, widget.displayTimeZoneId);
    _allDay = bounds.allDay;
    _day = bounds.startDay;
    _endDay = bounds.endDay;
    _start = bounds.start;
    _end = bounds.end;
    _duration = _positiveDuration(
      scheduleDraftDuration(
        allDay: _allDay,
        startDay: _day,
        endDay: _endDay,
        start: _start,
        end: _end,
      ),
    );
  }

  static Duration _positiveDuration(Duration duration) =>
      duration > Duration.zero ? duration : _defaultDuration;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final insetBottom = MediaQuery.viewInsetsOf(context).bottom;
    // 只在键盘**收起**时复位：收起后视口恢复，滚动位置若原样保留，首字段的
    // 浮动标签会被推到视口上沿之外。弹出方向不复位——那会把用户正滚动到
    // 下方字段的位置抢回顶部。
    final closing = insetBottom == 0 && _lastViewInsetBottom > 0;
    _lastViewInsetBottom = insetBottom;
    if (!closing) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      if (_scrollController.offset != 0) _scrollController.jumpTo(0);
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _scrollController.dispose();
    super.dispose();
  }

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
    final location = FocusTimeZones.location(widget.displayTimeZoneId);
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
    setState(() {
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
    setState(() {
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
          nationalFocusCardId: _nationalFocusCardId,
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
    final linkedCard = widget.nationalFocusCards
        .where((card) => card.id == _nationalFocusCardId)
        .firstOrNull;
    final mode = _linkMode;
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
            setState(() {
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
            decoration: const InputDecoration(labelText: '任务'),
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
            onChanged: (value) => setState(() => _taskId = value),
          ),
        ],
        if (mode == _LinkMode.nationalFocusCard) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            key: const ValueKey('schedule-editor-card-link'),
            initialValue: _nationalFocusCardId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: '国策卡'),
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
            onChanged: (value) => setState(() => _nationalFocusCardId = value),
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

  Future<void> _pickStartDay() async {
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
    final picked = await showPactaTimePicker(
      context: context,
      initialTime: _start,
      title: '开始时间',
    );
    if (picked == null) return;
    _applyStartChange(time: picked);
  }

  Future<void> _pickEndTime() async {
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
      topInset: _sheetContentTopInset,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _title,
            autofocus: true,
            maxLength: 60,
            decoration: const InputDecoration(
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
            decoration: const InputDecoration(
              labelText: '备注（可选）',
              alignLabelWithHint: true,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _allDay,
            onChanged: (value) => setState(() {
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
              onChanged: (next) => setState(() {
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
                onChanged: (next) => setState(() => _repeat = next),
                firstDate: _day,
                allowDisable: false,
              ),
          ] else
            ScheduleRepeatEditor(
              value: _repeat,
              onChanged: (next) => setState(() => _repeat = next),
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
            decoration: const InputDecoration(labelText: '提醒（可选）'),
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
                setState(() => _reminderMinutesBefore = value),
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
    final picked = await showPactaTimePicker(
      context: context,
      initialTime: _start,
      title: '开始时间',
    );
    if (picked == null) return;
    _applyStartChange(time: picked);
  }

  Future<void> _pickEndTime() async {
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
