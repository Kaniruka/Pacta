import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:timezone/timezone.dart' as timezone;

import '../national_focus/national_focus_models.dart';
import '../quick_notes/quick_note_repository.dart';
import '../schedules/schedule_models.dart';
import '../schedules/schedule_repeat.dart';
import '../schedules/schedule_repeat_editor.dart';
import '../schedules/schedule_repository.dart';
import '../schedules/system_calendar/manual_system_calendar_import.dart';
import '../schedules/system_calendar/system_calendar_repository.dart';
import '../tasks/task_models.dart';
import '../theme/pacta_calendar_colors.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../time/pacta_time_zones.dart';
import '../ui/pacta_calendar_day_cell.dart';
import '../ui/pacta_calendar_micro_dot.dart';
import '../ui/pacta_check_circle.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_hold_action_reorder.dart';
import '../ui/pacta_modal_sheet.dart';
import '../ui/pacta_popup_menu_button.dart';
import 'calendar_almanac.dart';
import 'plan_quick_notes_section.dart';
import 'schedule_editor_dialogs.dart';

export 'schedule_editor_dialogs.dart';

part 'plan_calendar_actions_part.dart';
part 'plan_calendar_build_part.dart';
part 'plan_calendar_quick_notes_part.dart';

/// 日期格的三档安排状态：无安排 / 仍有未完成 / 当天全部完成。
part 'plan_calendar_stream_part.dart';

enum _DayScheduleState { none, hasIncomplete, allComplete }

String _dayStorageKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// 计划日历：按账号显示时区呈现 Pacta 自有日程。
///
/// 一条安排不等于一次专注：完成安排只改安排自身，不写专注记录、不勾选任务。
/// 显示时区由调用方以账号值传入（02 合并前用适配器解析），本视图不读取设备
/// 级偏好。
class PlanCalendarView extends StatefulWidget {
  const PlanCalendarView({
    super.key,
    required this.repository,
    required this.goals,
    required this.displayTimeZoneId,
    this.now,
    this.calendarRepository,
    this.initialDay,
    this.highlightScheduleId,
    this.almanac,
    this.onReminderPermissionNeeded,
    this.onOpenNotificationSettings,
    this.nationalFocusCards = const [],
    this.onOpenNationalFocusCard,
    this.quickNoteRepository,
  });

  final ScheduleRepository repository;
  final List<Goal> goals;
  final String displayTimeZoneId;
  final DateTime Function()? now;

  /// 随手记仓储（R2）；为 null 时日历不显示随手记区，也不画蓝色微点。
  final QuickNoteRepository? quickNoteRepository;

  /// 可关联的国策卡（含已软删除的卡，用于保留既有链接的可读身份）。
  ///
  /// 为空时编辑器不显示「关联国策卡」档，卡片块也不会出现关联行。
  final List<NationalFocusCard> nationalFocusCards;

  /// 打开一张国策卡的详情；为空时关联行只显示名称，不提供跳转。
  final ValueChanged<String>? onOpenNationalFocusCard;

  /// 手动导入的来源读取入口；为 null 时页面不显示导入入口。
  final SystemCalendarImportRepository? calendarRepository;

  /// 打开时先选中的日历日（账号显示时区）；通知点击用它定位到具体安排。
  final DateTime? initialDay;

  /// 通知要定位的已拥有安排；只在当前账号的日程流里命中时才强调，
  /// 不存在（已删除或不属于本账号）就只停留在 [initialDay]，不建专注。
  final String? highlightScheduleId;

  /// 旧历/节气/休班知识；为 null 时由页面自己从 assets 加载。
  final CalendarAlmanac? almanac;

  /// 带提醒的安排被创建或编辑后，请调用方确认通知与精确闹钟权限。
  ///
  /// 日历视图不持有通知服务（它只负责自有日程），权限申请由注入方提供；
  /// 返回 false 表示权限仍不可用，页面给一条非阻塞提示，提示里的入口调用
  /// [onOpenNotificationSettings]。
  final Future<bool> Function()? onReminderPermissionNeeded;

  /// 提示里「前往设置」的动作；为空时提示只说明情况，不提供入口。
  final VoidCallback? onOpenNotificationSettings;

  @override
  State<PlanCalendarView> createState() => _PlanCalendarViewState();
}

class _PlanCalendarViewState extends State<PlanCalendarView> {
  late DateTime _visibleMonth;
  late DateTime _selectedDay;
  String? _highlightedScheduleId;

  /// 通知目标定位请求的代次：只接受最新一次请求的结果。
  int _targetRequest = 0;

  /// 当前订阅的数据源身份：换仓储（账号所有者）或换月窗口都会换一份。
  ///
  /// 换源时必须**立即丢弃**上一源已渲染的数据：新流要到下一次数据库读取
  /// 才会 emit，这段时间继续显示旧 rows 就是把别的账号/别的月份的安排
  /// 当成当前内容。
  _ScheduleSource? _scheduleSource;

  /// 当前源的行；只在代次匹配时写入。
  List<Schedule> _schedules = const <Schedule>[];

  /// 读取失败。与"正常空内容"分开：失败不会被渲染成 0 项安排。
  Object? _schedulesError;

  /// 新源订阅后、首个事件到达前为 true。
  bool _loadingSchedules = true;

  /// 订阅代次：旧源/旧订阅的迟到事件一律丢弃。
  int _sourceGeneration = 0;

  /// 旧历/节气/休班知识；加载完成前只显示公历日期，不阻塞日历。
  CalendarAlmanac? _almanac;

  /// 可见月份的随手记：仓储 + 月份窗口一份读取；CRUD 后整月重读。
  QuickNoteRepository? _quickNoteSource;
  DateTime? _quickNoteMonth;
  List<QuickNote> _monthNotes = const <QuickNote>[];
  bool _loadingNotes = false;
  Object? _notesError;
  int _notesGeneration = 0;

  StreamSubscription<List<Schedule>>? _scheduleSubscription;

  timezone.Location get _location =>
      PactaTimeZones.location(widget.displayTimeZoneId);

  @override
  void initState() {
    super.initState();
    final now = _nowInZone();
    final initial = widget.initialDay ?? DateTime(now.year, now.month, now.day);
    _visibleMonth = DateTime(initial.year, initial.month);
    _selectedDay = DateTime(initial.year, initial.month, initial.day);
    _highlightedScheduleId = widget.highlightScheduleId;
    _almanac = widget.almanac;
    if (_almanac == null) unawaited(_loadAlmanac());
    unawaited(_resolveHighlightedSchedule());
  }

  @override
  void didUpdateWidget(PlanCalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = widget.initialDay;
    final idChanged =
        widget.highlightScheduleId != oldWidget.highlightScheduleId;
    final dayChanged = target != null && target != oldWidget.initialDay;
    // 数据源换了（仓储/账号所有者）或显示时区换了：旧请求一律作废。
    final sourceChanged =
        !identical(widget.repository, oldWidget.repository) ||
        widget.displayTimeZoneId != oldWidget.displayTimeZoneId;
    if (!identical(widget.quickNoteRepository, oldWidget.quickNoteRepository)) {
      // 换账号/换仓储：下一帧 build 会按新仓储显式换源并丢弃旧月份结果。
      _quickNoteSource = null;
      _quickNoteMonth = null;
      _monthNotes = const <QuickNote>[];
      _notesError = null;
      _loadingNotes = false;
    }
    if (!idChanged && !dayChanged && !sourceChanged) return;
    _targetRequest += 1;
    setState(() {
      if (idChanged) _highlightedScheduleId = widget.highlightScheduleId;
      if (dayChanged) {
        _selectedDay = DateTime(target.year, target.month, target.day);
        _visibleMonth = DateTime(target.year, target.month);
      }
    });
    if (_highlightedScheduleId != null) {
      unawaited(_resolveHighlightedSchedule());
    }
  }

  @override
  void dispose() {
    _scheduleSubscription?.cancel();
    _scheduleSubscription = null;
    super.dispose();
  }

  void updateState(void Function() mutate) => setState(mutate);

  @override
  Widget build(BuildContext context) => buildCalendar(context);
}

void _showError(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class _ScheduleTile extends StatelessWidget {
  const _ScheduleTile({
    super.key,
    required this.schedule,
    required this.highlighted,
    required this.timeLabel,
    required this.taskLabel,
    this.cardLabel,
    required this.onToggleCompletion,
    required this.onEdit,
    required this.onReschedule,
    required this.onDelete,
  });

  final Schedule schedule;

  /// 通知点开的那一条：只用边框强调，不改变任何数据或专注状态。
  final bool highlighted;
  final String timeLabel;
  final String? taskLabel;

  /// 关联国策卡的显示名（含"已删除"前缀）；无关联时为 null。
  final String? cardLabel;
  final ValueChanged<bool> onToggleCompletion;
  final VoidCallback onEdit;
  final VoidCallback onReschedule;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      selected: highlighted,
      child: Card(
        key: ValueKey(
          highlighted
              ? 'schedule-highlight-${schedule.id}'
              : 'schedule-card-${schedule.id}',
        ),
        margin: const EdgeInsets.only(top: 8),
        shape: highlighted
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: theme.colorScheme.primary, width: 2),
              )
            : null,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          titleAlignment: ListTileTitleAlignment.top,
          leading: PactaCheckCircle(
            value: schedule.isCompleted,
            semanticLabel: completionActionLabel(
              schedule.title,
              isCompleted: schedule.isCompleted,
            ),
            onChanged: onToggleCompletion,
          ),
          title: Text(
            schedule.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: schedule.isCompleted
                ? TextStyle(
                    decoration: TextDecoration.lineThrough,
                    color: theme.colorScheme.onSurfaceVariant,
                  )
                : null,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(timeLabel),
              if (cardLabel != null)
                Text(
                  '国策点亮：$cardLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              else if (taskLabel != null)
                Text(
                  '任务：$taskLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              else
                Text(
                  '独立事项',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              if (schedule.isRecurring)
                Text(
                  '重复安排',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              if (schedule.notes.isNotEmpty)
                Text(
                  schedule.notes,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              if (schedule.hasReminder)
                Text(
                  '提前 ${formatReminderOffset(schedule.reminderMinutesBefore!)}提醒',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          trailing: PactaPopupMenuButton<String>(
            tooltip: '安排操作',
            icon: const Icon(Icons.more_vert, size: PactaIconSizes.compact),
            onSelected: (value) {
              switch (value) {
                case 'edit':
                  onEdit();
                case 'reschedule':
                  onReschedule();
                case 'delete':
                  onDelete();
              }
            },
            items: const [
              PactaMenuItem(value: 'edit', label: '编辑安排'),
              PactaMenuItem(value: 'reschedule', label: '改期'),
              PactaMenuItem(value: 'delete', label: '删除安排'),
            ],
          ),
          onTap: onEdit,
          // 长按与全站一致：底部操作面板；点按仍直接进入编辑。
          onLongPress: () => _showActions(context),
        ),
      ),
    );
  }

  void _showActions(BuildContext context) {
    unawaited(
      showPactaActionSheet(
        context,
        title: schedule.title,
        actions: [
          PactaActionItem(
            id: 'edit',
            label: '编辑安排',
            icon: Icons.edit_outlined,
            onTap: onEdit,
          ),
          PactaActionItem(
            id: 'reschedule',
            label: '改期',
            icon: Icons.event_repeat_outlined,
            onTap: onReschedule,
          ),
          PactaActionItem(
            id: 'toggle-completion',
            label: schedule.isCompleted ? '标记未完成' : '标记完成',
            icon: schedule.isCompleted
                ? Icons.undo_outlined
                : Icons.check_circle_outline,
            onTap: () => onToggleCompletion(!schedule.isCompleted),
          ),
          PactaActionItem(
            id: 'delete',
            label: '删除安排',
            icon: Icons.delete_outline,
            destructive: true,
            onTap: onDelete,
          ),
        ],
      ),
    );
  }
}

/// 订阅身份：同一个仓储、同一个月窗口才复用同一条订阅。
class _ScheduleSource {
  const _ScheduleSource({
    required this.repository,
    required this.month,
    required this.from,
    required this.to,
  });

  final ScheduleRepository repository;
  final DateTime month;
  final DateTime from;
  final DateTime to;

  bool matches(_ScheduleSource other) =>
      identical(repository, other.repository) &&
      month == other.month &&
      from == other.from &&
      to == other.to;
}

/// 单条安排覆盖的日历日（账号显示时区）。
///
/// 全天日程直接使用已存的日期串；定时日程把 UTC 时刻换算到显示时区，
/// 结束时刻恰为零点时不计入次日。
List<DateTime> scheduleDays(Schedule schedule, String displayTimeZoneId) {
  if (schedule.allDay) {
    final start = _parseScheduleDate(schedule.allDayStartDate);
    if (start == null) return const [];
    final endExclusive = _parseScheduleDate(schedule.allDayEndDateExclusive);
    final result = <DateTime>[];
    var cursor = start;
    final limit = endExclusive ?? start.add(const Duration(days: 1));
    var guard = 0;
    while (cursor.isBefore(limit) && guard < 370) {
      result.add(cursor);
      cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
      guard++;
    }
    return result;
  }
  final location = PactaTimeZones.location(displayTimeZoneId);
  final start = timezone.TZDateTime.from(schedule.startsAt.toUtc(), location);
  var end = timezone.TZDateTime.from(schedule.endsAt.toUtc(), location);
  if (!end.isAfter(start)) end = start;
  final endsAtMidnight = end.hour == 0 && end.minute == 0;
  final lastDay = endsAtMidnight && end.isAfter(start)
      ? end.subtract(const Duration(minutes: 1))
      : end;
  return [
    for (
      var day = DateTime(start.year, start.month, start.day);
      !day.isAfter(DateTime(lastDay.year, lastDay.month, lastDay.day));
      day = DateTime(day.year, day.month, day.day + 1)
    )
      day,
  ];
}

/// 某一天内的安排，按全天在前、开始时刻、稳定 id 排序。
List<Schedule> schedulesOnDay(
  List<Schedule> schedules,
  DateTime day,
  String displayTimeZoneId,
) {
  final result = [
    for (final schedule in schedules)
      if (scheduleDays(schedule, displayTimeZoneId).contains(day)) schedule,
  ];
  result.sort((left, right) {
    if (left.allDay != right.allDay) return left.allDay ? -1 : 1;
    final byStart = left.startsAt.compareTo(right.startsAt);
    if (byStart != 0) return byStart;
    return left.id.compareTo(right.id);
  });
  return result;
}

/// 日程时间标签（账号显示时区）。
String scheduleTimeLabel(Schedule schedule, String displayTimeZoneId) {
  if (schedule.allDay) return '全天';
  final location = PactaTimeZones.location(displayTimeZoneId);
  final start = timezone.TZDateTime.from(schedule.startsAt.toUtc(), location);
  final end = timezone.TZDateTime.from(schedule.endsAt.toUtc(), location);
  return formatScheduleTime(start, end);
}

/// 账号显示时区里的“今天”（仅日期部分）。
DateTime scheduleToday(String displayTimeZoneId, {DateTime? now}) {
  final location = PactaTimeZones.location(displayTimeZoneId);
  final zoned = timezone.TZDateTime.from(
    (now ?? DateTime.now()).toUtc(),
    location,
  );
  return DateTime(zoned.year, zoned.month, zoned.day);
}

/// 覆盖某一天的查询窗口；前后各留一天，避免时区偏移漏掉边界记录。
({DateTime from, DateTime to}) scheduleQueryWindow(
  DateTime day,
  String displayTimeZoneId,
) {
  final location = PactaTimeZones.location(displayTimeZoneId);
  final start = timezone.TZDateTime(
    location,
    day.year,
    day.month,
    day.day,
  ).toUtc();
  final next = timezone.TZDateTime(
    location,
    day.year,
    day.month,
    day.day + 1,
  ).toUtc();
  return (
    from: start.subtract(const Duration(days: 1)),
    to: next.add(const Duration(days: 1)),
  );
}

DateTime? _parseScheduleDate(String? value) {
  if (value == null) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return null;
  return DateTime(parsed.year, parsed.month, parsed.day);
}

/// 时间文本：调用方已把时刻换算到账号显示时区。
String formatScheduleTime(DateTime startsAt, DateTime endsAt) {
  final start = startsAt;
  final end = endsAt;
  String two(int value) => value.toString().padLeft(2, '0');
  final startText = '${two(start.hour)}:${two(start.minute)}';
  final endText = '${two(end.hour)}:${two(end.minute)}';
  final sameDay =
      start.year == end.year &&
      start.month == end.month &&
      start.day == end.day;
  if (sameDay) return '$startText–$endText';
  return '$startText – ${end.month}/${end.day} $endText';
}

String formatReminderOffset(int minutes) {
  if (minutes % 1440 == 0) return '${minutes ~/ 1440} 天';
  if (minutes % 60 == 0) return '${minutes ~/ 60} 小时';
  return '$minutes 分钟';
}
