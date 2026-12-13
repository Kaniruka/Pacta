import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_providers.dart';
import '../focus/focus_models.dart';
import '../focus/focus_repository.dart';
import '../national_focus/national_focus_models.dart';
import '../national_focus/national_focus_repository.dart';
import '../profile/profile_models.dart';
import '../schedules/schedule_repository.dart';
import '../tasks/preference_storage_fallback.dart';
import '../tasks/task_models.dart';
import '../tasks/task_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../time/account_time_zone.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_hold_action_reorder.dart';
import '../ui/pacta_horizontal_pager.dart';
import '../ui/pacta_page_header.dart';
import 'goal_task_cards.dart';
import 'plan_calendar_view.dart';
import 'plan_target.dart';
import 'start_task_focus.dart';
import 'task_dialogs.dart';

part 'plan_page_gestures_part.dart';
part 'plan_page_build_part.dart';
part 'plan_page_goals_part.dart';
part 'plan_page_calendar_part.dart';

enum _PlanView { goals, calendar }

/// 计划目的地：目标与日历两个视图，承载既有目标/任务管理与自有日程。
///
/// 显示时区由调用方以账号值解析后传入（02 合并前是适配器），本页不读取
/// 设备级显示偏好；目标/任务的创建、编辑、完成、删除都在这里完成。

class PlanPage extends ConsumerStatefulWidget {
  const PlanPage({
    super.key,
    required this.displayTimeZoneLoader,
    this.navigationTarget,
    this.goalViewPreferences = const GoalViewPreferences(),
    this.startupAlerts,
  });

  final Future<String> Function() displayTimeZoneLoader;

  /// 每个目标独立的"隐藏已完成"设备偏好；测试可注入替身。
  final GoalViewPreferences goalViewPreferences;

  /// 普通安排提醒点开的目标（06 通知）；null 表示正常进入计划页。
  final PlanTarget? navigationTarget;

  /// 启动提示 host：挂在「计划」页头下方并随列表内容一起滚动。
  final Widget? startupAlerts;

  @override
  ConsumerState<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends ConsumerState<PlanPage> {
  late var _view = widget.navigationTarget == null
      ? _PlanView.goals
      : _PlanView.calendar;
  late final Future<String> _fallbackDisplayTimeZoneId = widget
      .displayTimeZoneLoader();

  /// 键是 “用户::目标”，切换账号或目标都不会串门。
  final Map<String, bool> _hideCompletedByGoal = <String, bool>{};
  final Set<String> _hideCompletedLoading = <String>{};

  /// 目标页只订阅一份看板指标。
  ///
  /// 指标流每次事件都会触发一次全表重算；如果给每个目标各建一条订阅，
  /// N 个目标就是 N 次重算 + N 份重建。这里按（仓储, 显示时区）缓存
  /// **流实例**，只在来源真正变化时重新订阅，build 本身不再反复订阅。
  Object? _metricsRepository;
  String? _metricsTimeZoneId;
  Stream<FocusDashboardMetrics>? _metricsStream;

  Stream<FocusDashboardMetrics> _dashboardMetrics(
    FocusRepository repository,
    String timeZoneId,
  ) {
    if (!identical(repository, _metricsRepository) ||
        timeZoneId != _metricsTimeZoneId) {
      _metricsRepository = repository;
      _metricsTimeZoneId = timeZoneId;
      // 页面重建时 StreamBuilder 会重新监听；单订阅流第二次监听会抛
      // 「Stream has already been listened to」。转成广播流并在无人监听时
      // 暂停而不是取消底层订阅，既能重复监听，也不会反复触发全表重算。
      _metricsStream = repository
          .watchDashboardMetrics(timeZoneId: timeZoneId)
          .asBroadcastStream(onCancel: (subscription) => subscription.resume());
    }
    return _metricsStream!;
  }

  /// 内容区左右滑动与分段按钮共用同一个页码。
  late final PageController _pageController = PageController(
    initialPage: _pageOf(_view),
  );

  /// 手势跟手的拖动现场：起点页、起点像素与累计位移。
  ///
  /// 跟手位移用 PageView 自己的 pixels 表达，松手时只要真实页码没到目标页就
  /// 补一段 240ms 吸附动画——半页位置不会被 `.round()` 误判成「已经到位」。
  bool _isDragging = false;
  int _dragStartPage = 0;
  double _dragStartPixels = 0;
  double _dragDx = 0;
  double _dragDy = 0;

  /// 日历要能读出"已删除的任务"名称：按普通目标列表变化时刷新一次带墓碑的读取。
  List<Goal>? _calendarGoalsSource;
  Future<List<Goal>>? _calendarGoalsFuture;

  /// 日历要用的国策卡全集（含软删除的卡，用于保留既有链接的可读身份）。
  ///
  /// 与目标一样按仓储身份缓存：切账号、切仓储都会重读，同一次会话里来回
  /// 切视图不重复查库。
  NationalFocusRepository? _calendarCardsSource;
  Future<List<NationalFocusCard>>? _calendarCardsFuture;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(PlanPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.navigationTarget == null ||
        widget.navigationTarget == oldWidget.navigationTarget) {
      return;
    }
    setState(() => _view = _PlanView.calendar);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      _pageController.jumpToPage(_pageOf(_PlanView.calendar));
    });
  }

  void updateState(void Function() mutate) => setState(mutate);

  @override
  Widget build(BuildContext context) => buildPlanPage(context);
}

/// 页序显式映射：不把枚举序号当页码，改枚举顺序不会静默错位。
int _pageOf(_PlanView view) => switch (view) {
  _PlanView.goals => 0,
  _PlanView.calendar => 1,
};

_PlanView _viewOfPage(int page) => switch (page) {
  0 => _PlanView.goals,
  _ => _PlanView.calendar,
};

/// 每个目标独立的"隐藏已完成任务"设备偏好。
///
/// 键里同时包含用户与目标，因此不同目标、不同账号互不影响；偏好只落在
/// 本机，不进入业务数据快照。没有初始化 `WidgetsFlutterBinding` 的纯 Dart
/// 场景（或宿主没有 SharedPreferences 插件）退回进程内内存表：读到的默认
/// 值仍是 `false`，但同一次运行内的切换保持一致，不会把页面弄崩。
class GoalViewPreferences {
  const GoalViewPreferences({
    this.preferencesLoader = SharedPreferences.getInstance,
  });

  final Future<SharedPreferences> Function() preferencesLoader;

  static final Map<String, bool> _memoryFallback = <String, bool>{};

  String keyFor(String userId, String goalId) =>
      'pacta.device.goal.hide_completed.v1.$userId.$goalId';

  Future<bool> hideCompletedTasks({
    required String userId,
    required String goalId,
  }) async {
    final key = keyFor(userId, goalId);
    final preferences = await _preferencesOrNull();
    if (preferences == null) return _memoryFallback[key] ?? false;
    // 旧写入失败可能让内存缓存领先磁盘，读取前对齐一次。
    await preferences.reload();
    return preferences.getBool(key) ?? false;
  }

  Future<void> setHideCompletedTasks({
    required String userId,
    required String goalId,
    required bool hide,
  }) async {
    final key = keyFor(userId, goalId);
    final preferences = await _preferencesOrNull();
    if (preferences == null) {
      _memoryFallback[key] = hide;
      return;
    }
    if (!await preferences.setBool(key, hide)) {
      throw StateError('隐藏已完成任务偏好未保存，请重试。');
    }
  }

  Future<SharedPreferences?> _preferencesOrNull() =>
      loadSharedPreferencesOrNull(preferencesLoader);
}
