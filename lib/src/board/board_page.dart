import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../focus/focus_clock_review_page.dart';
import '../focus/focus_models.dart';
import '../focus/focus_repository.dart';
import '../national_focus/national_focus_models.dart';
import '../national_focus/national_focus_repository.dart';
import '../national_focus/national_focus_tree_page.dart';
import '../profile/profile_repository.dart';
import '../schedules/schedule_repository.dart';
import '../tasks/task_models.dart';
import '../tasks/task_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../time/account_time_zone.dart';
import '../ui/pacta_hold_action_reorder.dart';
import '../ui/pacta_page_header.dart';
import 'board_calendar_controller.dart';
import 'board_pinned_goal_actions.dart';
import 'focus_national_calendar_card.dart';

class _FocusClockReviewPrompt extends StatelessWidget {
  const _FocusClockReviewPrompt({
    required this.repository,
    this.displayTimeZoneId,
  });

  final FocusRepository repository;
  final String? displayTimeZoneId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<FocusClockReviewCase>>(
      stream: repository.watchClockReviewCases(),
      builder: (context, snapshot) {
        final cases = snapshot.data ?? const <FocusClockReviewCase>[];
        if (cases.isEmpty) return const SizedBox.shrink();
        final deferredCount = cases.where((item) => item.isDeferred).length;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            color: Theme.of(context).colorScheme.tertiaryContainer,
            child: ListTile(
              leading: const Icon(
                Icons.schedule_outlined,
                size: PactaIconSizes.md,
              ),
              title: Text('${cases.length} 段专注时间待核对'),
              subtitle: Text(
                deferredCount == 0
                    ? '时钟变化后的区间保留待核对，不会直接判为失败。'
                    : '$deferredCount 段已暂缓；可靠时间仍可继续使用。',
              ),
              trailing: const Icon(
                Icons.chevron_right,
                size: PactaIconSizes.compact,
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FocusClockReviewPage(
                    repository: repository,
                    displayTimeZoneId: displayTimeZoneId,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Ticket 11：看板对未回顾失败记录的提示入口。
///
/// 提示只负责把用户带到国策树里的失败记录页（10 号已有的入口），
/// 标记回顾不会介入专注、预约或结算。
class _FailureReviewPrompt extends StatelessWidget {
  const _FailureReviewPrompt({
    required this.repository,
    required this.displayTimeZoneId,
    required this.checkpointTimeZoneId,
  });

  final NationalFocusRepository repository;
  final String displayTimeZoneId;
  final String checkpointTimeZoneId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<NationalFocusFailure>>(
      stream: repository.watchFailures(),
      builder: (context, snapshot) {
        final pendingBatches = <String>{
          for (final failure in snapshot.data ?? const <NationalFocusFailure>[])
            if (failure.needsReflection) failure.batchId,
        };
        if (pendingBatches.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            color: Theme.of(context).colorScheme.tertiaryContainer,
            child: ListTile(
              key: const ValueKey('board-failure-review-hint'),
              leading: const Icon(
                Icons.history_toggle_off,
                size: PactaIconSizes.md,
              ),
              title: Text('${pendingBatches.length} 组国策失败待回顾'),
              subtitle: const Text('稍后再看也可以；回顾只做标记，不改动当时的失败结果。'),
              trailing: const Icon(
                Icons.chevron_right,
                size: PactaIconSizes.compact,
              ),
              // 直达 10 号已有的失败记录页，而不是只切换主导航；
              // 完整回顾仍在那一页里进入冻结树二级页。
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NationalFocusFailureHistoryPage(
                    repository: repository,
                    displayTimeZoneId: displayTimeZoneId,
                    accountCheckpointTimeZoneId: checkpointTimeZoneId,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class BoardPage extends ConsumerStatefulWidget {
  const BoardPage({
    super.key,
    required this.onOpenNationalFocus,
    required this.onOpenPlan,
    this.onOpenPlanDay,
    this.embedded = false,
    this.bottomPadding = 28,
  });

  final VoidCallback onOpenNationalFocus;
  final VoidCallback onOpenPlan;

  /// 「有效专注 / 当日安排」下钻：带所选日期直达计划日历。
  final ValueChanged<DateTime>? onOpenPlanDay;

  /// 嵌入 `数据` 目的地时的占位排版：标题改为「数据」，不再重复页头动作。
  ///
  /// T05 会用完整的只读分析页替换这层组合；在此之前整块沿用看板的投影
  /// 与卡片，避免两套分析口径。
  final bool embedded;

  /// 可滚动正文的底部留白：移动端由外壳补上悬浮胶囊的高度。
  final double bottomPadding;

  @override
  ConsumerState<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends ConsumerState<BoardPage> {
  /// 重试只换控制器：新代次重新订阅当前仓储与时区。它不写任何数据，
  /// 也不改仓储实例。
  var _projectionGeneration = 0;
  BoardCalendarController? _controller;
  Object? _controllerKey;

  void _retryProjection() {
    if (!mounted) return;
    setState(() => _projectionGeneration += 1);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  BoardCalendarController _controllerFor({
    required ProfileRepository profileRepository,
    required TaskRepository taskRepository,
    required FocusRepository focusRepository,
    required NationalFocusRepository nationalFocusRepository,
    required ScheduleRepository scheduleRepository,
  }) {
    final key = (
      profileRepository,
      taskRepository,
      focusRepository,
      nationalFocusRepository,
      scheduleRepository,
      _projectionGeneration,
    );
    final existing = _controller;
    if (existing != null && key == _controllerKey) return existing;
    existing?.dispose();
    final controller = BoardCalendarController(
      profileRepository: profileRepository,
      taskRepository: taskRepository,
      focusRepository: focusRepository,
      nationalFocusRepository: nationalFocusRepository,
      scheduleRepository: scheduleRepository,
      now: ref.read(displayClockProvider),
    );
    _controller = controller;
    _controllerKey = key;
    return controller;
  }

  @override
  Widget build(BuildContext context) {
    final taskRepository = ref.watch(taskRepositoryProvider);
    final focusRepository = ref.watch(focusRepositoryProvider);
    final nationalFocusRepository = ref.watch(nationalFocusRepositoryProvider);
    final scheduleRepository = ref.watch(scheduleRepositoryProvider);
    final profileRepository = ref.watch(profileRepositoryProvider);
    // 看板是只读投影：一个（资料, 目标, 专注, 国策, 安排仓储 + 重试代次）对应
    // 一台控制器，身份一变就换实例，旧订阅随控制器释放；因此上一账号/上一
    // 时区的数字不会留在屏上，也不需要通用回放层。读取失败交给状态里可见的
    // 错误与重试。
    final controller = _controllerFor(
      profileRepository: profileRepository,
      taskRepository: taskRepository,
      focusRepository: focusRepository,
      nationalFocusRepository: nationalFocusRepository,
      scheduleRepository: scheduleRepository,
    );
    return _BoardContent(
      controller: controller,
      onOpenNationalFocus: widget.onOpenNationalFocus,
      onOpenPlan: widget.onOpenPlan,
      onOpenPlanDay: widget.onOpenPlanDay,
      onRetryProjection: _retryProjection,
      embedded: widget.embedded,
      bottomPadding: widget.bottomPadding,
    );
  }
}

class _BoardContent extends StatelessWidget {
  const _BoardContent({
    required this.controller,
    required this.onOpenNationalFocus,
    required this.onOpenPlan,
    required this.onOpenPlanDay,
    required this.onRetryProjection,
    required this.embedded,
    required this.bottomPadding,
  });

  final BoardCalendarController controller;
  final VoidCallback onOpenNationalFocus;
  final VoidCallback onOpenPlan;
  final ValueChanged<DateTime>? onOpenPlanDay;
  final VoidCallback onRetryProjection;
  final bool embedded;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final pinned = state.pinnedGoals;
    final displayTimeZoneId = state.zoneResolved
        ? state.displayTimeZoneId ?? AccountTimeZones.fallbackId
        : AccountTimeZones.fallbackId;
    final checkpointTimeZoneId = state.zoneResolved
        ? state.checkpointTimeZoneId ??
              AccountTimeZones.defaultNationalFocusTimeZoneId
        : AccountTimeZones.defaultNationalFocusTimeZoneId;
    final gutter = PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width);
    // 嵌入 `数据` 时沿用同一块投影，但不重复看板的行动入口与提示卡：
    // 标题换成「数据」，尾部不再挂「打开计划」，回顾提示归启动目的地。
    final header = PactaPageHeader(
      title: embedded ? '数据' : '看板',
      trailing: embedded
          ? null
          : TextButton.icon(
              onPressed: onOpenPlan,
              icon: const Icon(
                Icons.event_note_outlined,
                size: PactaIconSizes.sm,
              ),
              label: const Text('打开计划'),
            ),
    );
    // 宽屏左栏的置顶摘要：没有置顶、也没有读取失败时，整块「置顶目标」
    // 标题、「管理」入口与空卡片都不存在，融合卡直接贴着页头。单栏不用
    // 这个区块——置顶目标并进了融合卡顶槽的胶囊切换。
    final showPinnedSection = pinned.isNotEmpty || state.goalsFailed;
    final pinnedSection = showPinnedSection
        ? _PinnedGoalSummarySection(
            repository: controller.taskRepository,
            goals: pinned,
            onOpenPlan: onOpenPlan,
            failed: state.goalsFailed,
            onRetry: onRetryProjection,
          )
        : null;
    // 两个回顾提示在有内容时自带 bottom: 8 的间距、无内容时是零高度；
    // 外面不再套固定 SizedBox，避免顶部凭空多出 16dp 死空间。嵌入 `数据`
    // 时它们由启动目的地承接，这里不再重复。
    final prompts = embedded
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FocusClockReviewPrompt(
                repository: controller.focusRepository,
                displayTimeZoneId: displayTimeZoneId,
              ),
              _FailureReviewPrompt(
                repository: controller.nationalFocusRepository,
                displayTimeZoneId: displayTimeZoneId,
                checkpointTimeZoneId: checkpointTimeZoneId,
              ),
            ],
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumn =
            constraints.maxWidth >= 960 &&
            MediaQuery.textScalerOf(context).scale(1) < 1.6;
        // 原「国策状态」「近期专注活动」以及独立的「今日安排」融合为一张：
        // 顶槽随选中日给出国策状态（单栏时再与置顶目标共用一枚胶囊）、
        // 热力月历与日期详情就地展开，当天安排只读地并进日期详情。
        //
        // 单栏：置顶目标并进顶槽，不再压出一块独立超高区块，热力月历因此
        // 仍高居首屏；宽屏：左栏保留独立置顶摘要，右栏融合卡不重复渲染。
        final fusedCard = FocusNationalCalendarCard(
          controller: controller,
          showPinnedSlot: !twoColumn,
          onOpenNationalFocus: onOpenNationalFocus,
          onRetryProjection: onRetryProjection,
          onOpenPlan: onOpenPlan,
          onOpenPlanDay: onOpenPlanDay,
        );
        return ListView(
          padding: EdgeInsets.fromLTRB(
            gutter,
            PactaSpacing.lg,
            gutter,
            bottomPadding,
          ),
          children: [
            // 页头横跨整个目的地宽度：宽屏两栏时尾部操作仍在页面右缘，
            // 与计划/专注链/国策/我的保持同一条标题行。
            header,
            // 看板不显示个性签名：它属于身份信息，「我的」页面顶部的资料卡
            // 已经完整呈现；在看板首屏再放一行会挤掉热力图最后一周，而它与
            // 这里的任务/热力图信息没有关联。
            if (twoColumn)
              showPinnedSection
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              pinnedSection!,
                              // 卡片外边距为零：置顶摘要与回顾提示之间补一档
                              // 8dp，两张卡片不再上下贴边。
                              const SizedBox(height: PactaSpacing.sm),
                              prompts,
                            ],
                          ),
                        ),
                        const SizedBox(width: 24),
                        // 420dp 让桌面七列月历更舒展；320dp 会把第七列
                        // 压到 43dp 以下，选中描边挤在一起。
                        SizedBox(
                          width: 420,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [fusedCard],
                          ),
                        ),
                      ],
                    )
                  // 没有置顶目标就不画左侧空栏：融合卡居中单栏、最多
                  // 720dp，不再被挤进右侧 320dp 的窄列。
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        prompts,
                        Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 720),
                            child: fusedCard,
                          ),
                        ),
                      ],
                    )
            else ...[
              // 单栏顺序：回顾提示 → 融合卡。置顶目标已经并进融合卡顶槽的
              // 胶囊切换，不再单独占位；无置顶时顶槽直接是国策状态，
              // 提示为空时高度为 0，融合卡紧贴页头。
              prompts,
              fusedCard,
            ],
          ],
        );
      },
    );
  }
}

/// 置顶目标摘要：标题 + 下一项任务。
///
/// 宽屏双栏的左栏摘要：只有「有置顶目标」或「目标列表读取失败」时才由
/// 看板构建本区块；空置顶目标不再渲染标题、管理入口或空卡片，也不伪造
/// 占位任务。单栏时改由融合卡顶槽的胶囊切换承载前两条置顶。
/// 与计划页共用同一列 `local_goals.sort_order`：按住拖动即时写回，
/// 两处看到的顺序始终一致；按住原地不动则打开操作面板。
class _PinnedGoalSummarySection extends StatelessWidget {
  const _PinnedGoalSummarySection({
    required this.repository,
    required this.goals,
    required this.onOpenPlan,
    required this.failed,
    required this.onRetry,
  });

  final TaskRepository repository;
  final List<Goal> goals;
  final VoidCallback onOpenPlan;

  /// 目标列表读取失败时不能渲染成"还没有置顶目标"。
  final bool failed;
  final VoidCallback onRetry;

  Future<void> _reorder(
    BuildContext context,
    int oldIndex,
    int newIndex,
  ) async {
    final ids = [for (final goal in goals) goal.id];
    final moved = ids.removeAt(oldIndex);
    // PactaHoldReorderList 的 newIndex 已是 post-removal 下标。
    ids.insert(newIndex, moved);
    // 停用账号或排序参数不合法时只提示，不把异常丢进拖拽回调。
    await savePinnedGoalOrder(
      context: context,
      repository: repository,
      orderedGoalIds: ids,
    );
  }

  void _openActions(BuildContext context, Goal goal) {
    openPinnedGoalActions(
      context,
      goal: goal,
      repository: repository,
      onOpenPlan: onOpenPlan,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('置顶目标', style: theme.textTheme.titleMedium)),
            TextButton(onPressed: onOpenPlan, child: const Text('管理')),
          ],
        ),
        if (failed)
          // 读取失败必须可见：绝不能让失败静默成“没有置顶目标”。
          _BoardReadFailure(message: '暂时不能读取目标列表。', onRetry: onRetry)
        else ...[
          Text(
            '按住拖动可调整顺序；按住不动打开操作。',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          PactaHoldReorderList(
            itemCount: goals.length,
            // 间距交给列表：拖拽代理的高亮描边只包卡片本体，与 20dp 圆角
            // 严丝合缝，不会把顶部间距一起框进高亮里。
            itemSpacing: 8,
            proxyBorderRadius: PactaSpacing.cardRadius,
            onReorder: (oldIndex, newIndex) =>
                unawaited(_reorder(context, oldIndex, newIndex)),
            onHoldMenu: (index) => _openActions(context, goals[index]),
            itemBuilder: (context, index) {
              final goal = goals[index];
              return Card(
                key: ValueKey('board-pinned-goal-${goal.id}'),
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(
                    Icons.push_pin,
                    size: PactaIconSizes.compact,
                  ),
                  title: Text(
                    goal.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    goal.nextTask == null
                        ? '暂无任务'
                        : '下一项：${goal.nextTask!.title}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

/// 看板可读失败的最小呈现：说明 + 只读重试（只重新订阅，不写数据）。
class _BoardReadFailure extends StatelessWidget {
  const _BoardReadFailure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: PactaIconSizes.compact),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}
