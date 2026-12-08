part of 'schedule_editor_dialogs.dart';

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
  final location = PactaTimeZones.location(displayTimeZoneId);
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
  final location = PactaTimeZones.location(displayTimeZoneId);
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
