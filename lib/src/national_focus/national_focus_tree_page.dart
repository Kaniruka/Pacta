import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../focus/focus_time_zones.dart';
import '../profile/account_time_zone.dart';
import '../schedules/schedule_repository.dart';
import '../tasks/task_models.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_page_header.dart';
import '../ui/pacta_popup_menu_button.dart';
import 'national_focus_checkpoints.dart';
import 'national_focus_failure_pages.dart';
import 'national_focus_group_dialogs.dart';
import 'national_focus_group_members_page.dart';
import 'national_focus_group_widgets.dart';
import 'national_focus_icons.dart';
import 'national_focus_library_page.dart';
import 'national_focus_models.dart';
import 'national_focus_repository.dart';
import 'national_focus_shared_widgets.dart';
import 'national_focus_view_preferences.dart';

export 'national_focus_failure_pages.dart';
export 'national_focus_library_page.dart';

/// The National Focus destination body. The app shell owns the app bar and
/// bottom navigation; this widget owns the tree canvas and its local flows.
class NationalFocusTreePage extends StatefulWidget {
  const NationalFocusTreePage({
    super.key,
    required this.repository,
    this.userId,
    this.viewPreferences = const NationalFocusViewPreferences(),
    this.onOpenAiAnalysis,
    this.onTodayConfirmed,
    this.onNotificationCapabilityUse,
    this.displayTimeZoneLoader,
    this.now,
    this.deviceOffsetOverride,
    this.scheduleRepository,
    this.scheduleGoalsLoader,
  });

  final NationalFocusRepository repository;

  /// 今日确认成功后回调一次。批量确认在整批（含逐项例外）结束时只回调一次；
  /// 普通编辑、点亮、熄灭不触发。
  final Future<void> Function()? onTodayConfirmed;
  final String? userId;
  final NationalFocusViewPreferences viewPreferences;
  final VoidCallback? onOpenAiAnalysis;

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

  @override
  State<NationalFocusTreePage> createState() => _NationalFocusTreePageState();
}

class _NationalFocusTreePageState extends State<NationalFocusTreePage> {
  bool _detailed = false;
  bool _viewBusy = false;
  bool _viewReadFailed = false;
  bool _viewSaveFailed = false;
  int _viewRequest = 0;

  /// 画布几何缓存：分支宽/高在结构、详简视图或字号变化前保持不变。
  ///
  /// `_branchWidth`/`_branchHeight` 是递归的，而且每个节点又要为自己的子行
  /// 再算一遍子节点宽度；每次 setState 都重算是 O(n²) 的拖拽开销。这里用
  /// 结构实例（`_structure()` 已经按内容去重）+ 详简 + 字号标尺作键，
  /// 命中时直接读表。
  NationalFocusTreeStructure? _layoutStructure;
  bool? _layoutDetailed;
  double? _layoutTextScale;
  Map<String, double> _branchWidths = const {};
  double _forestWidth = 0;
  double _forestHeightValue = 0;

  void _ensureLayout(
    List<NationalFocusTreeNodeRef> roots,
    NationalFocusTreeStructure structure,
  ) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    if (identical(structure, _layoutStructure) &&
        _layoutDetailed == _detailed &&
        _layoutTextScale == textScale) {
      return;
    }
    final widths = <String, double>{};
    final heights = <String, double>{};
    // 自底向上记忆化：递归分支也走同一张表，`_branchWidthOf` 才能对每个
    // 后代节点命中；否则只有根被算过，子分支宽度全读成 0。
    double widthOf(NationalFocusTreeNodeRef node) {
      final cached = widths[node.id];
      if (cached != null) return cached;
      final ownWidth = node.isCard
          ? _treeNodeWidth
          : _groupFrameWidthFor(node.group!.id, structure);
      final children = structure.childrenOf(node);
      final width = children.isEmpty
          ? ownWidth + 16
          : math.max(
              ownWidth,
              children.fold<double>(0, (sum, child) => sum + widthOf(child)),
            );
      widths[node.id] = width;
      return width;
    }

    double heightOf(NationalFocusTreeNodeRef node) {
      final cached = heights[node.id];
      if (cached != null) return cached;
      final own = node.isCard
          ? _nodeHeight
          : _groupHeight(node.group!.id, structure);
      final children = structure.childrenOf(node);
      final height = children.isEmpty
          ? own
          : own + _branchGap + children.map(heightOf).reduce(math.max);
      heights[node.id] = height;
      return height;
    }

    var forestWidth = 0.0;
    var forestHeight = 0.0;
    for (final root in roots) {
      forestWidth += widthOf(root);
      forestHeight = math.max(forestHeight, heightOf(root));
    }
    _branchWidths = widths;
    _forestWidth = forestWidth;
    _forestHeightValue = forestHeight;
    _layoutStructure = structure;
    _layoutDetailed = _detailed;
    _layoutTextScale = textScale;
  }

  double _branchWidthOf(NationalFocusTreeNodeRef node) =>
      _branchWidths[node.id] ?? 0;

  NationalFocusCard? _placementCard;
  String? _error;
  String _displayTimeZoneId = 'Etc/UTC';

  /// 点亮计划编辑器的任务来源；只在用户第一次新建点亮计划时读一次。
  ///
  /// 树页本身不订阅目标流：目标只在编辑器里用来选择关联任务，读到一次
  /// 就足够；读失败按空列表处理，编辑器仍提供独立事项与国策卡两档。
  List<Goal> _scheduleGoals = const [];
  bool _scheduleGoalsLoaded = false;

  Future<void> _loadScheduleGoals() async {
    if (_scheduleGoalsLoaded) return;
    _scheduleGoalsLoaded = true;
    final loader = widget.scheduleGoalsLoader;
    if (loader == null) return;
    try {
      final goals = await loader();
      if (!mounted) return;
      setState(() => _scheduleGoals = goals);
    } catch (_) {
      // 读不到目标不影响点亮计划本身：编辑器的任务档会退回为空列表。
    }
  }

  /// 结算用的账号时区。与仓储读同一份账号值，界面的确认窗口才不会和后台
  /// 实际结算的窗口错开。
  String _checkpointTimeZoneId =
      AccountTimeZones.defaultNationalFocusTimeZoneId;
  late DateTime _now;
  final Set<String> _busyCardIds = {};
  final Set<String> _busyGroupIds = {};
  bool _confirming = false;
  bool _todayBatchOpen = false;
  bool _todayBatchConfirmed = false;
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
  Stream<_NationalFocusTreeSnapshot> get _treeSnapshotStream =>
      _treeSnapshotStreamCache ??= _buildTreeSnapshotStream();

  Stream<_NationalFocusTreeSnapshot>? _treeSnapshotStreamCache;

  Stream<_NationalFocusTreeSnapshot> _buildTreeSnapshotStream() {
    _subscribeTree();
    // 广播流不重放：先把最近一份快照补给新的订阅者，再转发后续更新。
    // 否则 StreamBuilder 刚挂载、首个事件已经发出时会白屏到下一次写库。
    return Stream<_NationalFocusTreeSnapshot>.multi((controller) {
      final latest = _latestSnapshot;
      if (latest != null) controller.add(latest);
      final subscription = _treeController.stream.listen(
        controller.add,
        onError: controller.addError,
        onDone: controller.close,
      );
      controller.onCancel = subscription.cancel;
    });
  }

  _NationalFocusTreeSnapshot? _latestSnapshot;

  void _subscribeTree() {
    _cardSubscription ??= widget.repository.watchTreeCards().listen((cards) {
      _treeCards = cards;
      _cardsReady = true;
      _emitTreeSnapshot();
    }, onError: _emitTreeError);
    _librarySubscription ??= widget.repository.watchLibraryCards().listen((
      cards,
    ) {
      _libraryCards = cards;
      _emitTreeSnapshot();
    }, onError: _emitTreeError);
    _groupSubscription ??= widget.repository.watchTreeGroups().listen((groups) {
      _treeGroups = groups;
      _groupsReady = true;
      _emitTreeSnapshot();
    }, onError: _emitTreeError);
  }

  void _resubscribeTree() {
    _treeSnapshotStreamCache = null;
    unawaited(_cardSubscription?.cancel());
    unawaited(_groupSubscription?.cancel());
    unawaited(_librarySubscription?.cancel());
    _cardSubscription = null;
    _groupSubscription = null;
    _librarySubscription = null;
    _cardsReady = false;
    _groupsReady = false;
    _treeCards = const [];
    _treeGroups = const [];
    _libraryCards = const [];
    _treeStreamError = null;
    _cachedStructure = null;
    _latestSnapshot = null;
    _subscribeTree();
  }

  void _emitTreeError(Object error, StackTrace stackTrace) {
    _treeStreamError = error;
    if (!_treeController.isClosed) {
      _treeController.addError(error, stackTrace);
    }
  }

  void _emitTreeSnapshot() {
    if (_treeStreamError != null) return;
    if (!_cardsReady || !_groupsReady) return;
    final snapshot = _NationalFocusTreeSnapshot(
      cards: _treeCards,
      groups: _treeGroups,
      structure: _structure(),
    );
    _latestSnapshot = snapshot;
    if (!_treeController.isClosed) _treeController.add(snapshot);
  }

  /// 结构索引只在卡片或组真正变化时重建：画布每次 setState 都会重排，
  /// 但索引本身是纯推导，没必要跟着每帧重算。
  NationalFocusTreeStructure _structure() {
    final key = Object.hash(
      Object.hashAll([
        for (final card in _treeCards)
          Object.hash(
            card.id,
            card.state,
            card.name,
            card.iconKey,
            card.groupId,
            card.parentId,
            card.parentGroupId,
            card.isInTree,
            card.updatedAt,
          ),
      ]),
      Object.hashAll([
        for (final card in _libraryCards)
          Object.hash(card.id, card.state, card.name, card.updatedAt),
      ]),
      Object.hashAll([
        for (final group in _treeGroups)
          Object.hash(
            group.id,
            group.name,
            group.iconKey,
            group.parentCardId,
            group.parentGroupId,
            group.allowedFailures,
            group.updatedAt,
          ),
      ]),
    );
    if (_cachedStructure == null || key != _cachedStructureKey) {
      _cachedStructure = NationalFocusTreeStructure(
        cards: _treeCards,
        groups: _treeGroups,
        libraryCards: _libraryCards,
      );
      _cachedStructureKey = key;
    }
    return _cachedStructure!;
  }

  Future<void> _loadView() async {
    final request = ++_viewRequest;
    final userId = widget.userId;
    setState(() {
      _detailed = false;
      _viewReadFailed = false;
      _viewSaveFailed = false;
      _viewBusy = userId != null;
    });
    if (userId == null) return;
    try {
      final detailed = await widget.viewPreferences.load(userId);
      if (mounted && request == _viewRequest) {
        setState(() => _detailed = detailed);
      }
    } catch (_) {
      if (mounted && request == _viewRequest) {
        setState(() => _viewReadFailed = true);
      }
    } finally {
      if (mounted && request == _viewRequest) {
        setState(() => _viewBusy = false);
      }
    }
  }

  Future<void> _saveView(bool detailed) async {
    if (_viewBusy) return;
    final request = ++_viewRequest;
    final userId = widget.userId;
    setState(() {
      _detailed = detailed;
      _viewReadFailed = false;
      _viewSaveFailed = false;
      _viewBusy = userId != null;
    });
    if (userId == null) return;
    try {
      await widget.viewPreferences.save(userId, detailed);
    } catch (_) {
      if (mounted && request == _viewRequest) {
        setState(() => _viewSaveFailed = true);
      }
    } finally {
      if (mounted && request == _viewRequest) {
        setState(() => _viewBusy = false);
      }
    }
  }

  @override
  void dispose() {
    _settlementTimer?.cancel();
    unawaited(_cardSubscription?.cancel());
    unawaited(_groupSubscription?.cancel());
    unawaited(_librarySubscription?.cancel());
    unawaited(_treeController.close());
    super.dispose();
  }

  Future<void> _loadDisplayTimeZone() async {
    try {
      final zoneId = await widget.displayTimeZoneLoader?.call();
      if (!mounted || zoneId == null || !FocusTimeZones.contains(zoneId)) {
        return;
      }
      setState(() => _displayTimeZoneId = zoneId);
    } catch (_) {
      // UTC remains a clear fallback if the device zone cannot be read.
    }
  }

  /// 确认窗口与结算窗口必须来自同一个账号时区，因此直接问仓储。
  Future<void> _loadCheckpointTimeZone() async {
    final repository = widget.repository;
    if (repository is! LocalNationalFocusRepository) return;
    try {
      final zoneId = await repository.checkpointTimeZoneId();
      if (!mounted || zoneId == _checkpointTimeZoneId) return;
      setState(() => _checkpointTimeZoneId = zoneId);
    } catch (_) {
      // 读不到账号时区就按北京时间结算，与仓储的回退一致。
    }
  }

  /// 结算说明：账号时区的 04:00，设备时区不同时并列显示本机时间。
  String get _checkpointSummary => AccountTimeZones.formatCheckpointComparison(
    accountTimeZoneId: _checkpointTimeZoneId,
    referenceUtc: _now,
    deviceOffsetOverride: widget.deviceOffsetOverride,
  );

  Future<void> _refreshCheckpointState() async {
    _now = (widget.now?.call() ?? DateTime.now()).toUtc();
    try {
      await widget.repository.settleDueCheckpoints();
    } catch (_) {
      // Keep the last readable tree visible; the next repository operation
      // retries settlement and reports any actionable error.
    }
    if (mounted) setState(() {});
  }

  Future<void> _confirmToday() async {
    if (_confirming) return;
    // Confirming is a real reminder-related use, so ask once if still needed.
    widget.onNotificationCapabilityUse?.call();
    setState(() {
      _confirming = true;
      _error = null;
    });
    final windowEnd = _confirmationWindowEnd();
    _todayBatchOpen = true;
    _todayBatchConfirmed = false;
    try {
      final count = await widget.repository.confirmToday(
        expectedConfirmationCheckpoint: windowEnd,
      );
      if (count > 0) _recordTodayConfirmation();
      if (count > 0 && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('已确认 $count 个国策节点今日继续有效。')));
      }
      final handledWithException = await _confirmExceptionPendingCards(
        windowEnd,
      );
      if (!mounted) return;
      final remaining = await _loadedExceptionPendingCards();
      if (!mounted) return;
      if (count == 0 && handledWithException == 0 && remaining.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('当前没有待确认节点。')));
      }
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    } finally {
      _todayBatchOpen = false;
      // 部分成功（含逐项例外被关闭）也要为已成功的变更排一次上传。
      if (_todayBatchConfirmed) {
        _todayBatchConfirmed = false;
        _queueTodayConfirmationUpload();
      }
      if (mounted) setState(() => _confirming = false);
    }
  }

  /// 记录一次成功的今日确认；批量期间只记标记，结束后统一回调一次。
  void _recordTodayConfirmation() {
    if (_todayBatchOpen) {
      _todayBatchConfirmed = true;
      return;
    }
    _queueTodayConfirmationUpload();
  }

  void _queueTodayConfirmationUpload() {
    final callback = widget.onTodayConfirmed;
    if (callback == null) return;
    // 上传由协调器排队与重试，界面不为网络等待阻塞。
    unawaited(callback().catchError((Object _) {}));
  }

  /// Walks pending nodes that carry exception or precedent notes one by one.
  /// Closing the panel leaves the remaining nodes pending.
  Future<int> _confirmExceptionPendingCards(DateTime windowEnd) async {
    var handled = 0;
    while (mounted && _isSameConfirmationWindow(windowEnd)) {
      final pending = await _loadedExceptionPendingCards();
      if (!mounted) break;
      if (pending.isEmpty) break;
      if (!_isSameConfirmationWindow(windowEnd)) break;
      final card = pending.first;
      final action = await showDialog<_ExceptionConfirmationAction>(
        context: context,
        builder: (_) =>
            _ExceptionConfirmationDialog(card: card, remaining: pending.length),
      );
      if (!mounted ||
          action == null ||
          action == _ExceptionConfirmationAction.close) {
        break;
      }
      final stateBefore = card.state;
      if (action == _ExceptionConfirmationAction.confirm) {
        await _lightCard(card, expectedCheckpoint: windowEnd);
      } else {
        if (!_isSameConfirmationWindow(windowEnd)) break;
        await _extinguishCard(card, expectedCheckpoint: windowEnd);
      }
      if (!mounted) break;
      final refreshed = await widget.repository.getTreeCards();
      final updated = refreshed.where((item) => item.id == card.id).firstOrNull;
      if (updated == null || updated.state == stateBefore) break;
      handled++;
    }
    return handled;
  }

  DateTime _confirmationWindowEnd() => nextNationalFocusCheckpoint(
    (widget.now?.call() ?? DateTime.now()).toUtc(),
    timeZoneId: _checkpointTimeZoneId,
  );

  bool _isSameConfirmationWindow(DateTime windowEnd) =>
      _confirmationWindowEnd().isAtSameMomentAs(windowEnd);

  Future<List<NationalFocusCard>> _loadedExceptionPendingCards() async {
    final cards = await widget.repository.getTreeCards();
    final groups = await widget.repository.getTreeGroups();
    final structure = NationalFocusTreeStructure(cards: cards, groups: groups);
    final pending =
        [
          for (final card in cards)
            if (card.state == NationalFocusCardState.pendingTodayConfirmation &&
                (card.exceptionNotes?.trim().isNotEmpty ?? false) &&
                !_hasExtinguishedAncestor(card, structure) &&
                structure.ancestorBlockReason(
                      NationalFocusTreeNodeRef.card(card),
                    ) ==
                    null)
              card,
        ]..sort((first, second) {
          final byCreated = first.createdAt.compareTo(second.createdAt);
          return byCreated != 0 ? byCreated : first.id.compareTo(second.id);
        });
    return pending;
  }

  bool _hasExtinguishedAncestor(
    NationalFocusCard card,
    NationalFocusTreeStructure structure,
  ) => structure.hasExtinguishedAncestor(NationalFocusTreeNodeRef.card(card));

  Future<void> _lightCard(
    NationalFocusCard card, {
    DateTime? expectedCheckpoint,
  }) async {
    if (!_busyCardIds.add(card.id)) return;
    setState(() => _error = null);
    try {
      await widget.repository.lightCard(
        card.id,
        expectedConfirmationCheckpoint: expectedCheckpoint,
      );
      if (card.state == NationalFocusCardState.pendingTodayConfirmation) {
        _recordTodayConfirmation();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              card.state == NationalFocusCardState.pendingTodayConfirmation
                  ? '已确认「${card.name}」今日继续有效。'
                  : '已点亮「${card.name}」。',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    } finally {
      _busyCardIds.remove(card.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _extinguishCard(
    NationalFocusCard card, {
    DateTime? expectedCheckpoint,
  }) async {
    late final List<NationalFocusCard> treeCards;
    try {
      treeCards = await widget.repository.getTreeCards();
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
      return;
    }
    if (!mounted) return;
    final childrenByParent = <String, List<NationalFocusCard>>{};
    for (final treeCard in treeCards) {
      final parentId = treeCard.parentId;
      if (parentId != null) {
        childrenByParent.putIfAbsent(parentId, () => []).add(treeCard);
      }
    }
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _ExtinguishReasonDialog(
        card: card,
        descendantCount: _descendantsOf(card.id, childrenByParent).length,
      ),
    );
    if (reason == null || !mounted) return;
    if (expectedCheckpoint != null &&
        !_isSameConfirmationWindow(expectedCheckpoint)) {
      // The reason dialog stayed open across the checkpoint. Settle and leave
      // the old batch rather than extinguishing new-day state.
      try {
        await widget.repository.settleDueCheckpoints();
      } catch (_) {
        // The next read still reflects the latest readable tree.
      }
      if (mounted) setState(() {});
      return;
    }
    if (!_busyCardIds.add(card.id)) return;

    setState(() => _error = null);
    try {
      await widget.repository.extinguishCard(
        cardId: card.id,
        failureReason: reason,
        expectedConfirmationCheckpoint: expectedCheckpoint,
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('已熄灭「${card.name}」。')));
      }
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    } finally {
      _busyCardIds.remove(card.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _openFailureRecords() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => NationalFocusFailureHistoryPage(
          repository: widget.repository,
          displayTimeZoneId: _displayTimeZoneId,
          accountCheckpointTimeZoneId: _checkpointTimeZoneId,
          nextCheckpointAt: nextNationalFocusCheckpoint(
            _now,
            timeZoneId: _checkpointTimeZoneId,
          ),
        ),
      ),
    );
  }

  BoxConstraints _nationalFocusSheetConstraints(BuildContext context) {
    final media = MediaQuery.of(context);
    final usableHeight = media.size.height - media.viewPadding.top;
    return BoxConstraints(maxHeight: usableHeight * 0.8);
  }

  Future<void> _openNodeActions({
    required NationalFocusCard card,
    required NationalFocusAncestorBlockReason? ancestorBlockReason,
    required String? cascadeSourceLabel,
  }) async {
    final windowEnd = _confirmationWindowEnd();
    final structure = _structure();
    final groupId = card.groupId;
    final group = groupId == null ? null : structure.groupsById[groupId];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: _nationalFocusSheetConstraints(context),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: _NodeActionsSheet(
          card: card,
          ancestorBlockReason: ancestorBlockReason,
          group: group,
          onAction: (action) async {
            Navigator.of(sheetContext).pop();
            if (!mounted) return;
            switch (action) {
              case _NodeAction.light:
                await _lightCard(
                  card,
                  expectedCheckpoint:
                      card.state ==
                          NationalFocusCardState.pendingTodayConfirmation
                      ? windowEnd
                      : null,
                );
              case _NodeAction.details:
                // 详情页会用到任务来源（点亮计划编辑器）；第一次打开时读一次。
                await _loadScheduleGoals();
                if (!mounted) return;
                await Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => NationalFocusCardDetailPage(
                      repository: widget.repository,
                      card: card,
                      lightBlocked: ancestorBlockReason != null,
                      cascadeSourceLabel: cascadeSourceLabel,
                      cascadeSourceGroupName: card.cascadeSourceGroupId == null
                          ? null
                          : _structure()
                                .groupsById[card.cascadeSourceGroupId!]
                                ?.name,
                      displayTimeZoneId: _displayTimeZoneId,
                      scheduleRepository: widget.scheduleRepository,
                      scheduleGoals: _scheduleGoals,
                    ),
                  ),
                );
              case _NodeAction.addChild:
                await _openLibrary(parentId: card.id);
              case _NodeAction.relocate:
                _beginPlacement(card);
              case _NodeAction.extinguish:
                await _extinguishCard(card, expectedCheckpoint: windowEnd);
              case _NodeAction.library:
                await _moveBranchToLibrary(card);
              case _NodeAction.upgradeToGroup:
                await _upgradeCardToGroup(card);
              case _NodeAction.leaveGroup:
                if (group != null) {
                  await _removeMemberFromGroup(group, card);
                }
              case _NodeAction.openGroup:
                if (group != null) await _openGroupActions(group);
            }
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // 国策组操作：新建 / 升级 / 编辑 / 成员 / 解散 / 整支移库
  // ---------------------------------------------------------------------

  /// 新建卡片：直接复用卡片库的编辑器页，工具栏不另造一套表单。
  ///
  /// 与 [NationalFocusLibraryPage._createCard] 同一条路径；返回的卡片落在卡片库，
  /// 需要进树时再放置——与卡片库里的入口行为一致。
  Future<void> _createCard() async {
    final created = await Navigator.of(context).push<NationalFocusCard>(
      MaterialPageRoute<NationalFocusCard>(
        builder: (_) => NationalFocusCardEditorPage(
          repository: widget.repository,
          displayTimeZoneId: _displayTimeZoneId,
        ),
      ),
    );
    if (!mounted || created == null) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('已创建「${created.name}」，可在卡片库中放置。')));
  }

  /// 新建国策组：工具栏与「更多」菜单共用的唯一入口。
  Future<void> _createGroup() async {
    final result = await showNationalFocusGroupCreateDialog(
      context,
      structure: _structure(),
    );
    if (result == null || !mounted) return;
    setState(() => _error = null);
    try {
      await _runWithCascadeConfirmation(
        (confirmDownstreamCascade) => widget.repository.createGroup(
          draft: result.draft,
          memberCardIds: result.memberCardIds,
          parentCardId: result.parentCardId,
          parentGroupId: result.parentGroupId,
          lightUnlitMembers: result.lightUnlitMembers,
          confirmDownstreamCascade: confirmDownstreamCascade,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已创建国策组「${result.draft.name}」。')));
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    }
  }

  /// 把独立卡片升级为国策组。
  ///
  /// 升级成功后直接接上组操作弹层：用户刚做完"把这张卡变成一个组"，下一步
  /// 必然是继续加成员或调容错，不再多绕一次点组头。
  Future<void> _upgradeCardToGroup(NationalFocusCard card) async {
    final draft = await showNationalFocusUpgradeToGroupDialog(
      context,
      card: card,
    );
    if (draft == null || !mounted) return;
    if (!_busyCardIds.add(card.id)) return;
    setState(() => _error = null);
    try {
      final createdGroup = await widget.repository.upgradeCardToGroup(
        cardId: card.id,
        draft: draft,
      );
      if (!mounted) return;
      // 组流与卡片流各推一份快照，弹层必须等新结构到位再渲染：否则会读到
      // 升级前的成员列表，组头显示旧的三态与 M/N。
      final freshStructure = NationalFocusTreeStructure(
        cards: await widget.repository.getTreeCards(),
        groups: await widget.repository.getTreeGroups(),
        libraryCards: await widget.repository.getLibraryCards(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已把「${card.name}」升级为国策组「${draft.name}」。')),
      );
      await _openGroupActions(createdGroup, structureOverride: freshStructure);
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    } finally {
      _busyCardIds.remove(card.id);
      if (mounted) setState(() {});
    }
  }

  /// 组头 / 组成员两条入口共用的组操作弹层。
  ///
  /// [structureOverride] 用于刚写完库、流还没把新结构送到界面的场景（例如
  /// 升级为国策组之后立刻打开弹层）。
  Future<void> _openGroupActions(
    NationalFocusGroup group, {
    NationalFocusTreeStructure? structureOverride,
  }) async {
    final structure = structureOverride ?? _structure();
    final members = structure.membersOf(group.id);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: _nationalFocusSheetConstraints(context),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: _GroupActionsSheet(
          group: group,
          metrics: structure.metricsOf(group.id),
          memberCount: members.length,
          busy: _busyGroupIds.contains(group.id),
          onEdit: () async {
            Navigator.of(sheetContext).pop();
            await _editGroup(group);
          },
          onManageMembers: () async {
            Navigator.of(sheetContext).pop();
            await _openGroupMembersPage(group);
          },
          onDisband: () async {
            Navigator.of(sheetContext).pop();
            await _disbandGroup(group);
          },
          onMoveBranchToLibrary: () async {
            Navigator.of(sheetContext).pop();
            await _moveGroupBranchToLibrary(group);
          },
        ),
      ),
    );
  }

  Future<void> _openGroupMembersPage(NationalFocusGroup group) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => NationalFocusGroupMembersPage(
          repository: widget.repository,
          groupId: group.id,
          onAddMember: _addGroupMember,
          onRemoveMember: _removeMemberFromGroup,
          onOpenMember: (card, structure) => _openNodeActions(
            card: card,
            ancestorBlockReason: structure.ancestorBlockReason(
              NationalFocusTreeNodeRef.card(card),
            ),
            cascadeSourceLabel: _cascadeSourceLabelOf(card, structure),
          ),
        ),
      ),
    );
  }

  Future<void> _editGroup(NationalFocusGroup group) async {
    final result = await showNationalFocusGroupEditDialog(
      context,
      structure: _structure(),
      group: group,
    );
    if (result == null || !mounted) return;
    if (!_busyGroupIds.add(group.id)) return;
    setState(() => _error = null);
    try {
      await _runWithCascadeConfirmation(
        (confirmDownstreamCascade) => widget.repository.updateGroup(
          groupId: group.id,
          draft: result.draft,
          parentCardId: result.parentCardId,
          parentGroupId: result.parentGroupId,
          clearParent:
              result.parentCardId == null && result.parentGroupId == null,
          confirmDownstreamCascade: confirmDownstreamCascade,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('国策组已更新。')));
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    } finally {
      _busyGroupIds.remove(group.id);
      if (mounted) setState(() {});
    }
  }

  /// 添加成员：逐张走 addCardToGroup。
  ///
  /// 勾选的已熄灭卡片若选择「加入但暂不点亮」，且因此让组超出容错并带走
  /// 点亮/待确认的下游，仓储会抛级联确认信号；这里确认后带
  /// `confirmDownstreamCascade: true` 重试同一张卡片。
  Future<void> _addGroupMember(NationalFocusGroup group) async {
    final result = await showNationalFocusAddMemberDialog(
      context,
      structure: _structure(),
      group: group,
    );
    if (result == null || !mounted || result.cardIds.isEmpty) return;
    if (!_busyGroupIds.add(group.id)) return;
    setState(() => _error = null);
    try {
      for (final cardId in result.cardIds) {
        await _runWithCascadeConfirmation(
          (confirmDownstreamCascade) => widget.repository.addCardToGroup(
            cardId: cardId,
            groupId: group.id,
            lightImmediately: result.lightImmediately,
            confirmDownstreamCascade: confirmDownstreamCascade,
          ),
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已把 ${result.cardIds.length} 张卡片加入国策组「${group.name}」。'),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    } finally {
      _busyGroupIds.remove(group.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _removeMemberFromGroup(
    NationalFocusGroup group,
    NationalFocusCard card,
  ) async {
    final target = await showNationalFocusRemoveMemberDialog(
      context,
      card: card,
      group: group,
    );
    if (target == null || !mounted) return;
    if (!_busyGroupIds.add(group.id)) return;
    setState(() => _error = null);
    try {
      await widget.repository.removeCardFromGroup(
        cardId: card.id,
        moveToLibrary: target == NationalFocusGroupRemoveTarget.library,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('已把「${card.name}」移出国策组。')));
    } catch (error) {
      if (!mounted) return;
      // 移除被下游点亮节点挡住时，仓储给的是可执行的中文说明；这里额外
      // 补一条下一步，账户不必自己猜该先做什么。
      if (error is StateError) {
        await showNationalFocusGroupErrorDialog(
          context,
          error: error,
          hint: '可以先熄灭下游节点、点亮其余成员，或把整支移入卡片库后再调整。',
        );
        if (mounted) setState(() {});
      } else {
        setState(() => _error = formatUserError(error));
      }
    } finally {
      _busyGroupIds.remove(group.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _disbandGroup(NationalFocusGroup group) async {
    final confirmed = await showNationalFocusDisbandGroupDialog(
      context,
      group: group,
      metrics: _structure().metricsOf(group.id),
    );
    if (!confirmed || !mounted) return;
    if (!_busyGroupIds.add(group.id)) return;
    setState(() => _error = null);
    try {
      await widget.repository.disbandGroup(group.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已解散国策组「${group.name}」，成员已上移。')));
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    } finally {
      _busyGroupIds.remove(group.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _moveGroupBranchToLibrary(NationalFocusGroup group) async {
    final structure = _structure();
    final branchCards = <String>{
      for (final member in structure.membersOf(group.id)) member.id,
    };
    for (final id in structure.descendantIds(
      NationalFocusTreeNodeRef.group(group),
    )) {
      if (structure.cardsById.containsKey(id)) branchCards.add(id);
    }
    final confirmed = await showNationalFocusMoveGroupBranchDialog(
      context,
      group: group,
      branchCardCount: branchCards.length,
    );
    if (!confirmed || !mounted) return;
    if (!_busyGroupIds.add(group.id)) return;
    setState(() => _error = null);
    try {
      await widget.repository.moveGroupBranchToLibrary(group.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '已把国策组「${group.name}」及 ${branchCards.length} 张卡片移入卡片库。',
          ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    } finally {
      _busyGroupIds.remove(group.id);
      if (mounted) setState(() {});
    }
  }

  /// 捕获 [NationalFocusCascadeConfirmationRequired] 并给出唯一的确认出口。
  ///
  /// 用户确认后带 `confirmDownstreamCascade: true` 重试同一个写操作；取消则
  /// 原样把异常交回调用方，结构保持未改动。
  Future<T> _runWithCascadeConfirmation<T>(
    Future<T> Function(bool confirmDownstreamCascade) action,
  ) async {
    try {
      return await action(false);
    } on NationalFocusCascadeConfirmationRequired catch (error) {
      if (!mounted) rethrow;
      final confirmed = await showNationalFocusCascadeConfirmationDialog(
        context,
        message: formatUserError(error),
      );
      if (!confirmed) rethrow;
      return action(true);
    }
  }

  Future<void> _openLibrary({String? parentId}) async {
    final card = await Navigator.of(context).push<NationalFocusCard>(
      MaterialPageRoute<NationalFocusCard>(
        builder: (_) => NationalFocusCardLibraryPage(
          repository: widget.repository,
          selectCreatedCard: parentId != null,
          displayTimeZoneId: _displayTimeZoneId,
          scheduleRepository: widget.scheduleRepository,
          scheduleGoals: _scheduleGoals,
        ),
      ),
    );
    if (!mounted || card == null) return;
    if (parentId != null) {
      await _placeCard(card, parentId);
      return;
    }
    setState(() {
      _placementCard = card;
      _error = null;
    });
  }

  void _beginPlacement(NationalFocusCard card) {
    setState(() {
      _placementCard = card;
      _error = null;
    });
  }

  Future<void> _placeAt(String? parentId) async {
    final card = _placementCard;
    if (card == null) return;
    await _placeCard(card, parentId);
  }

  /// 放置模式：把当前卡片挂到所选国策组下面（placeCard 的 parentGroupId）。
  Future<void> _placeAtGroup(String groupId) async {
    final card = _placementCard;
    if (card == null) return;
    await _placeCard(card, null, parentGroupId: groupId);
  }

  Future<void> _placeCard(
    NationalFocusCard card,
    String? parentId, {
    String? parentGroupId,
  }) async {
    setState(() => _error = null);
    try {
      await widget.repository.placeCard(
        cardId: card.id,
        parentId: parentId,
        parentGroupId: parentGroupId,
      );
      final placedCard = await widget.repository.getCard(card.id);
      if (!mounted) return;
      setState(() => _placementCard = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${parentId == null && parentGroupId == null ? '已放到顶层' : '已放置到所选父节点下'}；'
            '${switch (placedCard.state) {
              NationalFocusCardState.extinguished => '请手动点亮。',
              NationalFocusCardState.pendingTodayConfirmation => '请确认。',
              NationalFocusCardState.lit => '当前已点亮。',
            }}',
          ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    }
  }

  Future<void> _moveBranchToLibrary(NationalFocusCard card) async {
    if (_busyCardIds.contains(card.id)) return;
    late final int descendantCount;
    try {
      final treeCards = await widget.repository.getTreeCards();
      final childrenByParent = <String, List<NationalFocusCard>>{};
      for (final treeCard in treeCards) {
        final parentId = treeCard.parentId;
        if (parentId != null) {
          childrenByParent.putIfAbsent(parentId, () => []).add(treeCard);
        }
      }
      descendantCount = _descendantsOf(card.id, childrenByParent).length;
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
      return;
    }
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('移入卡片库？'),
        content: Text(
          descendantCount == 0
              ? '「${card.name}」将移入卡片库。'
              : '「${card.name}」及 $descendantCount 张后代卡片将一起移入卡片库并解除父子关系。之后需要逐张重新放置和点亮。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('移入卡片库'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_busyCardIds.add(card.id)) return;

    setState(() => _error = null);
    try {
      await widget.repository.moveCardToLibrary(card.id);
      if (mounted) {
        final message = descendantCount == 0
            ? '已将「${card.name}」移入卡片库。'
            : '已将「${card.name}」和 $descendantCount 张后代卡片移入卡片库。';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    } finally {
      _busyCardIds.remove(card.id);
      if (mounted) setState(() {});
    }
  }

  void _cancelPlacement() {
    setState(() {
      _placementCard = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: StreamBuilder<_NationalFocusTreeSnapshot>(
      stream: _treeSnapshotStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return NationalFocusTreeMessage(
            icon: Icons.error_outline,
            title: '无法读取国策树',
            message: formatUserError(snapshot.error!),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final treeSnapshot = snapshot.data!;
        final cards = treeSnapshot.cards;
        final structure = treeSnapshot.structure;
        final pendingCount = cards
            .where(
              (card) =>
                  card.state == NationalFocusCardState.pendingTodayConfirmation,
            )
            .length;
        // 顶层节点同时包含独立卡片与国策组：组是一等容器节点，与卡片共享
        // 同一套连接线与布局公式，不再是一条画在卡片下面才出现的特例。
        final roots = structure.roots;
        final placementRef = _placementCard == null
            ? null
            : NationalFocusTreeNodeRef.card(_placementCard!);
        final blockedParentIds = placementRef == null
            ? <String>{}
            : (structure.descendantIds(placementRef)..add(placementRef.id));
        final placementContainsActiveCard =
            placementRef != null &&
            _branchContainsActiveCard(placementRef, structure);
        final placementContainsLitCard =
            placementRef != null &&
            _branchContainsLitCard(placementRef, structure);

        // 页头、工具栏、提示横幅、空态与画布共用同一条纵轴：横向边距只能
        // 来自这一个 gutter 真源，页面里不再散落硬编码的 20dp。
        final gutter = PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width);
        if (roots.isNotEmpty) _ensureLayout(roots, structure);

        return Column(
          children: [
            Expanded(
              child: CustomScrollView(
                key: const PageStorageKey<String>('national-focus-tree'),
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        // 画布保留全宽，页头与其它目的地共用 960 内容列：
                        // 宽屏切换目的地时标题左边距不跳。
                        Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: PactaSpacing.maxContentWidth,
                            ),
                            child: _TreePageHeader(
                              onCreateCard: _placementCard == null
                                  ? _createCard
                                  : null,
                              onCreateGroup: _placementCard == null
                                  ? _createGroup
                                  : null,
                              pendingCount: pendingCount,
                              confirming: _confirming,
                              onConfirm: _placementCard == null
                                  ? _confirmToday
                                  : null,
                              onLibrary: _placementCard == null
                                  ? () => _openLibrary()
                                  : null,
                              onOpenFailureRecords: _openFailureRecords,
                              onOpenAiAnalysis: _placementCard == null
                                  ? widget.onOpenAiAnalysis
                                  : null,
                              detailed: _detailed,
                              onViewSelected:
                                  _placementCard == null && !_viewBusy
                                  ? _saveView
                                  : null,
                              // 每日结算摘要并进工具栏同一行：不再在页头与
                              // 画布之间孤悬一段 20dp 左边距的独立文本。
                              checkpointSummary: _checkpointSummary,
                            ),
                          ),
                        ),
                        if (_viewBusy)
                          Padding(
                            padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 8),
                            child: const Text('正在更新视图…'),
                          ),
                        if (_viewReadFailed || _viewSaveFailed)
                          Padding(
                            padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: NationalFocusInlineError(
                                    _viewReadFailed
                                        ? '视图偏好读取失败，暂用简洁视图。'
                                        : '视图偏好未保存，请重试。',
                                  ),
                                ),
                                TextButton(
                                  onPressed: _viewBusy
                                      ? null
                                      : _viewReadFailed
                                      ? _loadView
                                      : () => _saveView(_detailed),
                                  child: Text(
                                    _viewReadFailed ? '重试读取' : '重试保存',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (_placementCard case final card?)
                          Padding(
                            padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 8),
                            child: _PlacementBanner(
                              card: card,
                              onCancel: _cancelPlacement,
                            ),
                          ),
                        if (_error != null)
                          Padding(
                            padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 8),
                            child: NationalFocusInlineError(_error!),
                          ),
                      ],
                    ),
                  ),
                  if (_placementCard != null)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 8),
                      sliver: SliverToBoxAdapter(
                        child: _TopLevelPosition(
                          isSelecting: _placementCard != null,
                          onTap: _placementCard == null
                              ? null
                              : () => _placeAt(null),
                        ),
                      ),
                    ),
                  if (roots.isEmpty && _placementCard == null)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 20),
                      sliver: SliverToBoxAdapter(
                        child: NationalFocusTreeMessage(
                          icon: Icons.account_tree_outlined,
                          title: '还没有国策',
                          message: '先在卡片库创建国策卡，再回到这里选择顶层或父节点。',
                          action: FilledButton.icon(
                            onPressed: _openLibrary,
                            icon: const Icon(
                              Icons.library_books_outlined,
                              size: PactaIconSizes.sm,
                            ),
                            label: const Text('打开卡片库'),
                          ),
                        ),
                      ),
                    )
                  else if (roots.isNotEmpty)
                    // 实时树填满页头与提示横幅下方的全部剩余视口：
                    // 小/中树不再在卡片中下部截断后留下整条背景空带。
                    // 高度由 SliverConstraints 直接算出（不用
                    // SliverFillRemaining 的 intrinsic 路径，避免 LayoutBuilder
                    // 与 intrinsic 冲突）；内容超高时由页面滚动承接，历史
                    // 只读冻结树仍保持 fitViewportToContent 的紧凑展示。
                    SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final remaining =
                            constraints.viewportMainAxisExtent -
                            constraints.precedingScrollExtent;
                        final canvasHeight = math.max(
                          nationalFocusTreeCanvasMinHeight,
                          remaining - 8 - 16,
                        );
                        return SliverPadding(
                          padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 16),
                          sliver: SliverToBoxAdapter(
                            child: SizedBox(
                              height: canvasHeight,
                              child: NationalFocusTreeCanvas(
                                treeWidth: _forestWidth,
                                treeHeight: _forestHeightValue,
                                // 简洁与详细视图都先给可读取景：初始比例
                                // 不低于默认字号 0.8× / 0.85× 的等价可读
                                // 下限，全览交给「适应屏幕」。
                                minimumFitScale: _detailed
                                    ? _detailedMinimumFitScale
                                    : _compactMinimumFitScale,
                                fillViewport: true,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (
                                      var index = 0;
                                      index < roots.length;
                                      index++
                                    )
                                      _buildBranch(
                                        node: roots[index],
                                        path: '${index + 1}',
                                        structure: structure,
                                        blockedParentIds: blockedParentIds,
                                        placementContainsActiveCard:
                                            placementContainsActiveCard,
                                        placementContainsLitCard:
                                            placementContainsLitCard,
                                        hasExtinguishedAncestor: false,
                                        hasPendingAncestor: false,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 20),
                      sliver: SliverToBoxAdapter(
                        child: NationalFocusTreeMessage(
                          icon: Icons.touch_app_outlined,
                          title: '选择树中的父节点',
                          message: '树中暂时没有可选父节点；你可以把这张卡放到顶层。',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _buildBranch({
    required NationalFocusTreeNodeRef node,
    required String path,
    required NationalFocusTreeStructure structure,
    required Set<String> blockedParentIds,
    required bool placementContainsActiveCard,
    required bool placementContainsLitCard,
    required bool hasExtinguishedAncestor,
    required bool hasPendingAncestor,
  }) {
    final children = structure.childrenOf(node);
    final selecting = _placementCard != null;
    final targetBranchIsExtinguished =
        hasExtinguishedAncestor || _nodeIsExtinguished(node, structure);
    final targetBranchIsPending =
        hasPendingAncestor || _nodeIsPending(node, structure);
    final isBlocked =
        blockedParentIds.contains(node.id) ||
        (placementContainsActiveCard && targetBranchIsExtinguished) ||
        (placementContainsLitCard && targetBranchIsPending);
    final ancestorBlockReason = hasExtinguishedAncestor
        ? NationalFocusAncestorBlockReason.extinguished
        : (hasPendingAncestor
              ? NationalFocusAncestorBlockReason.pendingTodayConfirmation
              : null);
    final Widget nodeWidget;
    if (node.isCard) {
      final card = node.card!;
      nodeWidget = _NationalFocusTreeNode(
        card: card,
        path: path,
        detailed: _detailed,
        selecting: selecting,
        blocked: isBlocked,
        onSelect: selecting && !isBlocked ? () => _placeAt(card.id) : null,
        onOpen: selecting
            ? null
            : () => _openNodeActions(
                card: card,
                ancestorBlockReason: ancestorBlockReason,
                cascadeSourceLabel: _cascadeSourceLabelOf(card, structure),
              ),
      );
    } else {
      final group = node.group!;
      nodeWidget = NationalFocusGroupContainer(
        key: ValueKey('national-focus-group-${group.id}'),
        group: group,
        metrics: structure.metricsOf(group.id),
        compact: !_detailed,
        selecting: selecting,
        blocked: isBlocked,
        onHeaderTap: selecting
            ? (isBlocked ? null : () => _placeAtGroup(group.id))
            : () => _openGroupActions(group),
        onMenuPressed: selecting ? null : () => _openGroupActions(group),
        child: _buildGroupMembers(group, structure),
      );
    }
    final nodeWidth = node.isCard
        ? _treeNodeWidth
        : _groupFrameWidthFor(node.group!.id, structure);
    final height = node.isCard
        ? _nodeHeight
        : _groupHeight(node.group!.id, structure);
    // 分支宽度 = max(自身宽度, 子分支总宽)：组框比成员宽，子节点行必须
    // 在组框下方居中，连接线也要跟着居中，否则竖线会歪在组框一侧。
    // 子分支宽度来自本次快照的几何缓存，不再逐节点重走递归。
    final childWidths = [for (final child in children) _branchWidthOf(child)];
    final childrenWidth = childWidths.fold<double>(0, (sum, w) => sum + w);
    final width = math.max(
      nodeWidth + (children.isEmpty ? 16 : 0),
      childrenWidth,
    );
    final childLeftInset = (width - childrenWidth) / 2;
    return SizedBox(
      width: width,
      child: Column(
        children: [
          Center(
            child: SizedBox(
              width: nodeWidth,
              height: node.isCard ? height : null,
              child: KeyedSubtree(
                key: ValueKey('national-focus-node-${node.id}'),
                child: nodeWidget,
              ),
            ),
          ),
          if (children.isNotEmpty) ...[
            Builder(
              builder: (context) => CustomPaint(
                size: Size(width, _branchGap),
                painter: NationalFocusBranchConnectorPainter(
                  childWidths: childWidths,
                  childLeftInset: childLeftInset,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  strokeWidth: math.max(
                    2,
                    1.25 / NationalFocusTreeCanvasScale.of(context),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = 0; index < children.length; index++)
                  _buildBranch(
                    node: children[index],
                    path: '$path.${index + 1}',
                    structure: structure,
                    blockedParentIds: blockedParentIds,
                    placementContainsActiveCard: placementContainsActiveCard,
                    placementContainsLitCard: placementContainsLitCard,
                    hasExtinguishedAncestor: targetBranchIsExtinguished,
                    hasPendingAncestor: targetBranchIsPending,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// 组框内的成员行：成员始终是独立可点节点，组只提供容器底色。
  Widget _buildGroupMembers(
    NationalFocusGroup group,
    NationalFocusTreeStructure structure,
  ) {
    final members = structure.membersOf(group.id);
    if (members.isEmpty) {
      return Text('这个国策组还没有成员。', style: Theme.of(context).textTheme.bodySmall);
    }
    final selecting = _placementCard != null;
    return Wrap(
      spacing: nationalFocusGroupMemberGap,
      runSpacing: nationalFocusGroupMemberGap,
      children: [
        for (final member in members)
          SizedBox(
            width: _groupMemberWidth,
            height: _groupMemberHeight,
            child: KeyedSubtree(
              key: ValueKey('national-focus-node-${member.id}'),
              child: _NationalFocusTreeNode(
                card: member,
                path: member.name,
                detailed: _detailed,
                compactInGroup: !_detailed,
                // 组成员不能作为父节点：组才是可选的容器，成员只是原子节点。
                selecting: selecting,
                blocked: selecting,
                onSelect: null,
                onOpen: selecting
                    ? null
                    : () => _openNodeActions(
                        card: member,
                        ancestorBlockReason: structure.ancestorBlockReason(
                          NationalFocusTreeNodeRef.card(member),
                        ),
                        cascadeSourceLabel: _cascadeSourceLabelOf(
                          member,
                          structure,
                        ),
                      ),
              ),
            ),
          ),
      ],
    );
  }

  String? _cascadeSourceLabelOf(
    NationalFocusCard card,
    NationalFocusTreeStructure structure,
  ) {
    final groupId = card.cascadeSourceGroupId;
    if (groupId != null) {
      return '国策组「${structure.groupsById[groupId]?.name ?? '上游国策组'}」';
    }
    final sourceCardId = card.cascadeSourceCardId;
    if (sourceCardId == null) return null;
    return structure.cardsById[sourceCardId]?.name ?? '父节点';
  }

  bool _nodeIsExtinguished(
    NationalFocusTreeNodeRef node,
    NationalFocusTreeStructure structure,
  ) {
    if (node.isCard) {
      return node.card!.state == NationalFocusCardState.extinguished;
    }
    return structure.metricsOf(node.id).isExtinguished;
  }

  bool _nodeIsPending(
    NationalFocusTreeNodeRef node,
    NationalFocusTreeStructure structure,
  ) {
    if (node.isCard) {
      return node.card!.state ==
          NationalFocusCardState.pendingTodayConfirmation;
    }
    return structure.metricsOf(node.id).derivedState ==
        NationalFocusCardState.pendingTodayConfirmation;
  }

  int _groupColumns(int memberCount) => _detailed
      ? (memberCount >= 2 ? 2 : 1)
      : (memberCount >= 3 ? 3 : math.max(1, memberCount));

  double get _groupMemberWidth => _detailed ? _detailedNodeWidth : 92.0;

  double get _groupMemberHeight => _detailed
      ? _nodeHeight
      : 76.0 * MediaQuery.textScalerOf(context).scale(1);

  /// 组框高度：组头 + 按详简列数排布后的成员行总高度，与容器读同一组常量。
  double _groupHeight(String groupId, NationalFocusTreeStructure structure) {
    final members = structure.membersOf(groupId);
    final frame = nationalFocusGroupFrameHeight(context, compact: !_detailed);
    if (members.isEmpty) return frame;
    final cols = _groupColumns(members.length);
    final rows = (members.length + cols - 1) ~/ cols;
    return frame +
        rows * _groupMemberHeight +
        (rows - 1) * nationalFocusGroupMemberGap;
  }

  double get _treeNodeWidth => _detailed ? _detailedNodeWidth : 148;

  /// 详细视图的初始可读下限：以默认字号 0.85× 的可读性为基准，按当前
  /// 文本缩放换算为等价画布比例（2.0× 字号时为 0.425×，卡片字号仍相当于
  /// 默认字号的 0.85×）。字号不大于默认值时不做额外放大。
  double get _detailedMinimumFitScale {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return 0.85 / math.max(1.0, textScale);
  }

  /// 简洁视图的初始可读下限：简洁节点更小（名称 titleSmall／bodySmall），
  /// 全览拟合在宽森林下会缩成不可读的缩略图，这里同样按文本缩放换算。
  double get _compactMinimumFitScale {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return 0.8 / math.max(1.0, textScale);
  }

  double get _branchGap => 36;

  /// 节点高度：详细视图固定单行标题 + 单行胶囊 + 最多三行规则。
  ///
  /// 1x 恒为 128dp；2x 为 204dp，既放得下最坏组合，又把底部留白压在紧凑范围内。
  double get _nodeHeight {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return _detailed ? _detailedNodeHeightFor(scale) : 100.0 * scale;
  }

  double _groupFrameWidthFor(
    String groupId,
    NationalFocusTreeStructure structure,
  ) {
    final members = structure.membersOf(groupId);
    final cols = _groupColumns(members.length);
    final pad = _detailed
        ? nationalFocusGroupPadding
        : nationalFocusGroupCompactPadding;
    final raw =
        cols * _groupMemberWidth +
        math.max(0, cols - 1) * nationalFocusGroupMemberGap +
        pad * 2 +
        4;
    return math.max(raw, _detailed ? 256.0 : 172.0);
  }

  /// 分支里是否有任何点亮/待确认的卡片：决定能否放进熄灭父节点下。
  bool _branchContainsActiveCard(
    NationalFocusTreeNodeRef node,
    NationalFocusTreeStructure structure,
  ) =>
      structure
          .branchCardsOf(node.isCard ? node.id : '')
          .any((card) => card.state != NationalFocusCardState.extinguished) ||
      (structure
              .membersOf(node.id)
              .any(
                (card) => card.state != NationalFocusCardState.extinguished,
              ) &&
          !node.isCard);

  /// 分支里是否有任何已点亮的卡片：决定能否放进待确认父节点下。
  bool _branchContainsLitCard(
    NationalFocusTreeNodeRef node,
    NationalFocusTreeStructure structure,
  ) =>
      structure
          .branchCardsOf(node.isCard ? node.id : '')
          .any((card) => card.state == NationalFocusCardState.lit) ||
      (structure
              .membersOf(node.id)
              .any((card) => card.state == NationalFocusCardState.lit) &&
          !node.isCard);
}

/// 一次渲染用的树快照：卡片流与组流合并后的结果。
class _NationalFocusTreeSnapshot {
  _NationalFocusTreeSnapshot({
    required this.cards,
    required this.groups,
    required this.structure,
  });

  final List<NationalFocusCard> cards;
  final List<NationalFocusGroup> groups;
  final NationalFocusTreeStructure structure;
}

/// 组操作弹层：派生指标摘要 + 编辑 / 管理成员入口 / 解散 / 整支移库。
class _GroupActionsSheet extends StatelessWidget {
  const _GroupActionsSheet({
    required this.group,
    required this.metrics,
    required this.memberCount,
    required this.busy,
    required this.onEdit,
    required this.onManageMembers,
    required this.onDisband,
    required this.onMoveBranchToLibrary,
  });

  final NationalFocusGroup group;
  final NationalFocusGroupDerivedMetrics metrics;
  final int memberCount;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onManageMembers;
  final VoidCallback onDisband;
  final VoidCallback onMoveBranchToLibrary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              NationalFocusGroupHeaderIcon(iconKey: group.iconKey),
              const SizedBox(width: PactaSpacing.sm),
              Expanded(
                child: Text(
                  group.name,
                  style: theme.textTheme.headlineSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: PactaSpacing.md),
          NationalFocusGroupMetricPills(metrics: metrics, showPending: true),
          const SizedBox(height: PactaSpacing.md),
          _GroupSheetAction(
            key: const ValueKey('national-focus-group-edit-action'),
            icon: Icons.edit_outlined,
            title: '编辑国策组',
            enabled: !busy,
            onTap: onEdit,
          ),
          _GroupSheetAction(
            key: const ValueKey('national-focus-group-manage-members-action'),
            icon: Icons.group_outlined,
            title: '管理成员',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PactaStatusBadge(
                  label: '$memberCount 名成员',
                  tone: PactaStatusBadgeTone.neutral,
                ),
                const SizedBox(width: PactaSpacing.xs),
                Icon(
                  Icons.chevron_right,
                  size: PactaIconSizes.compact,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
            enabled: !busy,
            onTap: onManageMembers,
          ),
          _GroupSheetAction(
            key: const ValueKey('national-focus-group-disband-action'),
            icon: Icons.delete_outline,
            title: '解散国策组',
            enabled: !busy,
            destructive: true,
            onTap: onDisband,
          ),
          _GroupSheetAction(
            key: const ValueKey('national-focus-group-move-branch-action'),
            icon: LucideIcons.archive,
            title: '整支移入卡片库',
            enabled: !busy,
            onTap: onMoveBranchToLibrary,
          ),
        ],
      ),
    );
  }
}

class _GroupSheetAction extends StatelessWidget {
  const _GroupSheetAction({
    super.key,
    required this.icon,
    required this.title,
    required this.enabled,
    required this.onTap,
    this.trailing,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;
  final bool enabled;
  final VoidCallback onTap;

  /// 破坏性操作：图标与标题同时取 [ColorScheme.error]。
  ///
  /// 非破坏性项显式给 [ColorScheme.onSurfaceVariant]，避免深色模式下依赖
  /// 隐式主题回退或外包字形导致对比度异常。
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final iconColor = destructive && enabled
        ? colors.error
        : (enabled ? colors.onSurfaceVariant : null);
    final titleColor = destructive && enabled ? colors.error : null;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: PactaIconSizes.md, color: iconColor),
      title: Text(
        title,
        style: titleColor == null ? null : TextStyle(color: titleColor),
      ),
      trailing: trailing,
      enabled: enabled,
      onTap: enabled ? onTap : null,
    );
  }
}

enum _NodeAction {
  light,
  details,
  addChild,
  relocate,
  extinguish,
  library,
  upgradeToGroup,
  leaveGroup,
  openGroup,
}

class _TreePageHeader extends StatelessWidget {
  const _TreePageHeader({
    required this.detailed,
    required this.onViewSelected,
    required this.pendingCount,
    required this.confirming,
    required this.onConfirm,
    required this.onLibrary,
    required this.onOpenFailureRecords,
    required this.onOpenAiAnalysis,
    required this.checkpointSummary,
    this.onCreateCard,
    this.onCreateGroup,
  });
  final bool detailed;
  final ValueChanged<bool>? onViewSelected;
  final int pendingCount;
  final bool confirming;
  final VoidCallback? onConfirm;
  final VoidCallback? onLibrary;
  final VoidCallback onOpenFailureRecords;
  final VoidCallback? onOpenAiAnalysis;

  /// 新建卡片：卡片库编辑器是唯一真源，工具栏只做导航入口。
  final VoidCallback? onCreateCard;

  /// 新建国策组；放置模式下关闭（此时不接受结构改动）。
  final VoidCallback? onCreateGroup;

  /// 每日结算摘要：与工具栏同排，超长时整段折到工具栏下方并齐左。
  final String checkpointSummary;

  @override
  Widget build(BuildContext context) {
    final gutter = PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        gutter,
        PactaSpacing.lg,
        gutter,
        PactaSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PactaPageHeader(
            title: '国策树',
            trailing: TextButton.icon(
              onPressed: pendingCount == 0 || confirming ? null : onConfirm,
              icon: const Icon(Icons.done_all, size: PactaIconSizes.sm),
              label: Text('全部确认（$pendingCount）'),
            ),
          ),
          // 工具栏与「每日结算」同排：收紧动作按钮间距让常规手机宽度下
          // 全组入口和结算时间落在同一行，超长跨时区说明或大字号才齐左折行。
          LayoutBuilder(
            builder: (context, constraints) {
              final compactSummary =
                  constraints.maxWidth < 344 &&
                      checkpointSummary.startsWith('每日结算：') &&
                      !checkpointSummary.contains('（')
                  ? '结算 ${checkpointSummary.substring('每日结算：'.length)}'
                  : checkpointSummary;
              return Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: PactaSpacing.xs,
                runSpacing: PactaSpacing.xs,
                children: [
                  Wrap(
                    spacing: 0,
                    runSpacing: PactaSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PactaPopupMenuButton<bool>(
                        enabled: onViewSelected != null,
                        onSelected: onViewSelected,
                        label: detailed ? '详细视图' : '简洁视图',
                        // 轻 tonal 胶囊 + 尾部下拉箭头：视图切换器与同排
                        // 「卡片库」等带图标入口视觉权重对齐，窄屏下仍由
                        // Wrap 把「每日结算」摘要自然齐左折行。
                        showDropdownIcon: true,
                        items: const [
                          PactaMenuItem(value: false, label: '简洁视图'),
                          PactaMenuItem(value: true, label: '详细视图'),
                        ],
                      ),
                      // 4dp 只保最小可辨间距：工具栏与「每日结算」摘要由
                      // Wrap 共享一行，空间不足时摘要整段折到下一行并齐左。
                      const SizedBox(width: PactaSpacing.xs),
                      // 文字已由按钮自己展示，不再另挂同文 Tooltip。
                      TextButton(
                        key: const ValueKey('national-focus-library-entry'),
                        style: TextButton.styleFrom(
                          foregroundColor: colors.onSurface,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(48, 48),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: onLibrary,
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.library_books_outlined,
                              size: PactaIconSizes.sm,
                            ),
                            SizedBox(width: PactaSpacing.xs),
                            Text('卡片库'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 2),
                      // 新建入口收成一个「+」：工具栏四个动作统一用 onSurface，
                      // 把主色视觉重心留给第一行「全部确认」。
                      PactaPopupMenuButton<String>(
                        key: const ValueKey('national-focus-create-menu'),
                        enabled: onCreateCard != null || onCreateGroup != null,
                        tooltip: '新建',
                        dense: true,
                        icon: Icon(
                          Icons.add,
                          size: PactaIconSizes.md,
                          color: colors.onSurface,
                        ),
                        onSelected: (value) {
                          if (value == 'card') {
                            onCreateCard?.call();
                          } else if (value == 'group') {
                            onCreateGroup?.call();
                          }
                        },
                        items: [
                          PactaMenuItem(
                            key: const ValueKey(
                              'national-focus-create-card-option',
                            ),
                            value: 'card',
                            label: '新建卡片',
                            enabled: onCreateCard != null,
                          ),
                          PactaMenuItem(
                            key: const ValueKey(
                              'national-focus-create-group-option',
                            ),
                            value: 'group',
                            label: '新建国策组',
                            enabled: onCreateGroup != null,
                          ),
                        ],
                      ),
                      PactaPopupMenuButton<String>(
                        key: const ValueKey('national-focus-more-menu'),
                        tooltip: '更多',
                        dense: true,
                        icon: Icon(
                          Icons.more_vert,
                          size: PactaIconSizes.md,
                          color: colors.onSurface,
                        ),
                        onSelected: (value) {
                          if (value == 'ai') {
                            onOpenAiAnalysis?.call();
                          } else if (value == 'records') {
                            onOpenFailureRecords();
                          }
                        },
                        items: [
                          const PactaMenuItem(value: 'records', label: '失败记录'),
                          if (onOpenAiAnalysis != null)
                            const PactaMenuItem(value: 'ai', label: '开放能力'),
                        ],
                      ),
                    ],
                  ),
                  // 窄屏摘要被压缩成「结算 04:00」时才需要 tooltip 补全；
                  // 完整文案已可见，不再重复同文气泡。
                  if (compactSummary == checkpointSummary)
                    Text(
                      compactSummary,
                      key: const ValueKey('national-focus-checkpoint-summary'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  else
                    Tooltip(
                      message: checkpointSummary,
                      child: Text(
                        compactSummary,
                        key: const ValueKey(
                          'national-focus-checkpoint-summary',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _NodeActionsSheet extends StatelessWidget {
  const _NodeActionsSheet({
    required this.card,
    required this.ancestorBlockReason,
    required this.onAction,
    this.group,
  });
  final NationalFocusCard card;
  final NationalFocusAncestorBlockReason? ancestorBlockReason;
  final ValueChanged<_NodeAction> onAction;

  /// 卡片所属的国策组；非空时这张卡是单层原子成员。
  final NationalFocusGroup? group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final memberGroup = group;
    final isMember = memberGroup != null;
    final blockReason = card.state == NationalFocusCardState.lit
        ? null
        : ancestorBlockReason;
    Widget action(_NodeAction kind, IconData icon, String title) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        icon,
        size: PactaIconSizes.md,
        color: colors.onSurfaceVariant,
      ),
      title: Text(title),
      onTap: () => onAction(kind),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 名称与连续点亮胶囊同排：短名称时胶囊紧跟右侧，长名称自动换行。
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(card.name, style: theme.textTheme.headlineSmall),
              NationalFocusStreakTags(
                currentConsecutiveDays: card.currentConsecutiveDays,
                bestConsecutiveDays: card.bestConsecutiveDays,
              ),
            ],
          ),
          if (isMember) ...[
            const SizedBox(height: PactaSpacing.sm),
            Wrap(
              spacing: PactaSpacing.xs,
              runSpacing: PactaSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PactaStatusBadge(
                  key: const ValueKey('national-focus-member-group-chip'),
                  label: '国策组成员',
                  icon: Icons.workspaces_outline,
                  tone: PactaStatusBadgeTone.primary,
                ),
                Text(
                  '属于「${memberGroup.name}」',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Text(card.effectiveAction, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('national-focus-primary-state-action'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: blockReason == null
                      ? () => onAction(
                          card.state == NationalFocusCardState.lit
                              ? _NodeAction.extinguish
                              : _NodeAction.light,
                        )
                      : null,
                  icon: Icon(
                    card.state == NationalFocusCardState.lit
                        ? Icons.lightbulb_outline
                        : Icons.lightbulb,
                    size: PactaIconSizes.sm,
                  ),
                  label: Text(switch (blockReason) {
                    NationalFocusAncestorBlockReason.extinguished => '请先点亮父节点',
                    NationalFocusAncestorBlockReason.pendingTodayConfirmation =>
                      '请先确认父节点今日有效',
                    null => switch (card.state) {
                      NationalFocusCardState.lit => '熄灭',
                      NationalFocusCardState.pendingTodayConfirmation => '确认',
                      NationalFocusCardState.extinguished => '点亮',
                    },
                  }),
                ),
              ),
              if (card.state ==
                  NationalFocusCardState.pendingTodayConfirmation) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey(
                      'national-focus-secondary-state-action',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => onAction(_NodeAction.extinguish),
                    icon: const Icon(
                      Icons.lightbulb_outline,
                      size: PactaIconSizes.sm,
                    ),
                    label: const Text('熄灭'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          action(_NodeAction.details, Icons.article_outlined, '查看详情'),
          if (isMember) ...[
            action(_NodeAction.openGroup, Icons.workspaces_outline, '查看所属国策组'),
            action(_NodeAction.leaveGroup, Icons.logout_outlined, '移出当前国策组'),
          ] else ...[
            action(_NodeAction.addChild, Icons.add_circle_outline, '添加子节点'),
            action(
              _NodeAction.relocate,
              Icons.drive_file_move_outline,
              '调整树中位置',
            ),
            action(
              _NodeAction.upgradeToGroup,
              Icons.workspaces_outline,
              '升级为国策组',
            ),
          ],
          action(_NodeAction.library, LucideIcons.archive, '移入卡片库'),
        ],
      ),
    );
  }
}

class _NationalFocusTreeNode extends StatelessWidget {
  const _NationalFocusTreeNode({
    required this.card,
    required this.path,
    required this.detailed,
    this.compactInGroup = false,
    required this.selecting,
    required this.blocked,
    required this.onSelect,
    required this.onOpen,
  });
  final NationalFocusCard card;
  final String path;
  final bool detailed;
  final bool compactInGroup;
  final bool selecting;
  final bool blocked;
  final VoidCallback? onSelect;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final status = card.state.label;
    final onTap = selecting ? onSelect : onOpen;
    return Semantics(
      button: true,
      enabled: selecting ? !blocked : true,
      label:
          '节点 $path，${card.name}，$status'
          '${card.isTopLevel ? '，根节点' : ''}'
          '${card.activeStrengtheningLevel == null ? '，基础要求' : '，强化等级 ${card.activeStrengtheningLevel}'}'
          '${card.isInternalized ? '，已内化' : ''}'
          '${selecting
              ? blocked
                    ? '，不能选作父节点：此节点当前无效'
                    : '，选择为父节点'
              : '，打开操作'}',
      child: detailed
          ? _NationalFocusNodeCard(
              card: card,
              selecting: selecting,
              blocked: blocked,
              onTap: onTap,
            )
          // 简洁视图严格只留圆形状态图标 + 名称：没有卡片底色、外框和投影。
          : Material(
              type: MaterialType.transparency,
              child: _NationalFocusSimpleNode(
                card: card,
                compactInGroup: compactInGroup,
                onTap: onTap,
              ),
            ),
    );
  }
}

/// 简洁视图节点：圆形状态图标 + 名称，不占卡片底色、外框与投影。
class _NationalFocusSimpleNode extends StatelessWidget {
  const _NationalFocusSimpleNode({
    required this.card,
    this.compactInGroup = false,
    required this.onTap,
  });

  final NationalFocusCard card;
  final bool compactInGroup;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PactaStatusColors.of(context);
    final wellDiameter = compactInGroup
        ? PactaIconSizes.lg
        : PactaIconSizes.hero;
    final iconData = switch (card.state) {
      NationalFocusCardState.pendingTodayConfirmation => Icons.hourglass_top,
      _ => nationalFocusIconData(card.iconKey),
    };
    final iconColor = switch (card.state) {
      NationalFocusCardState.lit => status.onSuccessContainer,
      NationalFocusCardState.pendingTodayConfirmation =>
        colors.onTertiaryContainer,
      NationalFocusCardState.extinguished => colors.onSurfaceVariant,
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(_nodeCardRadius),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compactInGroup ? PactaSpacing.xs : PactaSpacing.sm,
          vertical: compactInGroup ? PactaSpacing.xxs : PactaSpacing.xs,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: wellDiameter,
              height: wellDiameter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: switch (card.state) {
                  NationalFocusCardState.lit => status.successContainer,
                  NationalFocusCardState.pendingTodayConfirmation =>
                    colors.tertiaryContainer,
                  NationalFocusCardState.extinguished =>
                    colors.surfaceContainerHighest,
                },
                border: Border.all(color: colors.outlineVariant),
              ),
              child: compactInGroup
                  ? Icon(iconData, size: PactaIconSizes.sm, color: iconColor)
                  : Icon(iconData, size: PactaIconSizes.md, color: iconColor),
            ),
            SizedBox(height: compactInGroup ? PactaSpacing.xxs : 3),
            Text(
              card.name,
              textAlign: TextAlign.center,
              style: compactInGroup
                  ? theme.textTheme.bodySmall?.copyWith(
                      fontWeight: PactaFonts.medium,
                    )
                  : theme.textTheme.titleSmall,
              maxLines: compactInGroup ? 1 : 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// 画布内节点卡片的圆角。
///
/// 比页面级 20dp 卡片（[PactaSpacing.cardRadius]）更紧凑：画布节点是密集的
/// 信息单元而不是独立卡片，16dp 让相邻节点的边界更利落。
const double _nodeCardRadius = 16;

/// 详细视图卡片宽度。
const double _detailedNodeWidth = 228;

/// 按当前文字缩放计算详细视图卡片高度：1x 为 128dp，2x 为 192dp（全树严格等高）。
double _detailedNodeHeightFor(double scale) => 64 + 64 * scale;

/// 详细视图状态图标井的直径（井内图标取 [PactaIconSizes.sm]）。
const double _statusWellSize = PactaIconSizes.lg;

/// 详细视图的节点卡片：左对齐的 M3 状态卡。
///
/// 结构固定为「图标井 + 右列（两行名称 → 紧凑胶囊行：按需连击胶囊（0/0 时
/// 不渲染）+ 常显 `LV0`–`LV5` 强化档位胶囊 + 按需「已内化」→ 1dp 柔化分隔
/// 线 → 最多三行国策规则」。抬头行按垂直居中排版：图标井对齐整列重心，短
/// 名称不会把卡片上缘顶出额外留白。顶层节点不再有「根」胶囊，根只用更粗
/// 的外框区分。没有顶部状态条，也没有右上角
/// 状态文字胶囊：状态只由左侧图标井、卡片填色与四周边框颜色区分。底色以
/// [PactaSurfaces.card] 为基底混入状态色，亮暗两种主题下都比画布
/// surfaceContainerLow 更亮，再配合等宽的 1.2–2dp 四边描边，每张卡都明显浮在
/// 画布之上，而不是陷进去。
class _NationalFocusNodeCard extends StatelessWidget {
  const _NationalFocusNodeCard({
    required this.card,
    required this.selecting,
    required this.blocked,
    required this.onTap,
  });

  final NationalFocusCard card;
  final bool selecting;
  final bool blocked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = _NationalFocusNodePalette.resolve(
      context,
      card,
      selecting: selecting,
      blocked: blocked,
    );
    // 胶囊行常显：强化档位（LV0–LV5）是每张详细卡都有的信息，连击胶囊
    // 仍只在真有记录时出现（0/0 不渲染「连续 0 天」噪声）。顶层节点不再
    // 渲染「根」胶囊：根的层次只由更粗的外圈（2dp vs 1.2dp）与外层
    // Semantics 语义标签承担。
    final showStreakTags =
        card.currentConsecutiveDays > 0 || card.bestConsecutiveDays > 0;
    return Card(
      key: ValueKey('national-focus-card-${card.id}'),
      // 画布内卡片用零外边距：节点盒子的高度是布局契约，不能被 Card 的
      // 默认 4dp 边距悄悄吃掉。
      margin: EdgeInsets.zero,
      elevation: 2,
      shadowColor: colors.shadow.withValues(alpha: palette.shadowAlpha),
      surfaceTintColor: Colors.transparent,
      color: palette.fill,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_nodeCardRadius),
        side: BorderSide(color: palette.border, width: palette.borderWidth),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  // 抬头行按中线对齐：短名称时图标井不再把文字顶到卡片上缘，
                  // 图标井与「标题 + 胶囊」列的重心一致。
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _NationalFocusNodeIconWell(palette: palette),
                    const SizedBox(width: PactaSpacing.sm),
                    // 名称与胶囊共用图标井右侧这一列：胶囊紧接标题正下方，
                    // 短标题不会再在图标井右侧留下一整条横向空缺。
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            card.name,
                            textAlign: TextAlign.start,
                            style: theme.textTheme.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: PactaSpacing.xxs),
                          // 胶囊固定单行：右列 164dp 内放下时原样展示，最坏
                          // 组合或大字号由 FittedBox 等比缩进单行，不再把卡高撑爆。
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (showStreakTags) ...[
                                  NationalFocusStreakTags(
                                    currentConsecutiveDays:
                                        card.currentConsecutiveDays,
                                    bestConsecutiveDays:
                                        card.bestConsecutiveDays,
                                    compact: true,
                                  ),
                                  const SizedBox(width: PactaSpacing.xs),
                                ],
                                _NationalFocusLevelBadge(
                                  level: card.activeStrengtheningLevel,
                                ),
                                if (card.isInternalized) ...[
                                  const SizedBox(width: PactaSpacing.xs),
                                  _NationalFocusNodeBadge(
                                    icon: Icons.verified_outlined,
                                    label: '已内化',
                                    background: colors.secondaryContainer,
                                    foreground: colors.onSecondaryContainer,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // 头部与正文之间的柔化分隔：1dp outlineVariant 降到 28% 不
                // 透明度，只交代「状态摘要 / 规则正文」的结构分层。
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: DecoratedBox(
                    key: const ValueKey('national-focus-node-rule-divider'),
                    decoration: BoxDecoration(
                      color: colors.outlineVariant.withValues(alpha: 0.28),
                    ),
                    child: const SizedBox(height: 1, width: double.infinity),
                  ),
                ),
                // 最多三行规则：占满卡片内部整宽，不被右列标题宽度挤压。
                // 规则用次级前景色，名称与规则之间才有清楚的层次。
                Text(
                  card.effectiveAction,
                  textAlign: TextAlign.start,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 状态图标井：圆底 + 状态色图标，是每张详细卡片的第一眼锚点。
class _NationalFocusNodeIconWell extends StatelessWidget {
  const _NationalFocusNodeIconWell({required this.palette});

  final _NationalFocusNodePalette palette;

  @override
  Widget build(BuildContext context) => Container(
    width: _statusWellSize,
    height: _statusWellSize,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: palette.iconBackground,
    ),
    child: Icon(
      palette.statusIcon,
      size: PactaIconSizes.sm,
      color: palette.iconForeground,
    ),
  );
}

/// 详细视图的强化档位胶囊：每张详细卡常显的 `LV0`–`LV5` 紧凑文字微标。
///
/// 只放纯文字，不塞图标：右列只有约 164dp，`180d + 180d + 已内化` 同时
/// 在场时再多一枚图标就会把三枚胶囊挤成四行。未强化显示 `LV0`（中性底），
/// 强化 1–5 级显示 `LV1`–`LV5`（主色底），与连击胶囊同一套内边距、行高和
/// 字重，并排时高度与字重天然对齐。
class _NationalFocusLevelBadge extends StatelessWidget {
  const _NationalFocusLevelBadge({required this.level});

  /// 当前生效的强化等级；`null` 表示只用基础要求。
  final int? level;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strengthened = level != null;
    final foreground = strengthened
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    return Tooltip(
      message: strengthened ? '强化等级 $level' : '基础要求',
      child: DecoratedBox(
        key: const ValueKey('national-focus-node-level-badge'),
        decoration: BoxDecoration(
          color: strengthened
              ? colors.primaryContainer
              : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          // 与连击胶囊、已内化胶囊同一套内边距与行高。
          padding: const EdgeInsets.fromLTRB(5, 1, 6, 1),
          child: Text(
            strengthened ? 'LV$level' : 'LV0',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: theme.textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: PactaFonts.semibold,
              height: 1.25,
            ),
          ),
        ),
      ),
    );
  }
}

/// 详细视图的紧凑微标：节点名称正下方的「已内化」胶囊。
///
/// 状态不用文字微标表达，只由左侧图标井、卡片填色与四周边框承担；这里只
/// 保留内化达标这一条不在状态语义里的信息。
class _NationalFocusNodeBadge extends StatelessWidget {
  const _NationalFocusNodeBadge({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        // 与头部紧凑连续天数胶囊同一套内边距、图标缝隙与行高：三枚胶囊
        // 并排时高度、起点和字重都对齐，不会一枚像按钮、一枚像脚注。
        padding: const EdgeInsets.fromLTRB(5, 1, 6, 1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: PactaIconSizes.micro, color: foreground),
            const SizedBox(width: 2),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.fade,
              style: theme.textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: PactaFonts.semibold,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 详细视图卡片的配色语义：底、四边等宽的边、图标井用色与阴影强度。
///
/// 没有状态条与状态微标字段：状态色只经 [fill]、[border] 与图标井表达。
@immutable
class _NationalFocusNodePalette {
  const _NationalFocusNodePalette({
    required this.fill,
    required this.border,
    required this.borderWidth,
    required this.iconBackground,
    required this.iconForeground,
    required this.statusIcon,
    required this.shadowAlpha,
  });

  final Color fill;
  final Color border;
  final double borderWidth;
  final Color iconBackground;
  final Color iconForeground;
  final IconData statusIcon;
  final double shadowAlpha;

  /// 底色规则：状态容器色按比例混进 [PactaSurfaces.card]。
  ///
  /// 不再混进 ColorScheme.surfaceContainerLowest：暗色下它比画布
  /// surfaceContainerLow（#1B1D23）更暗，卡片会「陷进」画布；亮色下它又与
  /// 画布几乎同色。以卡片提升基底（亮 #FFFFFF / 暗 #1C2129）为底混状态色，
  /// 暗色卡片亮度约为画布的 1.35–1.5 倍，亮色卡片亮度不低于画布，正文对
  /// 卡片底色始终保持在 8:1 以上。
  static _NationalFocusNodePalette resolve(
    BuildContext context,
    NationalFocusCard card, {
    required bool selecting,
    required bool blocked,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    // 卡片提升基底取 PactaSurfaces.card；裸 ThemeData（部分隔离用例）没有该
    // 扩展时按亮度回落到同一套语义表面，绝不回落到 surfaceContainerLowest。
    final surfaces =
        theme.extension<PactaSurfaces>() ??
        (dark ? PactaSurfaces.dark : PactaSurfaces.light);
    final status = PactaStatusColors.of(context);
    Color lift(Color tint, double amount) =>
        Color.alphaBlend(tint.withValues(alpha: amount), surfaces.card);
    _NationalFocusNodePalette build({
      required Color fill,
      required Color border,
      required Color well,
      required Color wellForeground,
      double width = 1.2,
    }) => _NationalFocusNodePalette(
      fill: fill,
      border: border,
      // 根节点用更粗的外框：在画布上一眼就能认出树根，而不是普通子节点。
      // 四条边同宽，卡片不再有顶部状态条那种单边强调。
      borderWidth: card.isTopLevel ? math.max(width, 2) : width,
      iconBackground: well,
      iconForeground: wellForeground,
      statusIcon: switch (card.state) {
        NationalFocusCardState.pendingTodayConfirmation => Icons.hourglass_top,
        _ => nationalFocusIconData(card.iconKey),
      },
      shadowAlpha: dark ? 0.34 : 0.18,
    );
    if (selecting && !blocked) {
      // 放置中且可选：主色底 + 主色描边，1.5dp 等宽四边。
      return build(
        fill: lift(colors.primaryContainer, dark ? 0.7 : 0.3),
        border: colors.primary,
        well: colors.primaryContainer,
        wellForeground: colors.onPrimaryContainer,
        width: 1.5,
      );
    }
    if (selecting) {
      // 放置中但当前不可选：中性表面 + 灰边，跟可选的蓝卡一眼分开。
      return build(
        fill: lift(colors.surfaceContainerHighest, dark ? 0.7 : 0.5),
        border: colors.outlineVariant,
        well: colors.surfaceContainerHighest,
        wellForeground: colors.onSurfaceVariant,
      );
    }
    return switch (card.state) {
      // 点亮：翠绿容器色混进提亮基底，绿色描边圈住四条等宽的边。
      NationalFocusCardState.lit => build(
        fill: lift(status.successContainer, dark ? 0.7 : 0.35),
        border: Color.lerp(
          status.successContainer,
          status.onSuccessContainer,
          dark ? 0.45 : 0.4,
        )!,
        well: status.successContainer,
        wellForeground: status.onSuccessContainer,
      ),
      // 待确认：暖琥珀容器色 + tertiary 描边，和点亮态完全不同色相。
      NationalFocusCardState.pendingTodayConfirmation => build(
        fill: lift(colors.tertiaryContainer, dark ? 0.7 : 0.4),
        border: colors.tertiary,
        well: colors.tertiaryContainer,
        wellForeground: colors.onTertiaryContainer,
      ),
      // 熄灭：清晰高于画布的中性表面 + 鲜明中性描边，绝不回到更暗的
      // surfaceContainerLowest。
      NationalFocusCardState.extinguished => build(
        fill: dark ? lift(colors.surfaceContainerHighest, 0.85) : surfaces.card,
        border: colors.outline,
        well: colors.surfaceContainerHighest,
        wellForeground: colors.onSurfaceVariant,
      ),
    };
  }
}

enum _ExceptionConfirmationAction { confirm, extinguish, close }

class _ExceptionConfirmationDialog extends StatelessWidget {
  const _ExceptionConfirmationDialog({
    required this.card,
    required this.remaining,
  });

  final NationalFocusCard card;
  final int remaining;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(card.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('确认今日继续有效？', style: theme.textTheme.bodyLarge),
          const SizedBox(height: 4),
          Text(
            remaining > 1 ? '还有 $remaining 个例外节点待逐项确认' : '这是最后一个例外节点',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Text('国策规则', style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          Text(card.effectiveAction),
          if (card.exceptionNotes != null) ...[
            const SizedBox(height: 12),
            Text('例外与判例', style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(card.exceptionNotes!),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.of(context)
                  .pop(_ExceptionConfirmationAction.extinguish),
          child: const Text('熄灭'),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(_ExceptionConfirmationAction.close),
          child: const Text('关闭'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context).pop(_ExceptionConfirmationAction.confirm),
          child: const Text('确认'),
        ),
      ],
    );
  }
}

class _ExtinguishReasonDialog extends StatefulWidget {
  const _ExtinguishReasonDialog({
    required this.card,
    required this.descendantCount,
  });

  final NationalFocusCard card;
  final int descendantCount;

  @override
  State<_ExtinguishReasonDialog> createState() =>
      _ExtinguishReasonDialogState();
}

class _ExtinguishReasonDialogState extends State<_ExtinguishReasonDialog> {
  String _reason = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('熄灭这个节点？'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('「${widget.card.name}」会在下一检查点结算；此前重新点亮可保留当前连续记录。'),
        if (widget.card.exceptionNotes != null) ...[
          const SizedBox(height: 12),
          Text('例外与判例', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          Text(widget.card.exceptionNotes!),
        ],
        if (widget.descendantCount > 0) ...[
          const SizedBox(height: 8),
          Text('此操作也会熄灭 ${widget.descendantCount} 个后代。父节点恢复后，后代仍需逐个点亮。'),
        ],
        const SizedBox(height: 16),
        TextField(
          autofocus: true,
          maxLength: 300,
          minLines: 1,
          maxLines: 3,
          onChanged: (value) => _reason = value,
          decoration: const InputDecoration(
            labelText: '失败原因（可选）',
            hintText: '可以留空，之后再补充说明',
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(''),
        child: const Text('暂不填写'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(_reason),
        child: const Text('保存原因并熄灭'),
      ),
    ],
  );
}

class _TopLevelPosition extends StatelessWidget {
  const _TopLevelPosition({required this.isSelecting, required this.onTap});

  final bool isSelecting;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: isSelecting
          ? colors.tertiaryContainer
          : colors.surfaceContainerLow,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                Icons.vertical_align_top,
                size: PactaIconSizes.md,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '顶层位置',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isSelecting ? '放置当前卡片到这里' : '只确定树结构；顶层位置本身没有状态。',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (isSelecting)
                const Icon(
                  Icons.chevron_right,
                  size: PactaIconSizes.compact,
                  semanticLabel: '放到顶层',
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlacementBanner extends StatelessWidget {
  const _PlacementBanner({required this.card, required this.onCancel});

  final NationalFocusCard card;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.primaryContainer,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Icon(
            Icons.touch_app_outlined,
            size: PactaIconSizes.md,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '为「${card.name}」选择位置：点顶层或一个节点。',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          IconButton(
            tooltip: '取消选择位置',
            onPressed: onCancel,
            icon: const Icon(Icons.close, size: PactaIconSizes.md),
          ),
        ],
      ),
    ),
  );
}

Set<String> _descendantsOf(
  String? cardId,
  Map<String, List<NationalFocusCard>> childrenByParent,
) {
  if (cardId == null) return {};
  final result = <String>{};
  final pending = [...?childrenByParent[cardId]?.map((card) => card.id)];
  while (pending.isNotEmpty) {
    final next = pending.removeLast();
    if (!result.add(next)) continue;
    pending.addAll(childrenByParent[next]?.map((card) => card.id) ?? const []);
  }
  return result;
}
