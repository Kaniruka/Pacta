import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as timezone;

import '../national_focus/national_focus_models.dart';
import '../notifications/schedule_reminder_plan.dart';
import '../schedules/schedule_models.dart';
import '../schedules/schedule_repeat.dart';
import '../schedules/schedule_repeat_editor.dart';
import '../tasks/task_models.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../time/pacta_time_zones.dart';
import '../ui/pacta_time_picker.dart';

part 'schedule_editor_actions_part.dart';
part 'schedule_editor_build_part.dart';

/// 起止时间非法时的统一内联文案（编辑器与改期共用同一句）。
part 'schedule_editor_shared_part.dart';
part 'schedule_editor_sheets_part.dart';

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
    // 三个卡片列表（树、卡片库、已删除）都查不到的 id 是旧数据里的悬空
    // 链接（卡已被硬删除），按独立事项处理，见 [_knownLinkedCardId]。
    final initialCardId =
        initial?.nationalFocusCardId ??
        (initial == null ? widget.initialNationalFocusCardId : null);
    _nationalFocusCardId = _knownLinkedCardId(initialCardId);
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

  /// 当前卡片范围（树、卡片库、已删除列表）里能查到的关联卡 id。
  ///
  /// 旧数据可能留下指向已硬删除卡片的悬空链接：三处都查不到时这个链接已
  /// 无从展示，按独立事项处理，避免下拉框的初值不在选项里触发断言；保存
  /// 时会把这条安排规范化回无关联。日历列表的「已删除的国策卡」展示不变。
  String? _knownLinkedCardId(String? cardId) {
    if (cardId == null) return null;
    for (final card in widget.nationalFocusCards) {
      if (card.id == cardId) return cardId;
    }
    return null;
  }

  /// 已能查到的关联卡；软删除的卡也算（以禁用的「已删除」项展示）。
  NationalFocusCard? get _linkedNationalFocusCard {
    final cardId = _knownLinkedCardId(_nationalFocusCardId);
    if (cardId == null) return null;
    for (final card in widget.nationalFocusCards) {
      if (card.id == cardId) return card;
    }
    return null;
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

  void updateState(void Function() mutate) => setState(mutate);

  @override
  Widget build(BuildContext context) => buildSheet(context);
}
