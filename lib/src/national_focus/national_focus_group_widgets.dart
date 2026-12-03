import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_grouped_list.dart';
import 'national_focus_icons.dart';
import 'national_focus_models.dart';

/// 国策组容器的圆角：比卡片 16dp 略大一档，保持容器与成员分层。
const double nationalFocusGroupRadius = 18;

/// 简洁视图下国策组容器的圆角：紧致鸟瞰风格与普通节点协调。
const double nationalFocusGroupCompactRadius = 16;

/// 国策组容器内缘：成员卡片与组框之间统一留 12dp。
const double nationalFocusGroupPadding = PactaSpacing.md;

/// 简洁视图下国策组容器内缘：收紧到 8dp 以避免组框过大。
const double nationalFocusGroupCompactPadding = PactaSpacing.sm;

/// 组框内成员之间的横向与纵向缝隙。
const double nationalFocusGroupMemberGap = PactaSpacing.sm;

/// 组头与成员区之间的分隔留白。
const double nationalFocusGroupHeaderGap = PactaSpacing.sm;

/// 组头高度真源：树页、只读历史页与组容器本身都读这一个函数。
///
/// 详细视图下组头为单行标题（图标井 + 单行名称）加单行胶囊；
/// 简洁视图（[compact] = true）收紧为单行轻量组头（小圆标 + 组名 + 单枚进度胶囊）。
double nationalFocusGroupHeaderHeight(
  BuildContext context, {
  bool compact = false,
}) => nationalFocusGroupHeaderHeightFor(
  MediaQuery.textScalerOf(context),
  compact: compact,
);

/// 同 [nationalFocusGroupHeaderHeight]，但接收 [TextScaler] 而非 context。
double nationalFocusGroupHeaderHeightFor(
  TextScaler textScaler, {
  bool compact = false,
}) {
  if (compact) {
    return math.max(PactaIconSizes.md, textScaler.scale(16) * 1.35);
  }
  final titleRow = math.max(PactaIconSizes.lg, textScaler.scale(20) * 1.35);
  final pillRow = textScaler.scale(18) * 1.25;
  return titleRow + PactaSpacing.xs + pillRow;
}

/// 整个组框（不含成员行）的高度：上下内缘 + 组头 + 组头与成员之间的缝。
double nationalFocusGroupFrameHeight(
  BuildContext context, {
  bool compact = false,
}) => nationalFocusGroupFrameHeightFor(
  MediaQuery.textScalerOf(context),
  compact: compact,
);

/// 同 [nationalFocusGroupFrameHeight]，但接收 [TextScaler]。
double nationalFocusGroupFrameHeightFor(
  TextScaler textScaler, {
  bool compact = false,
}) {
  final pad = compact
      ? nationalFocusGroupCompactPadding
      : nationalFocusGroupPadding;
  final gap = compact ? PactaSpacing.xs : nationalFocusGroupHeaderGap;
  return pad * 2 +
      nationalFocusGroupHeaderHeightFor(textScaler, compact: compact) +
      gap;
}

/// 组的三态文字：用完成时措辞，与卡片节点进行时的"点亮/确认/熄灭"区分。
String nationalFocusGroupStateLabel(NationalFocusCardState state) =>
    switch (state) {
      NationalFocusCardState.lit => '已点亮',
      NationalFocusCardState.pendingTodayConfirmation => '待确认',
      NationalFocusCardState.extinguished => '已熄灭',
    };

PactaStatusBadgeTone nationalFocusGroupStateTone(
  NationalFocusCardState state,
) => switch (state) {
  NationalFocusCardState.lit => PactaStatusBadgeTone.success,
  NationalFocusCardState.pendingTodayConfirmation =>
    PactaStatusBadgeTone.warning,
  NationalFocusCardState.extinguished => PactaStatusBadgeTone.neutral,
};

/// 容错项数收敛：存值夹到 0..max(0, memberCount-1)。
///
/// 与仓储的收敛口径一致，界面用它保证下拉选项与最终落库的值永远相同。
int effectiveNationalFocusAllowedFailures(
  int allowedFailures,
  int memberCount,
) {
  final clamped = math.min(
    math.max(0, allowedFailures),
    math.max(0, memberCount - 1),
  );
  return clamped;
}

/// 容错项数文案：0 项时说"需全亮"，其余说"容错 K 项"。
String nationalFocusGroupToleranceLabel(int allowedFailures) =>
    allowedFailures <= 0 ? '需全亮' : '容错 $allowedFailures 项';

/// 组头/组操作弹层共用的状态胶囊组。
///
/// 每枚胶囊表达一个独立事实：派生三态、点亮进度、容错边界。三枚之间用
/// [Wrap] 分隔而不是拼成一句带分隔符的长文案，窄屏 2.0x 字号下自动换行，
/// 也不会把并列字段压成一段需要断句的句子。
///
/// 三枚是常态（组的三态、点亮进度、容错边界）。「共 N 项」与「已熄灭 N」
/// 不再单独成枚：成员清单就在弹层下方逐条列着，重复计数只把顶栏挤成两行。
/// 待确认是唯一需要额外提醒的状态——只有真的有待确认成员时才多一枚。
class NationalFocusGroupMetricPills extends StatelessWidget {
  const NationalFocusGroupMetricPills({
    super.key,
    required this.metrics,
    this.showPending = false,
  });

  final NationalFocusGroupDerivedMetrics metrics;

  /// 是否在有待确认成员时补充一枚「待确认 N」胶囊（弹层用）。
  final bool showPending;

  /// 组头里的胶囊组：每枚胶囊独占一行可用宽度的上限，两枚并排放不下时
  /// 由 [Wrap] 折到下一行——绝不把胶囊压到比自身文字还窄。
  @override
  Widget build(BuildContext context) => Wrap(
    key: const ValueKey('national-focus-group-metric-pills'),
    spacing: PactaSpacing.xs,
    runSpacing: PactaSpacing.xs,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: _pills(),
  );

  List<Widget> _pills() => [
    PactaStatusBadge(
      key: const ValueKey('national-focus-group-state-pill'),
      label: nationalFocusGroupStateLabel(metrics.derivedState),
      tone: nationalFocusGroupStateTone(metrics.derivedState),
    ),
    PactaStatusBadge(
      key: const ValueKey('national-focus-group-count-pill'),
      label: '${metrics.litCount}/${metrics.memberCount} 点亮',
      tone: PactaStatusBadgeTone.primary,
    ),
    PactaStatusBadge(
      key: const ValueKey('national-focus-group-tolerance-pill'),
      label: nationalFocusGroupToleranceLabel(metrics.effectiveAllowedFailures),
      tone: PactaStatusBadgeTone.neutral,
    ),
    if (showPending && metrics.pendingCount > 0)
      PactaStatusBadge(
        key: const ValueKey('national-focus-group-pending-pill'),
        label: '待确认 ${metrics.pendingCount}',
        tone: PactaStatusBadgeTone.neutral,
      ),
  ];
}

/// 组图标井：组头与组操作弹层共用，尺寸与卡片状态井同一语汇。
class NationalFocusGroupHeaderIcon extends StatelessWidget {
  const NationalFocusGroupHeaderIcon({
    super.key,
    required this.iconKey,
    this.diameter = PactaIconSizes.lg,
    this.background,
    this.foreground,
  });

  final String? iconKey;
  final double diameter;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: diameter,
      height: diameter,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: background ?? colors.surfaceContainerHighest,
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Icon(
        nationalFocusIconData(iconKey),
        size: PactaIconSizes.sm,
        color: foreground ?? colors.onSurfaceVariant,
      ),
    );
  }
}

/// 国策组容器：M3 Expressive 圆角框 + 组头 + 成员区。
///
/// 同一个组件同时服务三种场景：
/// 1. 简洁视图与详细视图中的可交互组（组头可点，打开组操作弹层）；
/// 2. 放置模式下的候选父节点（主色高亮，点组头即选为父组）；
/// 3. 历史失败树中的冻结只读组（无回调，无操作入口）。
///
/// 框内成员始终是独立的可点节点，组本身只是容器：组头没有手动点亮按钮，
/// 组的状态完全由成员状态推导。
class NationalFocusGroupContainer extends StatelessWidget {
  const NationalFocusGroupContainer({
    super.key,
    required this.group,
    required this.metrics,
    required this.child,
    this.compact = false,
    this.selecting = false,
    this.blocked = false,
    this.onHeaderTap,
    this.onMenuPressed,
  });

  final NationalFocusGroup group;
  final NationalFocusGroupDerivedMetrics metrics;
  final Widget child;

  /// 简洁视图：使用轻量单行组头与紧凑圆角内边距，保持鸟瞰密度。
  final bool compact;

  /// 放置模式：整体改用主色高亮表达"可作为父节点"。
  final bool selecting;

  /// 放置模式下不可选（自身后代或位于熄灭分支）。
  final bool blocked;

  final VoidCallback? onHeaderTap;
  final VoidCallback? onMenuPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final surfaces =
        theme.extension<PactaSurfaces>() ??
        (dark ? PactaSurfaces.dark : PactaSurfaces.light);
    final status = PactaStatusColors.of(context);
    Color lift(Color tint, double amount) =>
        Color.alphaBlend(tint.withValues(alpha: amount), surfaces.card);

    final Color fill;
    final Color border;
    final Color wellBackground;
    final Color wellForeground;
    final double borderWidth;
    if (selecting) {
      if (blocked) {
        fill = lift(colors.surfaceContainerHighest, dark ? 0.7 : 0.5);
        border = colors.outlineVariant;
        wellBackground = colors.surfaceContainerHighest;
        wellForeground = colors.onSurfaceVariant;
        borderWidth = 1.2;
      } else {
        fill = lift(colors.primaryContainer, dark ? 0.7 : 0.3);
        border = colors.primary;
        wellBackground = colors.primaryContainer;
        wellForeground = colors.onPrimaryContainer;
        borderWidth = 1.8;
      }
    } else {
      switch (metrics.derivedState) {
        case NationalFocusCardState.lit:
          fill = lift(status.successContainer, dark ? 0.3 : 0.16);
          border = Color.lerp(
            status.successContainer,
            status.onSuccessContainer,
            dark ? 0.5 : 0.35,
          )!;
          wellBackground = status.successContainer;
          wellForeground = status.onSuccessContainer;
          borderWidth = 1.6;
        case NationalFocusCardState.pendingTodayConfirmation:
          fill = lift(colors.tertiaryContainer, dark ? 0.32 : 0.2);
          border = colors.tertiary;
          wellBackground = colors.tertiaryContainer;
          wellForeground = colors.onTertiaryContainer;
          borderWidth = 1.6;
        case NationalFocusCardState.extinguished:
          fill = lift(colors.surfaceContainerHighest, dark ? 0.5 : 0.35);
          border = colors.outline;
          wellBackground = colors.surfaceContainerHighest;
          wellForeground = colors.onSurfaceVariant;
          borderWidth = 1.6;
      }
    }

    final double radius = compact
        ? nationalFocusGroupCompactRadius
        : nationalFocusGroupRadius;
    final double padding = compact
        ? nationalFocusGroupCompactPadding
        : nationalFocusGroupPadding;
    final double headerGap = compact
        ? PactaSpacing.xs
        : nationalFocusGroupHeaderGap;

    final Widget header = compact
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                key: ValueKey('national-focus-group-icon-${group.id}'),
                width: PactaIconSizes.md,
                height: PactaIconSizes.md,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: wellBackground,
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Icon(
                  nationalFocusIconData(group.iconKey),
                  size: PactaIconSizes.micro,
                  color: wellForeground,
                ),
              ),
              const SizedBox(width: PactaSpacing.xs),
              Expanded(
                child: Text(
                  group.name,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: PactaFonts.semibold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: PactaSpacing.xs),
              PactaStatusBadge(
                key: const ValueKey('national-focus-group-count-pill'),
                label: '${metrics.litCount}/${metrics.memberCount}',
                tone: nationalFocusGroupStateTone(metrics.derivedState),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  NationalFocusGroupHeaderIcon(
                    key: ValueKey('national-focus-group-icon-${group.id}'),
                    iconKey: group.iconKey,
                    background: wellBackground,
                    foreground: wellForeground,
                  ),
                  const SizedBox(width: PactaSpacing.sm),
                  Expanded(
                    child: Text(
                      group.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: PactaFonts.semibold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: PactaSpacing.xs),
              NationalFocusGroupMetricPills(metrics: metrics),
            ],
          );

    final content = Padding(
      padding: EdgeInsets.all(padding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('national-focus-group-header-${group.id}'),
              borderRadius: BorderRadius.circular(
                math.max(8, radius - padding),
              ),
              onTap: onHeaderTap ?? onMenuPressed,
              child: onMenuPressed != null
                  ? KeyedSubtree(
                      key: ValueKey('national-focus-group-menu-${group.id}'),
                      child: header,
                    )
                  : header,
            ),
          ),
          SizedBox(height: headerGap),
          child,
        ],
      ),
    );

    return Semantics(
      container: true,
      label:
          '国策组 ${group.name}，'
          '${nationalFocusGroupStateLabel(metrics.derivedState)}，'
          '${metrics.litCount}/${metrics.memberCount} 点亮，'
          '${nationalFocusGroupToleranceLabel(metrics.effectiveAllowedFailures)}'
          '${selecting ? (blocked ? '，不能选作父节点' : '，选择为父组') : ''}',
      child: Material(
        color: fill,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: border, width: borderWidth),
        ),
        child: content,
      ),
    );
  }
}

/// 树上节点的统一引用：独立卡片或国策组。
class NationalFocusTreeNodeRef {
  const NationalFocusTreeNodeRef.card(NationalFocusCard this.card)
    : group = null;

  const NationalFocusTreeNodeRef.group(NationalFocusGroup this.group)
    : card = null;

  final NationalFocusCard? card;
  final NationalFocusGroup? group;

  bool get isCard => card != null;

  String get id => card?.id ?? group!.id;

  // 注意不要写成 `card?.parentId ?? group!.parentCardId`：卡片存在但父指针
  // 为空时，?? 会落到 group! 上直接空指针崩溃。
  String? get parentCardId {
    final card = this.card;
    return card != null ? card.parentId : group!.parentCardId;
  }

  String? get parentGroupId {
    final card = this.card;
    return card != null ? card.parentGroupId : group!.parentGroupId;
  }

  String get name => card?.name ?? group!.name;

  NationalFocusCardState? get cardState => card?.state;
}

/// UI 侧的树结构索引：把独立卡片、国策组、组成员与父子关系一次性摊平。
///
/// 仓储里同一套结构是私有的，界面不做第二份业务判定，只做布局需要的那部分：
/// 谁是谁的子节点、组的成员是谁、组的三态是什么、某个节点的祖先里有没有
/// 熄灭的卡片或熄灭的组。
class NationalFocusTreeStructure {
  NationalFocusTreeStructure({
    required List<NationalFocusCard> cards,
    required List<NationalFocusGroup> groups,
    List<NationalFocusCard> libraryCards = const [],
  }) : cardsById = {
         for (final card in libraryCards) card.id: card,
         for (final card in cards) card.id: card,
       },
       libraryCards = List<NationalFocusCard>.unmodifiable(libraryCards),
       groupsById = {for (final group in groups) group.id: group} {
    for (final card in cards) {
      if (card.isDeleted || !card.isInTree) continue;
      final groupId = card.groupId;
      if (groupId != null) {
        membersByGroup.putIfAbsent(groupId, () => []).add(card);
      } else if (card.parentId != null) {
        childCardsByCard.putIfAbsent(card.parentId!, () => []).add(card);
      } else if (card.parentGroupId != null) {
        childCardsByGroup.putIfAbsent(card.parentGroupId!, () => []).add(card);
      }
    }
    for (final group in groups) {
      final parentCardId = group.parentCardId;
      if (parentCardId != null) {
        childGroupsByCard.putIfAbsent(parentCardId, () => []).add(group);
      } else if (group.parentGroupId != null) {
        childGroupsByGroup
            .putIfAbsent(group.parentGroupId!, () => [])
            .add(group);
      }
    }
  }

  /// 树内卡片 + 卡片库卡片：组员候选必须能看到库里的卡片，否则「从卡片库
  /// 加入成员」这条入口永远没有候选。
  final Map<String, NationalFocusCard> cardsById;

  /// 卡片库里的卡片（`isInTree == false`），单独保留供候选列表标注来源。
  final List<NationalFocusCard> libraryCards;

  final Map<String, NationalFocusGroup> groupsById;
  final Map<String, List<NationalFocusCard>> membersByGroup = {};
  final Map<String, List<NationalFocusCard>> childCardsByCard = {};
  final Map<String, List<NationalFocusCard>> childCardsByGroup = {};
  final Map<String, List<NationalFocusGroup>> childGroupsByCard = {};
  final Map<String, List<NationalFocusGroup>> childGroupsByGroup = {};

  /// 树上的顶层节点：没有父卡片也没有父组的独立卡片与国策组。
  List<NationalFocusTreeNodeRef> get roots {
    final roots = <NationalFocusTreeNodeRef>[
      for (final card in cardsById.values)
        if (card.isInTree &&
            !card.isDeleted &&
            card.groupId == null &&
            card.parentId == null &&
            card.parentGroupId == null)
          NationalFocusTreeNodeRef.card(card),
      for (final group in groupsById.values)
        if (group.parentCardId == null && group.parentGroupId == null)
          NationalFocusTreeNodeRef.group(group),
    ]..sort(_compare);
    return roots;
  }

  List<NationalFocusCard> membersOf(String groupId) => [
    ...?membersByGroup[groupId],
  ];

  NationalFocusGroupDerivedMetrics metricsOf(String groupId) {
    final group = groupsById[groupId];
    if (group == null) {
      return const NationalFocusGroupDerivedMetrics(
        memberCount: 0,
        litCount: 0,
        pendingCount: 0,
        extinguishedCount: 0,
        effectiveAllowedFailures: 0,
        minRequiredCount: 0,
      );
    }
    return group.deriveMetrics(membersOf(groupId));
  }

  /// 组框外挂在组下面的独立子节点（成员不在此列，它们在组框内部）。
  List<NationalFocusTreeNodeRef> childrenOf(NationalFocusTreeNodeRef node) {
    final refs = <NationalFocusTreeNodeRef>[];
    if (node.isCard) {
      for (final card in childCardsByCard[node.id] ?? const []) {
        refs.add(NationalFocusTreeNodeRef.card(card));
      }
      for (final group in childGroupsByCard[node.id] ?? const []) {
        refs.add(NationalFocusTreeNodeRef.group(group));
      }
    } else {
      for (final card in childCardsByGroup[node.id] ?? const []) {
        refs.add(NationalFocusTreeNodeRef.card(card));
      }
      for (final group in childGroupsByGroup[node.id] ?? const []) {
        refs.add(NationalFocusTreeNodeRef.group(group));
      }
    }
    refs.sort(_compare);
    return refs;
  }

  /// 卡片是否还有除组成员身份之外的直接子节点（可以升级为国策组）。
  bool hasChildrenCard(String cardId) =>
      (childCardsByCard[cardId] ?? const []).isNotEmpty ||
      (childGroupsByCard[cardId] ?? const []).isNotEmpty;

  /// 卡片是否可以成为国策组成员：无子节点、不在任何组里。
  bool canJoinGroup(NationalFocusCard card) =>
      card.groupId == null && !card.isDeleted && !hasChildrenCard(card.id);

  /// 组成员候选：树上的成熟卡片 + 卡片库里的卡片，排成"库在前、再按建卡
  /// 时间"的稳定顺序，并排除 [excludeIds]（组的祖先链）。
  List<NationalFocusCard> groupMemberCandidates({
    Set<String> excludeIds = const {},
  }) {
    final candidates =
        [
          for (final card in cardsById.values)
            if (canJoinGroup(card) && !excludeIds.contains(card.id)) card,
        ]..sort((left, right) {
          final byOrigin = (left.isInLibrary ? 0 : 1).compareTo(
            right.isInLibrary ? 0 : 1,
          );
          if (byOrigin != 0) return byOrigin;
          final byCreated = left.createdAt.compareTo(right.createdAt);
          return byCreated != 0 ? byCreated : left.id.compareTo(right.id);
        });
    return candidates;
  }

  /// [node] 名下整支分支的所有节点标识（含途经国策组的成员）。
  Set<String> descendantIds(NationalFocusTreeNodeRef node) {
    final visited = <String>{node.id};
    final pending = <NationalFocusTreeNodeRef>[node];
    while (pending.isNotEmpty) {
      final current = pending.removeLast();
      for (final child in childrenOf(current)) {
        if (visited.add(child.id)) pending.add(child);
      }
      if (!current.isCard) {
        for (final member in membersOf(current.id)) {
          if (visited.add(member.id)) {
            pending.add(NationalFocusTreeNodeRef.card(member));
          }
        }
      }
    }
    visited.remove(node.id);
    return visited;
  }

  /// [card] 名下分支的全部卡片（含经国策组穿透的成员），用于"整支"语义。
  List<NationalFocusCard> branchCardsOf(String cardId) {
    final card = cardsById[cardId];
    if (card == null) return const [];
    final result = <NationalFocusCard>[card];
    final ids = descendantIds(NationalFocusTreeNodeRef.card(card));
    for (final id in ids) {
      final candidate = cardsById[id];
      if (candidate != null) result.add(candidate);
    }
    return result;
  }

  /// 节点的祖先链（由近及远）：卡片与国策组交替出现。
  ///
  /// 组成员跳过自身所属组，从组的父节点继续上行。
  List<NationalFocusTreeNodeRef> ancestorsOf(NationalFocusTreeNodeRef node) {
    final chain = <NationalFocusTreeNodeRef>[];
    final visited = <String>{node.id};
    String? nextCardId;
    String? nextGroupId;
    final nodeCard = node.card;
    if (nodeCard != null && nodeCard.groupId != null) {
      final ownGroup = groupsById[nodeCard.groupId!];
      if (ownGroup == null) return chain;
      visited.add(ownGroup.id);
      nextCardId = ownGroup.parentCardId;
      nextGroupId = ownGroup.parentGroupId;
    } else {
      nextCardId = node.parentCardId;
      nextGroupId = node.parentGroupId;
    }
    while (nextCardId != null || nextGroupId != null) {
      final cardId = nextCardId;
      if (cardId != null) {
        if (!visited.add(cardId)) break;
        final card = cardsById[cardId];
        if (card == null) break;
        chain.add(NationalFocusTreeNodeRef.card(card));
        nextCardId = card.parentId;
        nextGroupId = card.parentGroupId;
      } else {
        final groupId = nextGroupId!;
        if (!visited.add(groupId)) break;
        final group = groupsById[groupId];
        if (group == null) break;
        chain.add(NationalFocusTreeNodeRef.group(group));
        nextCardId = group.parentCardId;
        nextGroupId = group.parentGroupId;
      }
    }
    return chain;
  }

  /// 祖先链是否阻挡当前节点手动点亮／确认以及阻挡原因；全部祖先均为已点亮时返回 `null`。
  NationalFocusAncestorBlockReason? ancestorBlockReason(
    NationalFocusTreeNodeRef node,
  ) {
    var hasPending = false;
    for (final ancestor in ancestorsOf(node)) {
      final card = ancestor.card;
      final state = card != null
          ? card.state
          : metricsOf(ancestor.id).derivedState;
      if (state == NationalFocusCardState.extinguished) {
        return NationalFocusAncestorBlockReason.extinguished;
      }
      if (state == NationalFocusCardState.pendingTodayConfirmation) {
        hasPending = true;
      }
    }
    return hasPending
        ? NationalFocusAncestorBlockReason.pendingTodayConfirmation
        : null;
  }

  NationalFocusAncestorBlockReason? ancestorBlockReasonOfCard(String cardId) {
    final card = cardsById[cardId];
    if (card == null) return null;
    return ancestorBlockReason(NationalFocusTreeNodeRef.card(card));
  }

  bool hasBlockedAncestor(NationalFocusTreeNodeRef node) =>
      ancestorBlockReason(node) != null;

  /// 祖先链上是否存在熄灭的卡片或熄灭的国策组。
  bool hasExtinguishedAncestor(NationalFocusTreeNodeRef node) =>
      ancestorBlockReason(node) ==
      NationalFocusAncestorBlockReason.extinguished;

  bool hasExtinguishedAncestorOfCard(String cardId) =>
      ancestorBlockReasonOfCard(cardId) ==
      NationalFocusAncestorBlockReason.extinguished;

  /// 组自身是否已熄灭（供组头渲染与放置判定共用）。
  bool isGroupExtinguished(String groupId) => metricsOf(groupId).isExtinguished;

  /// 可以作为父节点的候选：独立卡片与全部组，排除 [exclude] 自身与后代。
  List<NationalFocusTreeNodeRef> parentCandidates({
    Set<String> exclude = const {},
  }) {
    final refs = <NationalFocusTreeNodeRef>[
      for (final card in cardsById.values)
        if (card.isInTree &&
            !card.isDeleted &&
            card.groupId == null &&
            !exclude.contains(card.id))
          NationalFocusTreeNodeRef.card(card),
      for (final group in groupsById.values)
        if (!exclude.contains(group.id)) NationalFocusTreeNodeRef.group(group),
    ]..sort(_compare);
    return refs;
  }

  int _compare(NationalFocusTreeNodeRef left, NationalFocusTreeNodeRef right) {
    final leftCreated = left.card?.createdAt ?? left.group!.createdAt;
    final rightCreated = right.card?.createdAt ?? right.group!.createdAt;
    final byCreated = leftCreated.compareTo(rightCreated);
    return byCreated != 0 ? byCreated : left.id.compareTo(right.id);
  }
}

/// 组尺寸的唯一来源：树页与只读历史页都按这套公式给组框留位。
class NationalFocusGroupLayout {
  const NationalFocusGroupLayout({
    required this.memberCount,
    required this.memberWidth,
    required this.memberHeight,
    required this.columns,
    required this.headerHeight,
  });

  final int memberCount;
  final double memberWidth;
  final double memberHeight;
  final int columns;
  final double headerHeight;

  int get rows => memberCount == 0 ? 0 : (memberCount + columns - 1) ~/ columns;

  double get width =>
      nationalFocusGroupPadding * 2 +
      columns * memberWidth +
      (columns - 1) * nationalFocusGroupMemberGap;

  double get height =>
      nationalFocusGroupPadding * 2 +
      headerHeight +
      nationalFocusGroupHeaderGap +
      (rows == 0
          ? 0
          : rows * memberHeight + (rows - 1) * nationalFocusGroupMemberGap);

  /// 按视图与画布宽度决定一屏最多并排几个成员。
  static NationalFocusGroupLayout resolve({
    required int memberCount,
    required double memberWidth,
    required double memberHeight,
    required double headerHeight,
    required int maxColumns,
  }) => NationalFocusGroupLayout(
    memberCount: memberCount,
    memberWidth: memberWidth,
    memberHeight: memberHeight,
    headerHeight: headerHeight,
    columns: math.max(
      1,
      math.min(memberCount <= 0 ? 1 : memberCount, maxColumns),
    ),
  );
}
