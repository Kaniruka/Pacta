part of 'national_focus_library_page.dart';

class NationalFocusCardDetailPage extends StatelessWidget {
  const NationalFocusCardDetailPage({
    super.key,
    required this.repository,
    required this.card,
    required this.lightBlocked,
    required this.cascadeSourceLabel,
    this.cascadeSourceGroupName,
    this.displayTimeZoneId,
    this.scheduleRepository,
    this.scheduleGoals = const [],
  });
  final NationalFocusRepository repository;
  final NationalFocusCard card;
  final bool lightBlocked;
  final String? cascadeSourceLabel;

  /// 因国策组超出容错而连带熄灭时的组名；非空时说明改用组的措辞
  /// 「受国策组「XX」连带熄灭」，不再套用上游卡片的口径。
  final String? cascadeSourceGroupName;
  final String? displayTimeZoneId;

  /// 日程仓储；为空时详情页不显示「点亮计划」区。
  ///
  /// 关联是只读信息加一个新建入口：本页从不自动点亮或熄灭卡片，点亮仍然
  /// 是用户在国策页自己做的决定。
  final ScheduleRepository? scheduleRepository;

  /// 新建点亮计划时可选的任务来源；为空时编辑器只提供独立事项与国策卡两档。
  final List<Goal> scheduleGoals;

  Future<void> _editCard(BuildContext context, NationalFocusCard card) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => NationalFocusCardEditorPage(
            repository: repository,
            card: card,
            displayTimeZoneId: displayTimeZoneId,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) =>
      PactaSurfaces.wrapIfMissing(context, Builder(builder: _buildPage));

  Widget _buildPage(BuildContext context) {
    return StreamBuilder<List<NationalFocusCard>>(
      stream: card.isInTree
          ? repository.watchTreeCards()
          : repository.watchLibraryCards(),
      builder: (context, snapshot) {
        final card =
            snapshot.data
                ?.where((item) => item.id == this.card.id)
                .firstOrNull ??
            this.card;
        final exceptionNotes = card.exceptionNotes?.trim() ?? '';
        final sourceLabel = cascadeSourceLabel;
        final groupSourceName = cascadeSourceGroupName;
        return Scaffold(
          appBar: AppBar(
            leading: const PactaBackButton(),
            title: const Text('国策卡详情'),
            // 编辑是这张卡唯一的写入口：收进顶栏右侧，与阅读内容不再抢位置。
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: PactaSpacing.sm),
                // 文字「编辑」已可见，不再另挂同文 Tooltip。
                child: TextButton.icon(
                  key: const ValueKey('national-focus-detail-edit'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => _editCard(context, card),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: PactaIconSizes.sm,
                  ),
                  label: const Text('编辑'),
                ),
              ),
            ],
          ),
          // 推入式二级页统一居中并限制正文宽度：宽屏下与页面级卡片同一条
          // 阅读线，左右边距取对称的 PactaSpacing.pageInsets。
          body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView(
                padding: PactaSpacing.pageInsets(context),
                children: [
                  NationalFocusCardIdentityCard(
                    key: const ValueKey('national-focus-detail-header-card'),
                    card: card,
                    cascadeNote: groupSourceName != null
                        ? '受国策组「$groupSourceName」连带熄灭；'
                              '国策组恢复达标前，成员与下游都不能点亮。'
                        : sourceLabel == null
                        ? null
                        : lightBlocked
                        ? '因「$sourceLabel」连带熄灭；父节点恢复后仍需单独点亮。'
                        : '父节点已恢复；此节点仍需单独点亮。',
                  ),
                  const SizedBox(height: PactaSpacing.lg),
                  // 规则区与记录区各自成卡，和只读镜像共用同一对组件：
                  // 亮暗模式下都靠 M3 Card 的容器色和 16dp 间隙划界。
                  NationalFocusDetailRulesCard(
                    key: const ValueKey('national-focus-detail-rules-card'),
                    card: card,
                    footer: exceptionNotes.isEmpty
                        ? null
                        : _ExceptionNotesSection(notes: exceptionNotes),
                  ),
                  const SizedBox(height: PactaSpacing.lg),
                  NationalFocusDetailRecordsCard(
                    key: const ValueKey('national-focus-detail-records-card'),
                    card: card,
                  ),
                  if (scheduleRepository != null) ...[
                    const SizedBox(height: PactaSpacing.lg),
                    _LightingPlanSection(
                      key: const ValueKey(
                        'national-focus-detail-lighting-plan',
                      ),
                      repository: scheduleRepository!,
                      card: card,
                      displayTimeZoneId: displayTimeZoneId,
                      goals: scheduleGoals,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Collapsed-by-default reading layer for exception notes and precedents.
class _ExceptionNotesSection extends StatelessWidget {
  const _ExceptionNotesSection({required this.notes});

  final String notes;

  @override
  Widget build(BuildContext context) => PactaDisclosureSection(
    tilePadding: EdgeInsets.zero,
    childrenPadding: const EdgeInsets.only(bottom: 8),
    title: const Text('例外与判例'),
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: Text(notes, style: Theme.of(context).textTheme.bodyLarge),
      ),
    ],
  );
}

/// 国策卡详情里的「点亮计划」区。
///
/// 只读列出已经关联到这张卡的安排，并提供「安排点亮计划」这一个新建入口。
/// 它从不自动点亮或熄灭卡片：关联表达的是"这件事服务于这张卡"，采纳与否
/// 仍是用户在国策页做的判断。
class _LightingPlanSection extends StatelessWidget {
  const _LightingPlanSection({
    super.key,
    required this.repository,
    required this.card,
    required this.displayTimeZoneId,
    required this.goals,
  });

  final ScheduleRepository repository;
  final NationalFocusCard card;
  final String? displayTimeZoneId;
  final List<Goal> goals;

  Future<void> _createPlan(BuildContext context) async {
    final zoneId = displayTimeZoneId;
    if (zoneId == null) return;
    final result = await showScheduleEditor(
      context,
      goals: goals,
      displayTimeZoneId: zoneId,
      initialDay: DateTime.now(),
      nationalFocusCards: [card],
      initialNationalFocusCardId: card.id,
    );
    if (result == null || !context.mounted) return;
    try {
      await repository.createSchedule(result.draft);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('点亮计划没有保存，请稍后重试。')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: PactaSpacing.cardInsets,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '点亮计划',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey(
                    'national-focus-detail-add-lighting-plan',
                  ),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: PactaSpacing.sm,
                    ),
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: displayTimeZoneId == null
                      ? null
                      : () => _createPlan(context),
                  icon: const Icon(Icons.add, size: PactaIconSizes.sm),
                  label: const Text('安排'),
                ),
              ],
            ),
            const SizedBox(height: PactaSpacing.xs),
            StreamBuilder<List<Schedule>>(
              stream: repository.watchSchedulesForNationalFocusCard(card.id),
              builder: (context, snapshot) {
                final plans = snapshot.data ?? const <Schedule>[];
                if (plans.isEmpty) {
                  return Text(
                    '还没有安排。',
                    key: const ValueKey(
                      'national-focus-detail-no-lighting-plan',
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final plan in plans)
                      Padding(
                        padding: const EdgeInsets.only(top: PactaSpacing.sm),
                        child: _LightingPlanRow(
                          plan: plan,
                          timeZoneId: displayTimeZoneId ?? 'Etc/UTC',
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// 一条点亮计划：只读勾选圈、标题与简短时间副标题。
class _LightingPlanRow extends StatelessWidget {
  const _LightingPlanRow({required this.plan, required this.timeZoneId});

  final Schedule plan;
  final String timeZoneId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final completed = plan.isCompleted;
    return Row(
      children: [
        PactaCheckCircle(
          value: completed,
          onChanged: null,
          compact: true,
          semanticLabel: completed ? '已完成' : '未完成',
        ),
        const SizedBox(width: PactaSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                plan.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: completed ? colors.onSurfaceVariant : colors.onSurface,
                  decoration: completed ? TextDecoration.lineThrough : null,
                ),
              ),
              const SizedBox(height: PactaSpacing.xxs),
              Text(
                scheduleTimeLabel(plan, timeZoneId),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  decoration: completed ? TextDecoration.lineThrough : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String? _requiredFieldError(String? value, String label) =>
    value == null || value.trim().isEmpty ? '请输入$label。' : null;
