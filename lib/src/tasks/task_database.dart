import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../auth/user_lifecycle_models.dart';

part 'task_database.g.dart';

class LocalGoals extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get classification => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// 35：账号级置顶标记与手动排序位（仅业务快照携带，旧逐实体同步不写）。
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

class LocalTasks extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get goalId => text()();
  TextColumn get title => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get classification => text()();
  IntColumn get estimatedMinutes => integer().nullable()();
  DateTimeColumn get deadline => dateTime().nullable()();
  BoolColumn get isComplete => boolean().withDefault(const Constant(false))();
  IntColumn get focusProgressSeconds =>
      integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

class LocalNationalFocusCards extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get triggerCondition => text()();
  TextColumn get action => text()();
  TextColumn get scope => text().nullable()();
  TextColumn get exceptionNotes => text().nullable()();
  BoolColumn get isInTree => boolean().withDefault(const Constant(false))();
  TextColumn get parentId => text().nullable()();
  TextColumn get state => text().withDefault(const Constant('extinguished'))();
  IntColumn get successfulDays => integer().withDefault(const Constant(0))();
  IntColumn get currentConsecutiveDays =>
      integer().withDefault(const Constant(0))();
  IntColumn get bestConsecutiveDays =>
      integer().withDefault(const Constant(0))();
  BoolColumn get maintenanceCycleStarted =>
      boolean().withDefault(const Constant(false))();
  TextColumn get failureReason => text().nullable()();
  TextColumn get cascadeSourceCardId => text().nullable()();
  TextColumn get cascadePriorState => text().nullable()();

  /// 41：所属国策组。非空表示这张卡是组内成员（单层原子节点：此时
  /// `parentId` 与 `parentGroupId` 必须为空，成员不再拥有私有子节点）。
  TextColumn get groupId => text().nullable()();

  /// 41：父节点是国策组时的组标识；与 `parentId` 互斥。
  TextColumn get parentGroupId => text().nullable()();

  /// 41：因上游国策组容错失败而连带熄灭时的组归因；与
  /// `cascadeSourceCardId` 互斥，界面据此显示「受国策组「XX」连带熄灭」。
  TextColumn get cascadeSourceGroupId => text().nullable()();
  TextColumn get reviewDisposition =>
      text().withDefault(const Constant('accepted'))();
  IntColumn get activeStrengtheningLevel => integer().nullable()();

  /// 卡片自定义图标键（`lucide:book` 等四套前缀键）；空值按默认灯泡呈现。
  /// 40 起随 Cloud Snapshot v4 的 `icon_key` 跨端同步。
  TextColumn get iconKey => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

/// 国策组（Issue #115）：树上的 N-of-M 容错容器。
///
/// 组是纯容器：不存状态、连胜、成功日或内化进度，状态一律由成员的
/// 点亮 / 待确认 / 熄灭数量推导。成员通过 `local_national_focus_cards.group_id`
/// 归属，下游卡片与子组通过 `parent_group_id` 挂在组下。41 起随
/// Cloud Snapshot v5 的 `local_national_focus_groups` 跨端同步。
class LocalNationalFocusGroups extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get iconKey => text().nullable()();

  /// 组挂在卡片下时的父卡；与 [parentGroupId] 互斥，空值表示顶层。
  TextColumn get parentCardId => text().nullable()();

  /// 组挂在另一个组下时的父组；与 [parentCardId] 互斥。
  TextColumn get parentGroupId => text().nullable()();

  /// 容错项数：成员总数 M 上最多允许 [allowedFailures] 项熄灭。
  /// 取值范围 `0..max(0, M - 1)`，成员减少时自动收敛。
  IntColumn get allowedFailures => integer().withDefault(const Constant(1))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

class LocalNationalFocusStrengtheningLevels extends Table {
  TextColumn get userId => text()();
  TextColumn get cardId => text()();
  IntColumn get levelNumber => integer()();
  TextColumn get triggerConditionOverride => text().nullable()();
  TextColumn get actionOverride => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId, cardId, levelNumber};
}

class LocalNationalFocusMaintenance extends Table {
  TextColumn get userId => text()();
  DateTimeColumn get lastSettledCheckpointAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

class LocalNationalFocusFailures extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get batchId => text()();
  TextColumn get cardId => text()();
  DateTimeColumn get checkpointAt => dateTime()();
  TextColumn get cause => text()();
  TextColumn get failureReason => text().nullable()();
  TextColumn get sharedExplanation => text().nullable()();
  TextColumn get treeSnapshot => text()();
  TextColumn get reviewDisposition =>
      text().withDefault(const Constant('accepted'))();

  /// 回顾标记（ticket 11）。非空即已回顾；与 reviewDisposition 的
  /// 裁定语义分开存储，任何一侧变化都不改写另一侧。
  DateTimeColumn get reviewedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

/// 国策卡编辑历史：同一张卡在 App 与 MCP 两侧的每次写入各留一条。
///
/// 纯记录表：只追加，不参与树解析，缺少任何一条都不改变卡片当前状态。
/// 它因此与卡片、强化等级一致地留在「重置所有记录」之外（编辑历史是用户
/// 写下的内容，不属于运行期记录），但随账号彻底清除一并删除，并自 42 起随
/// Cloud Snapshot v6 的 `local_national_focus_card_edits` 跨端同步。
@TableIndex(
  name: 'local_national_focus_card_edits_user_card_time',
  columns: {#userId, #cardId, #editedAt},
)
class LocalNationalFocusCardEdits extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get cardId => text()();
  DateTimeColumn get editedAt => dateTime()();

  /// 写入来源：`app`（本机界面）或 `mcp`（MCP 工具调用）。
  TextColumn get source => text()();

  /// 触发这次写入的操作名，如 `create_card` / `mcp_update_card`。
  TextColumn get operation => text()();
  TextColumn get name => text()();
  TextColumn get action => text()();
  TextColumn get exceptionNotes => text().nullable()();
  IntColumn get activeStrengtheningLevel => integer().nullable()();

  /// 写入当时的强化等级内容与本次改动的字段集合，均为 JSON 数组文本。
  TextColumn get strengtheningLevelsJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get changedFieldsJson =>
      text().withDefault(const Constant('[]'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class FocusSessions extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get appointmentId => text().nullable()();
  TextColumn get taskId => text()();
  TextColumn get mode => text()();
  IntColumn get durationSeconds => integer()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endsAt => dateTime()();
  TextColumn get status => text()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  IntColumn get effectiveSeconds => integer().withDefault(const Constant(0))();
  TextColumn get completionType =>
      text().withDefault(const Constant('countdown'))();
  TextColumn get completionRuleText => text().nullable()();
  DateTimeColumn get pausedAt => dateTime().nullable()();
  IntColumn get pausedSeconds => integer().withDefault(const Constant(0))();
  TextColumn get pauseRuleText => text().nullable()();
  TextColumn get failureReason => text().nullable()();
  TextColumn get effectiveIntervals =>
      text().withDefault(const Constant('[]'))();
  TextColumn get reviewDisposition =>
      text().withDefault(const Constant('accepted'))();
  DateTimeColumn get reviewDispositionUpdatedAt => dateTime().nullable()();
  TextColumn get configurationBasisSourceId => text().nullable()();
  TextColumn get outcomeBasisSourceId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

class FocusAppointments extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get taskId => text()();
  TextColumn get mode => text()();
  IntColumn get durationSeconds => integer()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endsAt => dateTime()();
  TextColumn get status => text()();
  DateTimeColumn get settledAt => dateTime().nullable()();
  TextColumn get sessionId => text().nullable()();
  TextColumn get failureReason => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get reviewDisposition =>
      text().withDefault(const Constant('accepted'))();
  DateTimeColumn get reviewDispositionUpdatedAt => dateTime().nullable()();
  TextColumn get configurationBasisSourceId => text().nullable()();

  /// 本场显式存储的预约准备时长（秒）。旧记录为 `null`，读取时沿用
  /// 已存的 start/end 边界，不重算也不延后正在进行的预约。
  IntColumn get preparationSeconds => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

class FocusSourceDevices extends Table {
  TextColumn get userId => text()();
  TextColumn get deviceId => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

class FocusSyncSources extends Table {
  TextColumn get userId => text()();
  TextColumn get sourceId => text()();
  TextColumn get deviceId => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get parentSourceId => text().nullable()();
  TextColumn get parentSourceIds => text().withDefault(const Constant('[]'))();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get payload => text()();

  @override
  Set<Column<Object>> get primaryKey => {userId, sourceId};
}

class AppointmentChainRecords extends Table {
  TextColumn get userId => text()();
  IntColumn get currentConsecutive =>
      integer().withDefault(const Constant(0))();
  IntColumn get bestConsecutive => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

class FocusNodes extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get sessionId => text()();
  TextColumn get taskId => text()();
  TextColumn get mode => text()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get effectiveSeconds => integer()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

class FocusChainRecords extends Table {
  TextColumn get userId => text()();
  TextColumn get mode => text()();
  IntColumn get currentConsecutive =>
      integer().withDefault(const Constant(0))();
  IntColumn get bestConsecutive => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId, mode};
}

class ChainSignals extends Table {
  TextColumn get userId => text()();
  TextColumn get appointmentTriggerSignal =>
      text().withDefault(const Constant(''))();
  TextColumn get eliteFocusMarker => text().withDefault(const Constant(''))();
  TextColumn get regularFocusMarker => text().withDefault(const Constant(''))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

class FocusPreferences extends Table {
  TextColumn get userId => text()();
  TextColumn get lastMode => text()();
  TextColumn get displayTimeZoneId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

class FocusPrecedentRules extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get ruleText => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

class TaskSyncEntries extends Table {
  TextColumn get userId => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId, entityType, entityId};
}

class LocalCalendarSources extends Table {
  TextColumn get userId => text()();
  TextColumn get sourceId => text()();
  TextColumn get displayName => text()();
  TextColumn get timeZoneId => text()();
  TextColumn get localCalendarId => text().nullable()();
  BoolColumn get isSelected => boolean().withDefault(const Constant(false))();
  BoolColumn get isStale => boolean().withDefault(const Constant(false))();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId, sourceId};
}

class LocalCalendarBlocks extends Table {
  TextColumn get userId => text()();
  TextColumn get sourceId => text()();
  TextColumn get sourceEventId => text()();
  TextColumn get occurrenceId => text()();
  TextColumn get eventIdentity => text()();
  TextColumn get title => text()();
  DateTimeColumn get startsAt => dateTime()();
  DateTimeColumn get endsAt => dateTime()();
  BoolColumn get allDay => boolean().withDefault(const Constant(false))();
  TextColumn get allDayStartDate => text().nullable()();
  TextColumn get allDayEndDateExclusive => text().nullable()();
  TextColumn get availability => text()();
  TextColumn get timeZoneId => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId, sourceId, occurrenceId};
}

/// Pacta 自有日程。与导入副本（local_calendar_blocks）分开：日程归应用拥有，
/// 系统日历来源只作为来源标记保留，用于后续导入去重。
class LocalSchedules extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  DateTimeColumn get startsAt => dateTime()();
  DateTimeColumn get endsAt => dateTime()();
  BoolColumn get allDay => boolean().withDefault(const Constant(false))();
  TextColumn get allDayStartDate => text().nullable()();
  TextColumn get allDayEndDateExclusive => text().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get taskId => text().nullable()();

  /// 可选提醒偏移（开始前多少分钟）；投递不在本表，未设置即不提醒。
  IntColumn get reminderMinutesBefore => integer().nullable()();
  TextColumn get origin => text().withDefault(const Constant('owned'))();
  TextColumn get sourceIds => text().withDefault(const Constant('[]'))();
  TextColumn get sourceNames => text().withDefault(const Constant('[]'))();
  TextColumn get sourceEventId => text().nullable()();
  TextColumn get occurrenceId => text().nullable()();
  TextColumn get eventIdentity => text().nullable()();

  /// 重复规则的当前归属；null 表示独立日程。
  TextColumn get recurrenceId => text().nullable()();

  /// 稳定系列身份：“本次及以后”截断后仍保留原值，实例身份不漂移。
  TextColumn get recurrenceSeriesId => text().nullable()();

  /// 该实例原始的本地开始日期（规则时区），展开与去重的稳定依据。
  TextColumn get recurrenceDate => text().nullable()();

  /// 生成该实例时使用的 IANA 时区，随实例保存以防后续重算漂移。
  TextColumn get recurrenceTimeZoneId => text().nullable()();

  /// 生成该实例时的本地开始分钟，配合时区与日期锁定原来的挂钟时刻。
  IntColumn get recurrenceStartMinutes => integer().nullable()();

  /// 已确认的“仅本次”改写：实例被单独改写过，规则不再覆盖它。
  BoolColumn get isRecurrenceException =>
      boolean().withDefault(const Constant(false))();

  /// 单实例删除的墓碑：行保留以免再次展开时复活，读取时过滤。
  BoolColumn get isRecurrenceCancelled =>
      boolean().withDefault(const Constant(false))();

  /// 42：该日程指向的国策卡；与 `taskId` 互斥（一条日程只能挂一种业务对象）。
  TextColumn get nationalFocusCardId => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

/// 重复日程规则（每天 / 每周指定星期 / 结束日期）。
///
/// 规则自带 IANA 时区与窗口模板：展开时按该时区的挂钟日历计算，不读取设备
/// 或当前显示时区，因此切换显示时区不会移动已生成的实例。模板属于规则的
/// 内部表示，用户界面只配置频率、星期与结束日期。
class LocalScheduleRecurrences extends Table {
  TextColumn get userId => text()();
  TextColumn get id => text()();
  TextColumn get frequency => text()();
  TextColumn get weekdays => text().withDefault(const Constant('[]'))();
  TextColumn get firstDate => text()();
  TextColumn get endDate => text().nullable()();
  TextColumn get timeZoneId => text()();
  BoolColumn get allDay => boolean().withDefault(const Constant(false))();
  IntColumn get startMinutesOfDay => integer().withDefault(const Constant(0))();
  IntColumn get durationMinutes => integer().withDefault(const Constant(60))();
  IntColumn get daySpan => integer().withDefault(const Constant(1))();

  /// 可见日期相对原始发生日期的日历位移（天）；0 表示未改期。
  ///
  /// 实例的 `recurrence_date` 是原始发生身份，"本次及以后"改期只改变这里的
  /// 位移，因此取消过的某一期不会因为挪动日期而复活或抵消别的实例。
  IntColumn get shiftDays => integer().withDefault(const Constant(0))();

  /// 规则自己的内容模板：之后按范围补齐的实例都从这里取内容，而不是从系列里
  /// 任意一条实例推断。"仅本次"例外不改写它。
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get taskId => text().nullable()();

  /// 规则模板自带的提醒偏移（分钟）。旧规则为 null，表示"不提醒"；
  /// 懒展开的新实例继承它，历史实例上的显式配置不被迁移改写。
  IntColumn get reminderMinutesBefore => integer().nullable()();

  /// 42：规则模板指向的国策卡；与 `taskId` 互斥。
  TextColumn get nationalFocusCardId => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId, id};
}

/// 旧日历块一次性提升为自有日程的台账：是否已提升、提升数量与可回滚副本。
///
/// 不进入整份业务快照：这是本机的迁移证据，不是用户业务数据。
class LocalScheduleMigrations extends Table {
  TextColumn get userId => text()();
  TextColumn get migrationId => text()();
  TextColumn get status => text()();
  IntColumn get sourceBlockCount => integer()();
  IntColumn get promotedCount => integer()();
  TextColumn get promotedScheduleIds =>
      text().withDefault(const Constant('[]'))();
  TextColumn get backupPayload => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get completedAt => dateTime()();
  DateTimeColumn get rolledBackAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

class LocalUserLifecycleStates extends Table {
  TextColumn get userId => text()();
  BoolColumn get isSuspended => boolean().withDefault(const Constant(false))();
  DateTimeColumn get suspendedAt => dateTime().nullable()();
  DateTimeColumn get purgeEligibleAt => dateTime().nullable()();
  BoolColumn get isEligibleForPurge =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get checkedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

/// Cached account profile: display name and a bounded avatar binary.
///
/// Kept outside the business snapshot so restoring one never rolls the
/// account identity back, and so an offline device can still show it.
class LocalProfileAccounts extends Table {
  TextColumn get userId => text()();
  TextColumn get displayName => text().withDefault(const Constant(''))();
  TextColumn get avatarMimeType => text().nullable()();
  BlobColumn get avatarBytes => blob().nullable()();
  BoolColumn get pendingSave => boolean().withDefault(const Constant(false))();
  TextColumn get syncError => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Increments on every payload change so a late network response can only
  /// commit when no newer local edit happened meanwhile.
  IntColumn get editSequence => integer().withDefault(const Constant(0))();

  /// The account display time zone (IANA identifier), shared by every device.
  ///
  /// Null means the account has not recorded one yet: display then uses a fixed
  /// fallback instead of the device zone. `focus_preferences.display_time_zone_id`
  /// is the superseded device-level field and is only read to seed this value.
  TextColumn get timeZoneId => text().nullable()();

  /// Server-owned revision of [timeZoneId] that this device last observed.
  ///
  /// Cached so an explicit edit can name the exact account value it is based
  /// on. It is not a local counter: only the account store advances it, which
  /// is what keeps two devices from ordering their edits by wall clocks.
  IntColumn get timeZoneRevision => integer().withDefault(const Constant(0))();

  /// Set only by an edit that changed the display time zone on this device and
  /// has not been accepted by the account store yet.
  ///
  /// A nickname or avatar upload must not re-send a cached time zone it did not
  /// choose: another device may already have a newer account value, and an
  /// account value always wins over a stale device copy. The flag survives a
  /// restart so an offline time-zone edit is still delivered exactly once.
  BoolColumn get pendingTimeZoneUpload =>
      boolean().withDefault(const Constant(false))();

  /// 42：账号个人签名（自由文本，默认空串）。
  ///
  /// 与昵称、头像同属账号资料：不进入业务快照（恢复业务数据不滚动账号
  /// 身份），随账号彻底清除一并删除。
  TextColumn get personalSignature => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

/// 账号清除代次：账号清除后仍保留的持久标记。
///
/// 资料行删除之后，一个开始于清除之前的读取或上传应答仍可能晚到。它必须
/// 在同一个事务里证明代次没有前进才允许写回，否则已清除账号的昵称与头像
/// 会被重新插入。代次只前进不删除：清除本身不会被后续写入“忘记”。
class LocalProfileClearMarks extends Table {
  TextColumn get userId => text()();
  IntColumn get generation => integer().withDefault(const Constant(0))();
  DateTimeColumn get clearedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

/// 恢复前保存的本机业务快照。刻意不属于可上传的业务表清单：恢复准备动作
/// 因此不会覆盖云端数据，且按用户隔离并参与账号清除。
class LocalCloudRecoveryPoints extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get reason => text()();
  TextColumn get sourceDeviceName => text().nullable()();
  DateTimeColumn get dataUpdatedAt => dateTime()();
  IntColumn get rowCount => integer()();
  TextColumn get payload => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    LocalGoals,
    LocalTasks,
    LocalNationalFocusCards,
    LocalNationalFocusGroups,
    LocalNationalFocusStrengtheningLevels,
    LocalNationalFocusMaintenance,
    LocalNationalFocusFailures,
    LocalNationalFocusCardEdits,
    TaskSyncEntries,
    FocusSessions,
    FocusNodes,
    FocusChainRecords,
    FocusPreferences,
    ChainSignals,
    FocusPrecedentRules,
    FocusAppointments,
    AppointmentChainRecords,
    FocusSourceDevices,
    FocusSyncSources,
    LocalCalendarSources,
    LocalCalendarBlocks,
    LocalSchedules,
    LocalScheduleRecurrences,
    LocalScheduleMigrations,
    LocalUserLifecycleStates,
    LocalProfileAccounts,
    LocalProfileClearMarks,
    LocalCloudRecoveryPoints,
  ],
)
class PactaDatabase extends _$PactaDatabase {
  PactaDatabase(super.e);

  factory PactaDatabase.open() => PactaDatabase(driftDatabase(name: 'pacta'));

  Future<Set<String>> localUserIdsWithData() async {
    final rows = await customSelect('''
      SELECT user_id FROM local_calendar_blocks
      UNION SELECT user_id FROM local_calendar_sources
      UNION SELECT user_id FROM local_schedules
      UNION SELECT user_id FROM local_schedule_recurrences
      UNION SELECT user_id FROM local_schedule_migrations
      UNION SELECT user_id FROM task_sync_entries
      UNION SELECT user_id FROM focus_sync_sources
      UNION SELECT user_id FROM focus_nodes
      UNION SELECT user_id FROM focus_sessions
      UNION SELECT user_id FROM focus_appointments
      UNION SELECT user_id FROM focus_chain_records
      UNION SELECT user_id FROM appointment_chain_records
      UNION SELECT user_id FROM focus_source_devices
      UNION SELECT user_id FROM chain_signals
      UNION SELECT user_id FROM focus_preferences
      UNION SELECT user_id FROM focus_precedent_rules
      UNION SELECT user_id FROM local_national_focus_failures
      UNION SELECT user_id FROM local_national_focus_card_edits
      UNION SELECT user_id FROM local_national_focus_groups
      UNION SELECT user_id FROM local_national_focus_strengthening_levels
      UNION SELECT user_id FROM local_national_focus_maintenance
      UNION SELECT user_id FROM local_national_focus_cards
      UNION SELECT user_id FROM local_tasks
      UNION SELECT user_id FROM local_goals
      UNION SELECT user_id FROM local_user_lifecycle_states
      UNION SELECT user_id FROM local_profile_accounts
      UNION SELECT user_id FROM local_cloud_recovery_points
    ''').get();
    return rows.map((row) => row.read<String>('user_id')).toSet();
  }

  Future<bool> purgeUserDataForReceipt({
    required String userId,
    required UserPurgeReceipt receipt,
  }) async {
    if (userId.isEmpty || !receipt.confirmsPurgedUser(userId)) return false;

    await transaction(() async {
      await (delete(
        localCalendarBlocks,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localCalendarSources,
      )..where((row) => row.userId.equals(userId))).go();
      // 日程与其迁移回滚副本同属该账号的业务数据，清除后不得残留。
      await (delete(
        localSchedules,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localScheduleRecurrences,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localScheduleMigrations,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        taskSyncEntries,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        focusSyncSources,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        focusNodes,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        focusSessions,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        focusAppointments,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        focusChainRecords,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        appointmentChainRecords,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        focusSourceDevices,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        chainSignals,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        focusPreferences,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        focusPrecedentRules,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localNationalFocusFailures,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localNationalFocusCardEdits,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localNationalFocusGroups,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localNationalFocusStrengtheningLevels,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localNationalFocusMaintenance,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localNationalFocusCards,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localTasks,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localGoals,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localCloudRecoveryPoints,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localUserLifecycleStates,
      )..where((row) => row.userId.equals(userId))).go();
      await (delete(
        localProfileAccounts,
      )..where((row) => row.userId.equals(userId))).go();
      // 与删除同一个事务：留下只前进的清除代次，让清除之前开始的在途读取
      // 或上传应答无法再写回这些资料。
      final previousMark = await (select(
        localProfileClearMarks,
      )..where((row) => row.userId.equals(userId))).getSingleOrNull();
      await into(localProfileClearMarks).insertOnConflictUpdate(
        LocalProfileClearMarksCompanion.insert(
          userId: userId,
          generation: Value((previousMark?.generation ?? 0) + 1),
          clearedAt: DateTime.now().toUtc(),
        ),
      );
    });

    return true;
  }

  /// Local schema 32.
  ///
  /// 31 merges the schedules table and the appointment-preparation column from
  /// the core integration branch, and 34 adds the failure-review state. 35 adds
  /// the account display time zone and the one-shot upload intent on top of
  /// them; it keeps the next free number rather than reusing 32, because the
  /// integration branch moved past that number while this ticket was isolated.
  /// Both time-zone columns are added
  /// defensively (see the migration below), because provisional 30 fixtures can
  /// already carry `time_zone_id` while a plain 30 database does not.
  ///
  /// 36 adds the cached server revision of that account value. It is a separate
  /// step because a development database already upgraded to this ticket's 35
  /// must still receive the new column. 35 is also claimed by the goal-pin
  /// ticket, so the final integrating schema has to reconcile both bodies above
  /// 36; this step stays structurally guarded instead of encoding a number.
  ///
  /// 42 is Wave 2 Stage 1: the account signature on `local_profile_accounts`,
  /// the optional national-focus card link on schedules and recurrence rules,
  /// and the append-only `local_national_focus_card_edits` table. Like every
  /// step since 39 it is guarded by structure probes, never by a version range
  /// of another ticket.
  @override
  int get schemaVersion => 42;

  /// 仍然携带 `review_disposition` 的本地表。旧多端核对流程已废除，
  /// 这些列只保留给历史数据库的结构兼容，业务上一律按 `accepted` 读取。
  static const reviewDispositionTables = <String>[
    'focus_sessions',
    'focus_appointments',
    'local_national_focus_cards',
    'local_national_focus_failures',
  ];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      throw StateError(
        '不支持测试期旧版本数据库升级（v$from → v$to）；'
        '请重置开发数据库后使用 v$schemaVersion 重建。',
      );
    },
    // 每次打开既有库都把测试期残留的旧核对状态直接掰正：待核对 / 重复
    // 记录一律变成正常记录。不新增 DB migration，也不改 schemaVersion。
    beforeOpen: (details) async {
      if (details.wasCreated) return;
      final existing = await customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      ).get();
      final tableNames = {for (final row in existing) row.read<String>('name')};
      for (final table in reviewDispositionTables) {
        if (!tableNames.contains(table)) continue;
        final columns = await customSelect('PRAGMA table_info("$table")').get();
        if (!columns.any(
          (column) => column.read<String>('name') == 'review_disposition',
        )) {
          continue;
        }
        await customStatement(
          'UPDATE "$table" SET review_disposition = ? '
          'WHERE review_disposition IS NOT NULL AND review_disposition != ?',
          ['accepted', 'accepted'],
        );
      }
    },
  );
}
