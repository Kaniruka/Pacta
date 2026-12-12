import 'dart:math' as math;

const maxNationalFocusStrengtheningLevels = 5;

enum NationalFocusCardState {
  lit,
  pendingTodayConfirmation,
  extinguished;

  String get storageValue => switch (this) {
    NationalFocusCardState.lit => 'lit',
    NationalFocusCardState.pendingTodayConfirmation =>
      'pending_today_confirmation',
    NationalFocusCardState.extinguished => 'extinguished',
  };

  String get label => switch (this) {
    NationalFocusCardState.lit => '点亮',
    NationalFocusCardState.pendingTodayConfirmation => '确认',
    NationalFocusCardState.extinguished => '熄灭',
  };

  static NationalFocusCardState fromStorage(String value) => switch (value) {
    'lit' => NationalFocusCardState.lit,
    'pending_today_confirmation' =>
      NationalFocusCardState.pendingTodayConfirmation,
    'extinguished' => NationalFocusCardState.extinguished,
    _ => throw ArgumentError('Unknown National Focus card state: $value'),
  };
}

enum NationalFocusFailureCause {
  missedConfirmation,
  activeExtinguish;

  String get storageValue => switch (this) {
    NationalFocusFailureCause.missedConfirmation => 'missed_confirmation',
    NationalFocusFailureCause.activeExtinguish => 'active_extinguish',
  };

  String get label => switch (this) {
    NationalFocusFailureCause.missedConfirmation => '未完成今日确认',
    NationalFocusFailureCause.activeExtinguish => '熄灭',
  };

  static NationalFocusFailureCause fromStorage(String value) => switch (value) {
    'missed_confirmation' => NationalFocusFailureCause.missedConfirmation,
    'active_extinguish' => NationalFocusFailureCause.activeExtinguish,
    _ => throw ArgumentError('Unknown National Focus failure cause: $value'),
  };
}

enum NationalFocusCardDeletion { permanentlyDeleted, softDeleted }

class NationalFocusCard {
  const NationalFocusCard({
    required this.id,
    required this.name,
    required this.triggerCondition,
    required this.action,
    required this.isInTree,
    required this.state,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.successfulDays = 0,
    this.currentConsecutiveDays = 0,
    this.bestConsecutiveDays = 0,
    this.maintenanceCycleStarted = false,
    this.failureReason,
    this.cascadeSourceCardId,
    this.cascadePriorState,
    this.cascadeSourceGroupId,
    this.scope,
    this.exceptionNotes,
    this.parentId,
    this.groupId,
    this.parentGroupId,
    this.strengtheningLevels = const [],
    this.activeStrengtheningLevel,
    this.iconKey,
  });

  final String id;
  final String name;
  final String triggerCondition;
  final String action;
  final String? scope;
  final String? exceptionNotes;
  final bool isInTree;
  final String? parentId;

  /// 所属国策组；非空表示这是组内成员（单层原子节点，父指针一律为空）。
  final String? groupId;

  /// 父节点是国策组时的组标识；与 [parentId] 互斥。
  final String? parentGroupId;
  final NationalFocusCardState state;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int successfulDays;
  final int currentConsecutiveDays;
  final int bestConsecutiveDays;
  final bool maintenanceCycleStarted;
  final String? failureReason;
  final String? cascadeSourceCardId;
  final NationalFocusCardState? cascadePriorState;

  /// 因上游国策组超出容错而连带熄灭时的组归因；与 [cascadeSourceCardId]
  /// 互斥，界面据此显示「受国策组「XX」连带熄灭」。
  final String? cascadeSourceGroupId;
  final List<NationalFocusStrengtheningLevel> strengtheningLevels;
  final int? activeStrengtheningLevel;

  /// 卡片自定义图标键（如 `lucide:book`）；空值按默认灯泡图标呈现，
  /// 经 Cloud Snapshot 的 `icon_key` 跨端同步。
  final String? iconKey;

  bool get isInLibrary => !isInTree;
  bool get isDeleted => deletedAt != null;

  /// 是否是树的顶层节点。
  ///
  /// 国策组成员虽然 [parentId] 与 [parentGroupId] 都为空，但它属于组容器，
  /// 不是顶层节点——否则树会把它当成根节点画粗描边并标注「根节点」。
  bool get isTopLevel =>
      isInTree && groupId == null && parentId == null && parentGroupId == null;

  /// 是否是国策组内成员（单层原子节点）。
  bool get isGroupMember => groupId != null;
  NationalFocusStrengtheningLevel? get activeStrengtheningDefinition {
    final activeLevel = activeStrengtheningLevel;
    if (activeLevel == null) return null;
    for (final level in strengtheningLevels) {
      if (level.levelNumber == activeLevel) return level;
    }
    return null;
  }

  String get effectiveTriggerCondition =>
      activeStrengtheningDefinition?.triggerCondition ?? triggerCondition;
  String get effectiveAction => activeStrengtheningDefinition?.action ?? action;

  bool get isInternalized => successfulDays >= 180;

  double get internalizationProgress => isInternalized
      ? 100
      : 100 * (1 - math.exp(-successfulDays / 60)) / (1 - math.exp(-3));
}

class NationalFocusSyncSource {
  const NationalFocusSyncSource({
    required this.sourceId,
    required this.deviceId,
    required this.parentSourceIds,
    required this.occurredAt,
    required this.payload,
  });

  final String sourceId;
  final String deviceId;
  final List<String> parentSourceIds;
  final DateTime occurredAt;
  final String payload;
}

class NationalFocusStrengtheningLevel {
  const NationalFocusStrengtheningLevel({
    required this.levelNumber,
    this.triggerCondition,
    this.action,
  });

  final int levelNumber;
  final String? triggerCondition;
  final String? action;
}

class NationalFocusStrengtheningLevelDraft {
  const NationalFocusStrengtheningLevelDraft({
    this.triggerCondition,
    this.action,
  });

  final String? triggerCondition;
  final String? action;
}

class NationalFocusCardSnapshot {
  const NationalFocusCardSnapshot({
    required this.id,
    required this.name,
    required this.triggerCondition,
    required this.action,
    required this.isInTree,
    required this.state,
    required this.successfulDays,
    required this.currentConsecutiveDays,
    required this.bestConsecutiveDays,
    required this.maintenanceCycleStarted,
    required this.createdAt,
    required this.updatedAt,
    this.parentId,
    this.groupId,
    this.parentGroupId,
    this.scope,
    this.exceptionNotes,
    this.failureReason,
    this.cascadeSourceCardId,
    this.cascadePriorState,
    this.cascadeSourceGroupId,
    this.failureSourceCardId,
    this.activeStrengtheningLevel,
    this.iconKey,
    String? effectiveTriggerCondition,
    String? effectiveAction,
  }) : effectiveTriggerCondition =
           effectiveTriggerCondition ?? triggerCondition,
       effectiveAction = effectiveAction ?? action;

  final String id;
  final String name;
  final String triggerCondition;
  final String action;
  final String? scope;
  final String? exceptionNotes;
  final bool isInTree;
  final String? parentId;
  final String? groupId;
  final String? parentGroupId;
  final NationalFocusCardState state;
  final int successfulDays;
  final int currentConsecutiveDays;
  final int bestConsecutiveDays;
  final bool maintenanceCycleStarted;
  final String? failureReason;
  final String? cascadeSourceCardId;
  final NationalFocusCardState? cascadePriorState;
  final String? cascadeSourceGroupId;
  final String? failureSourceCardId;
  final int? activeStrengtheningLevel;

  /// 失败当时卡片的自定义图标键；旧快照缺这一项时回落 `null`。
  final String? iconKey;
  final String effectiveTriggerCondition;
  final String effectiveAction;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class NationalFocusFailure {
  const NationalFocusFailure({
    required this.id,
    required this.batchId,
    required this.cardId,
    required this.checkpointAt,
    required this.cause,
    required this.failureReason,
    required this.sharedExplanation,
    required this.treeSnapshot,
    this.treeGroups = const [],
    this.reviewedAt,
  });

  final String id;
  final String batchId;
  final String cardId;
  final DateTime checkpointAt;
  final NationalFocusFailureCause cause;
  final String? failureReason;
  final String? sharedExplanation;
  final List<NationalFocusCardSnapshot> treeSnapshot;

  /// 失败当时树上的国策组（Cloud Snapshot v5 的 `{"cards": [...], "groups": [...]}`）。
  /// 组是纯容器，快照只冻结它的结构与容错设置，不冻结任何统计。
  final List<NationalFocusGroup> treeGroups;

  /// 回顾标记的持久时间戳；`null` 表示这条失败记录还没有被回顾。
  final DateTime? reviewedAt;

  /// 失败记录是否已被回顾，看板据此撤下未回顾提示。
  bool get isReviewed => reviewedAt != null;

  /// 是否仍待回顾。
  bool get needsReflection => reviewedAt == null;
}

/// 一次手动点亮事件（Cloud Snapshot v7 的 `local_national_focus_lighting_logs`）。
///
/// 只在用户新点亮或复亮一张国策卡时追加；常规「每日确认」不产生记录。
/// [litAt] 是事件时刻，[dateKey] 是同一时刻在账号时区下的 `YYYY-MM-DD`。
class NationalFocusLightingLog {
  const NationalFocusLightingLog({
    required this.id,
    required this.cardId,
    required this.litAt,
    required this.dateKey,
  });

  final String id;
  final String cardId;
  final DateTime litAt;
  final String dateKey;
}

/// 国策组的派生指标（Q3/Q4）。
///
/// 全部由成员当前状态推导，组本身不存任何统计。
class NationalFocusGroupDerivedMetrics {
  const NationalFocusGroupDerivedMetrics({
    required this.memberCount,
    required this.litCount,
    required this.pendingCount,
    required this.extinguishedCount,
    required this.effectiveAllowedFailures,
    required this.minRequiredCount,
  });

  /// 成员总数 M。
  final int memberCount;

  /// 已点亮成员数。
  final int litCount;

  /// 待今日确认成员数。
  final int pendingCount;

  /// 已熄灭成员数。
  final int extinguishedCount;

  /// 实际生效的容错项数：存值收敛到 0..max(0, M - 1)。
  final int effectiveAllowedFailures;

  /// 至少需要多少成员点亮/待确认才算组达标；M == 0 时为 0。
  final int minRequiredCount;

  /// 组的三态推导（Q4）：
  ///
  /// * lit：点亮数已达到 [minRequiredCount]；
  /// * pendingTodayConfirmation：点亮不足但点亮 + 待确认达标；
  /// * extinguished：熄灭数超过容错（等价于点亮 + 待确认 < [minRequiredCount]）。
  NationalFocusCardState get derivedState {
    if (litCount >= minRequiredCount) return NationalFocusCardState.lit;
    if (litCount + pendingCount >= minRequiredCount) {
      return NationalFocusCardState.pendingTodayConfirmation;
    }
    return NationalFocusCardState.extinguished;
  }

  /// 是否已超出容错（组熄灭）。
  bool get isExtinguished =>
      derivedState == NationalFocusCardState.extinguished;

  /// 是否允许下游节点被点亮或确认：只有组自身处于点亮态时允许。
  bool get allowsLighting => derivedState == NationalFocusCardState.lit;
}

/// 节点或成员被祖先阻挡手动点亮／确认的原因。
enum NationalFocusAncestorBlockReason {
  /// 祖先链上存在已熄灭的卡片或已熄灭的国策组。
  extinguished,

  /// 祖先链上不存在已熄灭节点，但存在待今日确认的卡片或国策组。
  pendingTodayConfirmation,
}

class NationalFocusGroup {
  const NationalFocusGroup({
    required this.id,
    required this.name,
    required this.parentCardId,
    required this.parentGroupId,
    required this.allowedFailures,
    required this.createdAt,
    required this.updatedAt,
    this.iconKey,
  });

  final String id;
  final String name;

  /// 组挂在卡片下时的父卡；与 [parentGroupId] 互斥，空值表示顶层。
  final String? parentCardId;

  /// 组挂在另一个组下时的父组；与 [parentCardId] 互斥。
  final String? parentGroupId;

  /// 容错项数：成员总数 M 上最多允许 [allowedFailures] 项熄灭。
  final int allowedFailures;

  /// 组图标键；空值按默认图标呈现。
  final String? iconKey;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isTopLevel => parentCardId == null && parentGroupId == null;

  /// 按成员总数收敛后的容错项数（Q3）。
  int clampAllowedFailures(int memberCount) =>
      math.min(math.max(0, allowedFailures), math.max(0, memberCount - 1));

  /// 按成员当前状态推导组指标与三态。
  NationalFocusGroupDerivedMetrics deriveMetrics(
    Iterable<NationalFocusCard> members,
  ) {
    var memberCount = 0;
    var litCount = 0;
    var pendingCount = 0;
    var extinguishedCount = 0;
    for (final member in members) {
      if (member.groupId != id || member.isDeleted) continue;
      memberCount++;
      switch (member.state) {
        case NationalFocusCardState.lit:
          litCount++;
        case NationalFocusCardState.pendingTodayConfirmation:
          pendingCount++;
        case NationalFocusCardState.extinguished:
          extinguishedCount++;
      }
    }
    final effectiveAllowedFailures = math.min(
      math.max(0, allowedFailures),
      math.max(0, memberCount - 1),
    );
    return NationalFocusGroupDerivedMetrics(
      memberCount: memberCount,
      litCount: litCount,
      pendingCount: pendingCount,
      extinguishedCount: extinguishedCount,
      effectiveAllowedFailures: effectiveAllowedFailures,
      minRequiredCount: memberCount == 0
          ? 0
          : math.max(1, memberCount - effectiveAllowedFailures),
    );
  }

  NationalFocusGroup copyWith({
    String? name,
    String? iconKey,
    bool clearIconKey = false,
    String? parentCardId,
    String? parentGroupId,
    bool clearParent = false,
    int? allowedFailures,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => NationalFocusGroup(
    id: id,
    name: name ?? this.name,
    iconKey: clearIconKey ? null : (iconKey ?? this.iconKey),
    parentCardId: clearParent ? null : (parentCardId ?? this.parentCardId),
    parentGroupId: clearParent ? null : (parentGroupId ?? this.parentGroupId),
    allowedFailures: allowedFailures ?? this.allowedFailures,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// 国策组草稿：名称去空白后必须非空，容错项数默认 1 且不能为负。
class NationalFocusGroupDraft {
  NationalFocusGroupDraft({
    required String name,
    String? iconKey,
    int allowedFailures = 1,
  }) : name = name.trim(),
       iconKey = _normalizeOptionalText(iconKey),
       allowedFailures = allowedFailures < 0 ? 0 : allowedFailures;

  final String name;
  final String? iconKey;
  final int allowedFailures;

  static String? _normalizeOptionalText(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  /// 校验后的草稿；名称为空时抛出 [ArgumentError]。
  NationalFocusGroupDraft validated() {
    if (name.isEmpty) throw ArgumentError('国策组名称不能为空。');
    if (allowedFailures < 0) throw ArgumentError('容错项数不能为负。');
    return this;
  }
}

class NationalFocusCardDraft {
  const NationalFocusCardDraft({
    required this.name,
    this.triggerCondition = '',
    required this.action,
    this.scope,
    this.exceptionNotes,
    this.iconKey,
    this.strengtheningLevels,
    this.activeStrengtheningLevel,
    this.updateStrengthening = false,
  });

  final String name;
  final String triggerCondition;
  final String action;
  final String? scope;
  final String? exceptionNotes;

  /// 卡片自定义图标键；`null` 表示回落默认图标。
  final String? iconKey;

  /// 强化档位草稿。非 `null` 时随卡片在同一次事务里整体替换；
  /// 传 `null` 表示这次编辑不触碰已存的强化档位。
  final List<NationalFocusStrengtheningLevel>? strengtheningLevels;

  /// 草稿当前选中的强化档位；必须存在于 [strengtheningLevels] 中。
  final int? activeStrengtheningLevel;

  /// `true` 时即使 [strengtheningLevels] 与现库一致也重写档位行；
  /// 编辑器用它表达"这次保存包含强化草稿"。
  final bool updateStrengthening;
}
