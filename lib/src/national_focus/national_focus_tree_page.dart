import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../schedules/schedule_repository.dart';
import '../tasks/task_models.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';
import '../time/account_time_zone.dart';
import '../time/national_focus_checkpoints.dart';
import '../time/pacta_time_zones.dart';
import '../ui/pacta_callouts.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_daily_confirmation_tile.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import '../ui/pacta_form_controls.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_modal_sheet.dart';
import '../ui/pacta_page_header.dart';
import '../ui/pacta_popup_menu_button.dart';
import '../ui/pacta_sheet_option_tile.dart';
import '../ui/practice_canvas_chrome.dart';
import 'national_focus_failure_pages.dart';
import 'national_focus_group_dialogs.dart';
import 'national_focus_group_members_page.dart';
import 'national_focus_group_widgets.dart';
import 'national_focus_icons.dart';
import 'national_focus_library_page.dart';
import 'national_focus_lighting_log_repository.dart';
import 'national_focus_models.dart';
import 'national_focus_repository.dart';
import 'national_focus_shared_widgets.dart';

export 'national_focus_failure_pages.dart';
export 'national_focus_library_page.dart';

part 'national_focus_tree_canvas_part.dart';
part 'national_focus_tree_card_actions_part.dart';
part 'national_focus_tree_chrome_part.dart';
part 'national_focus_tree_dialogs_part.dart';

/// The National Focus destination body. The app shell owns the app bar and
/// bottom navigation; this widget owns the tree canvas and its local flows.
part 'national_focus_tree_geometry_part.dart';
part 'national_focus_tree_group_actions_part.dart';
part 'national_focus_tree_node_card_part.dart';
part 'national_focus_tree_nodes_part.dart';
part 'national_focus_tree_sheets_part.dart';
part 'national_focus_tree_snapshot_part.dart';
part 'national_focus_tree_status_part.dart';

class NationalFocusTreePage extends StatefulWidget {
  const NationalFocusTreePage({
    super.key,
    required this.repository,
    this.userId,
    this.viewPreferences = const NationalFocusViewPreferences(),
    this.onNotificationCapabilityUse,
    this.displayTimeZoneLoader,
    this.now,
    this.deviceOffsetOverride,
    this.scheduleRepository,
    this.scheduleGoalsLoader,
    this.lightingLogRepository,
    this.startupAlerts,
  });

  final NationalFocusRepository repository;
  final String? userId;
  final NationalFocusViewPreferences viewPreferences;

  /// Called on the first user action that relies on reminder notifications.
  final VoidCallback? onNotificationCapabilityUse;
  final Future<String?> Function()? displayTimeZoneLoader;
  final DateTime Function()? now;

  /// 测试用设备时区偏移覆盖；生产环境为 null，沿用本机时区偏移。
  final Duration? deviceOffsetOverride;

  /// 日程仓储；为空时卡片详情页不显示「点亮计划」区。
  final ScheduleRepository? scheduleRepository;

  /// 新建点亮计划时的任务来源；为空时编辑器只提供独立事项与国策卡两档。
  final Future<List<Goal>> Function()? scheduleGoalsLoader;

  /// 手动点亮/复亮的日志仓储（R7）；为空时只改卡片状态、不附加日志。
  final NationalFocusLightingLogRepository? lightingLogRepository;

  /// 启动提示 host：由践行外壳注入，在非沉浸态下悬浮于单行顶栏下方。
  final Widget? startupAlerts;

  @override
  State<NationalFocusTreePage> createState() => _NationalFocusTreePageState();
}

class _NationalFocusTreePageState extends State<NationalFocusTreePage> {
  bool _detailed = false;
  bool _viewBusy = false;
  bool _viewReadFailed = false;
  bool _viewSaveFailed = false;
  int _viewRequest = 0;

  /// 沉浸画布：独立于外壳时由页面自持；在践行外壳内与切换器共享 notifier。
  bool _immersive = false;
  ValueNotifier<bool>? _chromeImmersive;

  /// 「适应屏幕」入口在右侧工具坞里，需要直接调用画布状态回到全览。
  final GlobalKey<NationalFocusTreeCanvasState> _canvasKey =
      GlobalKey<NationalFocusTreeCanvasState>();

  NationalFocusTreeStructure? _layoutStructure;
  bool? _layoutDetailed;
  double? _layoutTextScale;
  Map<String, double> _branchWidths = const {};
  double _forestWidth = 0;
  double _forestHeightValue = 0;

  NationalFocusCard? _placementCard;
  String? _error;
  String _displayTimeZoneId = 'Etc/UTC';

  /// 点亮计划编辑器的任务来源；只在用户第一次新建点亮计划时读一次。
  ///
  /// 树页本身不订阅目标流：目标只在编辑器里用来选择关联任务，读到一次
  /// 就足够；读失败按空列表处理，编辑器仍提供独立事项与国策卡两档。
  List<Goal> _scheduleGoals = const [];
  bool _scheduleGoalsLoaded = false;

  /// 结算用的账号时区。与仓储读同一份账号值，界面的确认窗口才不会和后台
  /// 实际结算的窗口错开。
  String _checkpointTimeZoneId =
      AccountTimeZones.defaultNationalFocusTimeZoneId;
  late DateTime _now;
  final Set<String> _busyCardIds = {};
  final Set<String> _busyGroupIds = {};
  bool _confirming = false;
  Timer? _settlementTimer;

  @override
  void initState() {
    super.initState();
    _now = (widget.now?.call() ?? DateTime.now()).toUtc();
    _loadDisplayTimeZone();
    _loadCheckpointTimeZone();
    _loadView();
    _settlementTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshCheckpointState(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _chromeImmersive = PracticeCanvasChrome.maybeImmersiveOf(context);
  }

  @override
  void didUpdateWidget(covariant NationalFocusTreePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.viewPreferences != widget.viewPreferences) {
      _loadView();
    }
    if (oldWidget.repository != widget.repository) {
      _resubscribeTree();
    }
  }

  // ---------------------------------------------------------------------
  // 国策树快照：卡片流 + 组流合并成一份快照
  // ---------------------------------------------------------------------

  final StreamController<_NationalFocusTreeSnapshot> _treeController =
      StreamController<_NationalFocusTreeSnapshot>.broadcast();
  StreamSubscription<List<NationalFocusCard>>? _cardSubscription;
  StreamSubscription<List<NationalFocusGroup>>? _groupSubscription;
  StreamSubscription<List<NationalFocusCard>>? _librarySubscription;
  List<NationalFocusCard> _treeCards = const [];
  List<NationalFocusGroup> _treeGroups = const [];
  List<NationalFocusCard> _libraryCards = const [];
  bool _cardsReady = false;
  bool _groupsReady = false;
  Object? _treeStreamError;
  NationalFocusTreeStructure? _cachedStructure;
  int _cachedStructureKey = 0;

  /// 卡片与组各自是一个 `watch()`：任一侧变化都推一份完整快照。
  ///
  /// 两个查询必须合并后再交给界面，否则组头会在卡片刷新之前读到上一条
  /// 成员列表，推导出错误的三态与错误的 M/N。
  /// 只在首次访问时构造一次：build 每次都取同一个 Stream 实例，
  /// 否则 StreamBuilder 会每帧重新订阅、每帧收到一份快照，把界面打成无限重建。
  Stream<_NationalFocusTreeSnapshot>? _treeSnapshotStreamCache;

  _NationalFocusTreeSnapshot? _latestSnapshot;

  @override
  void dispose() {
    _settlementTimer?.cancel();
    unawaited(_cardSubscription?.cancel());
    unawaited(_groupSubscription?.cancel());
    unawaited(_librarySubscription?.cancel());
    unawaited(_treeController.close());
    super.dispose();
  }

  void updateState(void Function() mutate) => setState(mutate);

  void _setImmersive(bool value) {
    final notifier = _chromeImmersive;
    if (notifier == null) {
      updateState(() => _immersive = value);
    } else {
      notifier.value = value;
    }
  }

  @override
  Widget build(BuildContext context) => buildCanvas(context);
}

/// Per-user choices on this installation, outside business-data snapshots.
class NationalFocusViewPreferences {
  const NationalFocusViewPreferences({
    this.preferencesLoader = SharedPreferences.getInstance,
  });

  final Future<SharedPreferences> Function() preferencesLoader;

  String _key(String userId) => 'pacta.device.national_focus.detailed.$userId';

  Future<bool> load(String userId) async {
    final preferences = await preferencesLoader();
    // A failed legacy write can leave its in-memory cache ahead of disk.
    await preferences.reload();
    return preferences.getBool(_key(userId)) ?? false;
  }

  Future<void> save(String userId, bool detailed) async {
    final preferences = await preferencesLoader();
    if (!await preferences.setBool(_key(userId), detailed)) {
      throw StateError('国策视图偏好未保存。');
    }
  }
}
