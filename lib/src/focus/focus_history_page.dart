import 'dart:async';

import 'package:flutter/material.dart' hide FocusNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../tasks/task_models.dart';
import '../theme/pacta_theme.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import '../ui/pacta_horizontal_pager.dart';
import 'focus_chain_history.dart';
import 'focus_flow_helpers.dart';
import 'focus_history_timeline.dart';
import 'focus_models.dart';
import 'focus_repository.dart';

/// 专注历史：按链切换的纵向链式时间轴。
///
/// 顶部三段切换（精锐链 / 普通链 / 预约链），下方把已结算记录回放成递进的
/// 连胜段。每段按「倒链」展示：最新在最上，最上方是该段的收尾断链（如果有），
/// 其后按 #N -> #1 倒序排列；段头写清连续长度，段内用纵向连接线与圆形序号
/// 徽章串联，断链卡明确下一段重新从 #1 起算。
/// 现行单设备时钟待核对只挂轻量徽标，不占序号也不断链。
class FocusHistoryPage extends ConsumerStatefulWidget {
  const FocusHistoryPage({super.key});

  @override
  ConsumerState<FocusHistoryPage> createState() => _FocusHistoryPageState();
}

class _FocusHistoryData {
  const _FocusHistoryData({
    required this.nodes,
    required this.appointments,
    required this.nodesFailed,
    required this.appointmentsFailed,
  });

  final List<FocusNode> nodes;
  final List<AppointmentPreparation> appointments;

  /// 节点备注与预约记录各自读取失败：失败只降级对应信息，不隐藏已有记录。
  final bool nodesFailed;
  final bool appointmentsFailed;
}

class _FocusHistoryPageState extends ConsumerState<FocusHistoryPage> {
  static const _pageTransition = Duration(milliseconds: 240);

  /// 用户显式选中的链；为空时按「第一条有记录的链」做默认选择。
  FocusChainType? _chain;

  /// 首次数据就绪时锁定的落点：之后流刷新不再重新计算默认链，
  /// 用户主动滑动或点选后由 [_chain] 接管。
  FocusChainType? _initialChain;
  PageController? _pageController;
  FocusChainType? _animatingToChain;
  bool _animatingChain = false;
  FocusRepository? _dataRepository;
  String? _dataSignature;
  late Future<_FocusHistoryData> _dataFuture;
  String? _displayTimeZoneId;

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  Future<void> _refreshDisplayTimeZone() async {
    final zoneId = await readAccountDisplayTimeZone(ref);
    if (!mounted || zoneId == _displayTimeZoneId) return;
    setState(() => _displayTimeZoneId = zoneId);
  }

  Future<_FocusHistoryData> _readData(FocusRepository repository) async {
    List<FocusNode> nodes = const <FocusNode>[];
    var nodesFailed = false;
    try {
      nodes = await repository.getNodes();
    } catch (_) {
      nodesFailed = true;
    }
    List<AppointmentPreparation> appointments =
        const <AppointmentPreparation>[];
    var appointmentsFailed = false;
    try {
      appointments = await repository.getAppointments();
    } catch (_) {
      appointmentsFailed = true;
    }
    return _FocusHistoryData(
      nodes: nodes,
      appointments: appointments,
      nodesFailed: nodesFailed,
      appointmentsFailed: appointmentsFailed,
    );
  }

  /// 专注记录变化（新结算、改正失败原因）时，节点备注与预约记录一起刷新；
  /// 只有签名变化才重新读，避免每帧重复查询。
  void _syncForSessions(
    FocusRepository repository,
    List<FocusSession> sessions,
  ) {
    final signature = [
      for (final session in sessions)
        '${session.id}:${session.status.storageValue}:'
            '${session.reviewDisposition.storageValue}:'
            '${session.failureReason}',
    ].join('|');
    if (identical(_dataRepository, repository) && _dataSignature == signature) {
      return;
    }
    _dataRepository = repository;
    _dataSignature = signature;
    _dataFuture = _readData(repository);
    unawaited(_refreshDisplayTimeZone());
  }

  void _reload(FocusRepository repository) {
    if (!mounted) return;
    setState(() {
      _dataFuture = _readData(repository);
    });
  }

  /// 默认落在第一条有记录的链：精锐链没有记录时不必先看到空态再手动切换。
  FocusChainType _defaultChain(FocusChainHistory history) {
    for (final chain in FocusChainType.values) {
      if (history.timelineFor(chain).isNotEmpty) return chain;
    }
    return FocusChainType.elite;
  }

  /// 首次拿到完整数据时锁定落点，并让 PageController 以该页为初始页。
  ///
  /// 不先渲染精锐链再 `jumpToPage`：默认链在第一次 build 就参与
  /// `initialPage` 计算，首帧直接落在有记录的那一链上。
  FocusChainType _resolveChain(FocusChainHistory history) {
    final chosen = _chain ?? _initialChain;
    if (chosen != null) return chosen;
    return _initialChain = _defaultChain(history);
  }

  void _selectChain(FocusChainType chain) {
    final index = FocusChainType.values.indexOf(chain);
    if (index < 0) return;
    if (_chain != chain) setState(() => _chain = chain);
    final controller = _pageController;
    if (controller == null || !controller.hasClients) return;
    _animatingToChain = chain;
    _animatingChain = true;
    unawaited(
      controller
          .animateToPage(
            index,
            duration: _pageTransition,
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            if (_animatingToChain != chain) return;
            _animatingToChain = null;
            _animatingChain = false;
          }),
    );
  }

  void _onChainPageChanged(int index) {
    // 程序化切页跨两页时会经过中间链；中途页不能覆写用户的选择。
    if (_animatingChain) return;
    final chain = FocusChainType.values[index];
    if (_chain == chain) return;
    setState(() => _chain = chain);
  }

  /// 滚轮/快捷键的一步换链：按链序钳位，两端不循环。
  void _stepChain(FocusChainType fallback, int step) {
    final active = _animatingChain && _animatingToChain != null
        ? _animatingToChain!
        : (_chain ?? fallback);
    final int current = FocusChainType.values.indexOf(active);
    if (current < 0) return;
    final int next = (current + step).clamp(
      0,
      FocusChainType.values.length - 1,
    );
    if (next == current) return;
    _selectChain(FocusChainType.values[next]);
  }

  Widget _chainSwitch(BuildContext context, FocusChainType chain) {
    final gutter = PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        gutter,
        PactaSpacing.topBarContentGap,
        gutter,
        PactaSpacing.xs,
      ),
      child: Align(
        alignment: Alignment.center,
        child: FittedBox(
          // 「字比框大」的根因是 compact 密度 + 8dp 内边距把中文标签顶到边框。
          // 改成标准密度与对称的 12/4 内边距，48dp 最小高度让文字稳稳包在
          // 胶囊中线；360dp 窄屏或 2 倍字号时由 FittedBox 整体等比收缩，
          // 不溢出也不截断。
          fit: BoxFit.scaleDown,
          child: SegmentedButton<FocusChainType>(
            key: const ValueKey('focus-history-chain-switch'),
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              minimumSize: const Size(0, 48),
              visualDensity: VisualDensity.standard,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(
                horizontal: PactaSpacing.md,
                vertical: PactaSpacing.xs,
              ),
            ),
            segments: [
              for (final chain in FocusChainType.values)
                ButtonSegment<FocusChainType>(
                  value: chain,
                  label: Text(chain.label),
                ),
            ],
            selected: {chain},
            onSelectionChanged: (selection) => _selectChain(selection.single),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(focusRepositoryProvider);
    final taskRepository = ref.watch(taskRepositoryProvider);
    return Scaffold(
      appBar: AppBar(
        leading: const PactaBackButton(),
        title: const Text('专注历史'),
      ),
      body: StreamBuilder<List<Goal>>(
        stream: taskRepository.watchGoals(includeDeleted: true),
        builder: (context, goalsSnapshot) {
          if (goalsSnapshot.hasError) {
            return const Center(child: Text('暂时无法读取任务名称。'));
          }
          if (!goalsSnapshot.hasData) {
            return const PactaPageLoadingIndicator();
          }
          final taskTitles = <String, String>{
            for (final goal in goalsSnapshot.data!)
              for (final task in goal.tasks) task.id: taskDisplayTitle(task),
          };
          return StreamBuilder<List<FocusSession>>(
            stream: repository.watchSessions(),
            builder: (context, sessionsSnapshot) {
              if (sessionsSnapshot.hasError) {
                return const Center(child: Text('暂时无法读取专注历史。'));
              }
              if (!sessionsSnapshot.hasData) {
                return const PactaPageLoadingIndicator();
              }
              final sessions = [
                for (final session in sessionsSnapshot.data!)
                  if (!session.isUnfinished) session,
              ];
              _syncForSessions(repository, sessions);
              return FutureBuilder<_FocusHistoryData>(
                future: _dataFuture,
                builder: (context, dataSnapshot) {
                  if (dataSnapshot.hasError) {
                    return const Center(child: Text('暂时无法读取专注历史。'));
                  }
                  final data = dataSnapshot.data;
                  if (data == null) {
                    return const PactaPageLoadingIndicator();
                  }
                  final history = buildFocusChainHistory(
                    sessions: sessions,
                    appointments: data.appointments,
                  );
                  final chain = _resolveChain(history);
                  final pageController = _pageController ??= PageController(
                    initialPage: FocusChainType.values.indexOf(chain),
                  );
                  // 分页作用域铺满整窗：宽屏左右留白也能横拖、滚轮与快捷键换链；
                  // 正文仍收在 800dp 阅读线内居中，桌面宽屏不会拉成通栏。
                  return PactaHorizontalPagerScope(
                    pageCount: FocusChainType.values.length,
                    currentPage: FocusChainType.values.indexOf(
                      _animatingChain && _animatingToChain != null
                          ? _animatingToChain!
                          : chain,
                    ),
                    onStepPage: (step) => _stepChain(chain, step),
                    child: Column(
                      children: [
                        Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 800),
                            child: _chainSwitch(context, chain),
                          ),
                        ),
                        Expanded(
                          child: ScrollConfiguration(
                            // 桌面按住鼠标横拖也能换链；触控板与触控笔同权。
                            behavior: const PactaScrollBehavior(),
                            child: PageView.builder(
                              key: const ValueKey('focus-history-pager'),
                              controller: pageController,
                              // 吸附改由 PactaPageScrollPhysics 承担：
                              // 宽屏慢拖不再被半屏门槛挡回去。
                              pageSnapping: false,
                              physics: const PactaPageScrollPhysics(),
                              itemCount: FocusChainType.values.length,
                              onPageChanged: _onChainPageChanged,
                              itemBuilder: (context, index) {
                                final pageChain = FocusChainType.values[index];
                                return PactaPagerWheelCatcher(
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 800,
                                      ),
                                      child: FocusHistoryTimeline(
                                        // 每链独立保存滚动位置，来回滑动不串位。
                                        key: PageStorageKey<String>(
                                          'focus-history-page-'
                                          '${pageChain.name}',
                                        ),
                                        repository: repository,
                                        chain: pageChain,
                                        timeline: history.timelineFor(
                                          pageChain,
                                        ),
                                        nodes: data.nodes,
                                        taskTitles: taskTitles,
                                        displayTimeZoneId: _displayTimeZoneId,
                                        dataNotice: _dataNotice(data),
                                        onNodeNoteUpdated: () =>
                                            _reload(repository),
                                        onSessionUpdated: () =>
                                            _reload(repository),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  String? _dataNotice(_FocusHistoryData data) {
    if (data.nodesFailed) return '节点备注暂时不可用，专注记录仍可查看。';
    if (data.appointmentsFailed) return '预约记录暂时不可用，专注记录仍可查看。';
    return null;
  }
}
