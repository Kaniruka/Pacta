// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/chain_signals_repository.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart'
    show NationalFocusTreePage;
import 'package:pacta/src/notifications/focus_notification_settings_page.dart'
    show FocusNotificationSettingsPage;
import 'package:pacta/src/open_capabilities/open_capabilities_access.dart';
import 'package:pacta/src/personal_memory/personal_memory_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_import_page.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_check_circle.dart';
import 'package:pacta/src/ui/pacta_page_header.dart';
import 'package:pacta/src/ui/pacta_popup_menu_button.dart';

import '../test/support/fake_auth_repository.dart';

/// 离线基线截图：只读本机 fixture，不写云、不读凭据。
const _dir = String.fromEnvironment(
  'UI_BASELINE_DIR',
  defaultValue: 'ui-baseline/current',
);

/// `matrix`：桌面端按 320/360/393/411/1280 × 亮暗 × 1.0/2.0 逐格截图；
/// `device`：移动端只按设备自身窗口截亮暗与两种字号。
const _mode = String.fromEnvironment(
  'UI_BASELINE_MODE',
  defaultValue: 'device',
);

const _seedTaskTitle = '阅读一章，留下三个要点';

const _pages = String.fromEnvironment(
  'UI_BASELINE_PAGES',
  defaultValue: 'focus,plan-goals,plan-calendar,my',
);

const _sizes = <Size>[
  Size(320, 568),
  Size(360, 800),
  Size(393, 873),
  Size(411, 731),
  Size(1280, 800),
];

class _FakeBaselineGrantRepository implements NationalFocusAiGrantRepository {
  _FakeBaselineGrantRepository(DateTime now)
    : _grants = [
        NationalFocusAiGrant(
          id: 'baseline-grant-1',
          label: 'Antigravity',
          agentPreset: 'antigravity',
          scope: NationalFocusAiScope.readWrite,
          tokenPrefix: 'pacta_mcp_ag...',
          createdAt: now.subtract(const Duration(days: 10)),
          expiresAt: now.add(const Duration(days: 20, hours: 2)),
          lastUsedAt: now.subtract(const Duration(days: 5)),
          memoryAccess: GrantMemoryAccess.readWrite,
        ),
        NationalFocusAiGrant(
          id: 'baseline-grant-2',
          label: '公司电脑',
          agentPreset: 'codex',
          scope: NationalFocusAiScope.read,
          tokenPrefix: 'pacta_mcp_cx...',
          createdAt: now.subtract(const Duration(days: 3)),
          expiresAt: now.add(const Duration(days: 6, hours: 14)),
          lastUsedAt: now.subtract(const Duration(hours: 2)),
          memoryAccess: GrantMemoryAccess.read,
        ),
        NationalFocusAiGrant(
          id: 'baseline-grant-3',
          label: 'Claude Code',
          agentPreset: 'claude_code',
          scope: NationalFocusAiScope.read,
          tokenPrefix: 'pacta_mcp_cc...',
          createdAt: now.subtract(const Duration(days: 2)),
          expiresAt: now.add(const Duration(days: 12)),
          lastUsedAt: now.subtract(const Duration(hours: 4)),
          memoryAccess: GrantMemoryAccess.read,
        ),
        NationalFocusAiGrant(
          id: 'baseline-grant-4',
          label: 'DSH',
          agentPreset: 'dsh',
          scope: NationalFocusAiScope.readWrite,
          tokenPrefix: 'pacta_mcp_ds...',
          createdAt: now.subtract(const Duration(days: 2)),
          expiresAt: now.add(const Duration(days: 9)),
          lastUsedAt: now.subtract(const Duration(hours: 6)),
          memoryAccess: GrantMemoryAccess.readWrite,
        ),
        NationalFocusAiGrant(
          id: 'baseline-grant-5',
          label: 'Cursor',
          agentPreset: 'cursor',
          scope: NationalFocusAiScope.read,
          tokenPrefix: 'pacta_mcp_cu...',
          createdAt: now.subtract(const Duration(days: 1)),
          expiresAt: now.add(const Duration(days: 7)),
          lastUsedAt: now.subtract(const Duration(days: 1)),
          memoryAccess: GrantMemoryAccess.none,
        ),
        NationalFocusAiGrant(
          id: 'baseline-grant-6',
          label: '自建 Agent',
          agentPreset: 'generic_http',
          scope: NationalFocusAiScope.readWrite,
          tokenPrefix: 'pacta_mcp_ht...',
          createdAt: now.subtract(const Duration(days: 1)),
          expiresAt: now.add(const Duration(days: 4)),
          lastUsedAt: now.subtract(const Duration(days: 2)),
          memoryAccess: GrantMemoryAccess.read,
        ),
      ],
      _auditLogs = [
        NationalFocusAiAuditLog(
          id: 'baseline-audit-1',
          grantId: 'baseline-grant-1',
          grantLabel: 'Antigravity',
          toolName: 'list_national_focus_failures',
          actionKind: 'read',
          summary: '查询失败记录 2025-12-02..2026-12-01',
          snapshotRevision: 45,
          createdAt: now.subtract(const Duration(days: 5)),
        ),
        NationalFocusAiAuditLog(
          id: 'baseline-audit-2',
          grantId: 'baseline-grant-1',
          grantLabel: 'Antigravity',
          toolName: 'update_national_focus_card',
          actionKind: 'write',
          summary: '更新国策卡「睡前断流」',
          snapshotRevision: 45,
          createdAt: now.subtract(const Duration(days: 5)),
        ),
        NationalFocusAiAuditLog(
          id: 'baseline-audit-3',
          grantId: 'baseline-grant-1',
          grantLabel: 'Antigravity',
          toolName: 'mutate_personal_memory',
          actionKind: 'write',
          summary: '写入个人记忆（条目 3 条：低能量日；早晨精力最好；信息流灰区）',
          snapshotRevision: 45,
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        NationalFocusAiAuditLog(
          id: 'baseline-audit-legacy',
          grantId: 'baseline-grant-1',
          grantLabel: 'Antigravity',
          toolName: 'mutate_personal_memory',
          actionKind: 'write',
          summary: '写入个人记忆（条目 2 条：早晨、晚间作息、低能量、社交后恢复）',
          snapshotRevision: 45,
          createdAt: now.subtract(const Duration(days: 1, hours: 2)),
        ),
        NationalFocusAiAuditLog(
          id: 'baseline-audit-4',
          grantId: 'baseline-grant-1',
          grantLabel: 'Antigravity',
          toolName: 'batch_mutate_national_focus',
          actionKind: 'write',
          summary: '批量修改国策（3 项）：创建国策卡「频道净化」；更新国策卡「源头取关」；设为根节点「起身离场」',
          snapshotRevision: 44,
          createdAt: now.subtract(const Duration(days: 2)),
        ),
      ];

  final List<NationalFocusAiGrant> _grants;
  final List<NationalFocusAiAuditLog> _auditLogs;

  @override
  Future<List<NationalFocusAiGrant>> listMyGrants() async => _grants;

  @override
  Future<List<NationalFocusAiAuditLog>> listRecentAuditLogs({
    int limit = 20,
  }) async => _auditLogs.take(limit).toList();

  @override
  Future<CreatedNationalFocusAiGrant> createGrant({
    required String label,
    required NationalFocusAiScope scope,
    Duration? ttl,
    String? agentPreset,
    GrantMemoryAccess memoryAccess = GrantMemoryAccess.none,
    bool allowQueryToken = false,
  }) => throw UnimplementedError();

  @override
  Future<NationalFocusAiGrant> setMemoryAccess(
    String grantId,
    GrantMemoryAccess access,
  ) => throw UnimplementedError();

  @override
  Future<NationalFocusAiGrant> renameGrant(String grantId, String label) =>
      throw UnimplementedError();

  @override
  Future<NationalFocusAiGrant> extendLease(
    String grantId,
    GrantLeaseExtension extension,
  ) => throw UnimplementedError();

  @override
  Future<NationalFocusAiGrant> setScheduleAccess(
    String grantId,
    GrantScheduleAccess access,
  ) => throw UnimplementedError();

  @override
  Future<void> revokeGrant(String grantId) async {}

  @override
  Future<void> deleteGrant(String grantId) async {}

  @override
  Future<int> clearExpiredGrants() async => 0;

  @override
  Future<int> revokeAllGrants() async => 0;
}

/// 个人记忆的基线替身：内存状态可在「有内容 / 空内容」间切换，写入（保存、
/// 回退、清空）可按需抛 [PersonalMemoryOfflineError]；读取与历史始终成功。
///
/// 截图只需要两种页面状态与一种错误态，所以这里不模拟网络与只读缓存，避免
/// 替身行为比真实仓储更难判读。
class _FakePersonalMemoryRepository implements PersonalMemoryRepository {
  _FakePersonalMemoryRepository() : memory = _populatedPersonalMemory();

  PersonalMemory memory;

  /// true 时 [save]、[rollback] 与 [clearAll] 都抛离线错误。
  bool failWrites = false;

  static final DateTime _fixtureTime = DateTime.utc(2026, 12, 5, 9);

  static final List<PersonalMemoryHistorySummary> _history = [
    PersonalMemoryHistorySummary(
      revision: 3,
      source: 'app',
      changeSummary: 'App 端更新核心摘要与 3 条主题记忆',
      entryCount: 3,
      createdAt: DateTime.utc(2026, 12, 5, 9),
    ),
    PersonalMemoryHistorySummary(
      revision: 2,
      source: 'mcp',
      changeSummary: 'MCP 连接写入「低能量日」约束与阅读场景',
      entryCount: 2,
      createdAt: DateTime.utc(2026, 12, 4, 20, 10),
    ),
    PersonalMemoryHistorySummary(
      revision: 1,
      source: 'app',
      changeSummary: '首次建立核心摘要与首条约束',
      entryCount: 1,
      createdAt: DateTime.utc(2026, 12, 3, 9, 30),
    ),
  ];

  static PersonalMemoryHistoryVersion _historyVersion(int revision) {
    final summary = _history.firstWhere(
      (row) => row.revision == revision,
      orElse: () => _history.first,
    );
    final populated = _populatedPersonalMemory();
    return PersonalMemoryHistoryVersion(
      memory: PersonalMemory(
        revision: revision,
        updatedAt: summary.createdAt,
        coreSummary: revision >= 2 ? populated.coreSummary : '',
        entries: switch (revision) {
          3 => populated.entries,
          2 => populated.entries.take(2).toList(),
          _ => populated.entries.take(1).toList(),
        },
      ),
      source: summary.source,
      changeSummary: summary.changeSummary,
      createdAt: summary.createdAt,
    );
  }

  void _throwIfFailing() {
    if (failWrites) throw const PersonalMemoryOfflineError();
  }

  @override
  Future<PersonalMemorySnapshot> load() async =>
      PersonalMemorySnapshot(memory: memory, isCached: false);

  @override
  Future<PersonalMemorySnapshot> save({
    required int expectedRevision,
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  }) async {
    _throwIfFailing();
    memory = PersonalMemory(
      revision: expectedRevision + 1,
      updatedAt: _fixtureTime,
      coreSummary: coreSummary,
      entries: [
        for (final (index, entry) in entries.indexed)
          entry.id == null ? entry.copyWith(id: 'server-$index') : entry,
      ],
    );
    return PersonalMemorySnapshot(memory: memory, isCached: false);
  }

  @override
  Future<PersonalMemorySnapshot> rollback({
    required int revision,
    required int expectedRevision,
  }) async {
    _throwIfFailing();
    final version = _historyVersion(revision);
    memory = PersonalMemory(
      revision: expectedRevision + 1,
      updatedAt: _fixtureTime,
      coreSummary: version.memory.coreSummary,
      entries: version.memory.entries,
    );
    return PersonalMemorySnapshot(memory: memory, isCached: false);
  }

  @override
  Future<PersonalMemorySnapshot> clearAll({
    required int expectedRevision,
  }) async {
    _throwIfFailing();
    memory = PersonalMemory(
      revision: expectedRevision + 1,
      updatedAt: _fixtureTime,
      coreSummary: '',
      entries: const [],
    );
    return PersonalMemorySnapshot(memory: memory, isCached: false);
  }

  @override
  Future<List<PersonalMemoryHistorySummary>> listHistory({
    int limit = personalMemoryHistoryLimit,
  }) async => _history.take(limit).toList();

  @override
  Future<PersonalMemoryHistoryVersion> loadHistoryVersion(int revision) async =>
      _historyVersion(revision);
}

PersonalMemory _populatedPersonalMemory() => PersonalMemory(
  revision: 3,
  updatedAt: DateTime.utc(2026, 12, 5, 9),
  coreSummary: '作息：22:00 后进入低能量，不安排高强度建卡；上午 9–11 点是深度任务的黄金时段。',
  entries: [
    PersonalMemoryEntry(
      id: 'entry-1',
      title: '低能量日只保留最小动作',
      kind: PersonalMemoryKind.constraint,
      whenToRead: '为低谷日排计划时',
      content: '22:00 后只安排复盘、清理与明日第一步，不新建国策卡。',
      updatedAt: DateTime.utc(2026, 12, 5, 8),
    ),
    PersonalMemoryEntry(
      id: 'entry-2',
      title: '上午先做最难的一步',
      kind: PersonalMemoryKind.pattern,
      whenToRead: '安排深度任务时',
      content: '9–11 点先推进最难任务，会议与沟通集中到下午。',
      updatedAt: DateTime.utc(2026, 12, 4, 8),
    ),
    PersonalMemoryEntry(
      id: 'entry-3',
      title: '月底进入收尾节奏',
      kind: PersonalMemoryKind.phase,
      whenToRead: '每月最后一周做计划时',
      content: '这一周减少新目标，优先归档、复盘与下月铺垫。',
      updatedAt: DateTime.utc(2026, 12, 3, 8),
    ),
  ],
);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('四目的地亮暗与字号基线截图', (tester) async {
    const userId = 'ui-baseline-offline-fixture';
    final database = PactaDatabase(NativeDatabase.memory());
    final personalMemory = _FakePersonalMemoryRepository();
    var now = DateTime(2026, 11, 18, 9);
    final tasks = LocalTaskRepository(database: database, userId: userId);
    final focus = LocalFocusRepository(
      database: database,
      userId: userId,
      now: () => now,
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: userId,
      // 与其余 fixture 共用同一个注入时钟：国策检查点结算不能落到真实今天。
      now: () => now,
    );
    final signals = ChainSignalsRepository(database: database, userId: userId);
    final schedules = LocalScheduleRepository(
      database: database,
      userId: userId,
      now: () => now,
    );
    await signals.save(
      const ChainSignalTexts(
        focusMarker: '戴上耳机，坐到书桌前',
        appointmentTriggerSignal: '合上手机，倒一杯水',
      ),
    );
    await focus.createPrecedentRule(text: '允许短暂起身接水');
    await focus.createPrecedentRule(text: '允许查询与本次任务相关的资料');
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: '把重要的事情向前推进',
        classification: TaskClassification.regular,
      ),
    );
    final task = await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: _seedTaskTitle,
        classification: TaskClassification.regular,
        estimatedMinutes: 30,
      ),
    );
    await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '梳理明天的计划',
        classification: TaskClassification.regular,
        estimatedMinutes: 15,
      ),
    );
    // Phase 3：第二个目标带单行描述，与无描述的种子目标形成对照，收起态
    // 上下内边距与展开态头部末行间距在双端截图里都有真实样本。
    final weeklyGoal = await tasks.createGoal(
      const GoalDraft(
        title: '每周体能与休息',
        description: '保证作息与运动节奏',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.createTask(
      weeklyGoal.id,
      const TaskDraft(
        title: '慢跑 30 分钟',
        classification: TaskClassification.regular,
        estimatedMinutes: 30,
      ),
    );
    // Phase 5：两个置顶目标样本——单栏顶槽显示「置顶目标（2）」并完整展示
    // 两条置顶摘要，用于目检全角括号胶囊的光学居中；宽屏左栏同样列出两条。
    final reviewGoal = await tasks.createGoal(
      const GoalDraft(
        title: '每周复盘与下一步',
        description: '周五留出复盘时间',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.createTask(
      reviewGoal.id,
      const TaskDraft(
        title: '写下本周的三个观察',
        classification: TaskClassification.regular,
        estimatedMinutes: 20,
      ),
    );
    // 置顶顺序就是顶槽展示顺序：主目标第一、周目标第二；复盘目标保持未置顶。
    for (final pinnedGoal in [goal, weeklyGoal]) {
      await tasks.setGoalPinned(pinnedGoal.id, isPinned: true);
    }
    // Phase 4：11 月 12 日的一条 90 分钟已完成专注，正好落在 heat3 深绿档。
    // 它必须按时间顺序先结算，再进入 11 月 18 日的一批会话，这样看板月历
    // 上同时存在「深绿 + 带隔离光晕的珊瑚红细短杠」的真实样本。
    now = DateTime(2026, 11, 12, 8);
    await focus.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 90),
    );
    now = now.add(const Duration(minutes: 90));
    await focus.settleDueSessions();
    // Phase 5：11 月 17 日的精锐链时间轴样本——先完成一条（#1），再主动放弃
    // 一条并写明一句失败原因（断链）。11 月 18 日随后完成三条，历史因此回放
    // 成 #1 -> 断链 -> #1 -> #2 -> #3；最新一段没有被断，当前连击仍是 3。
    now = DateTime(2026, 11, 17, 8);
    await focus.startSession(
      taskId: task.id,
      mode: FocusChainMode.elite,
      duration: const Duration(minutes: 25),
    );
    now = now.add(const Duration(minutes: 25));
    await focus.settleDueSessions();
    final abandonedElite = await focus.startSession(
      taskId: task.id,
      mode: FocusChainMode.elite,
      duration: const Duration(minutes: 25),
    );
    now = now.add(const Duration(minutes: 5));
    await focus.abandonSession(
      sessionId: abandonedElite.id,
      failureReason: '被临时会议叫走，主动结束这一轮',
    );
    now = DateTime(2026, 11, 18, 9);
    for (final mode in [FocusChainMode.elite, FocusChainMode.regular]) {
      for (var round = 0; round < 3; round++) {
        await focus.startSession(
          taskId: task.id,
          mode: mode,
          duration: const Duration(minutes: 25),
        );
        now = now.add(const Duration(minutes: 25));
        await focus.settleDueSessions();
      }
    }
    final todaySchedule = await schedules.createSchedule(
      ScheduleDraft(
        title: '与设计评审对齐专注链层级',
        window: ScheduleWindow.timed(
          startsAt: DateTime(2026, 11, 18, 10),
          endsAt: DateTime(2026, 11, 18, 11),
        ),
        taskId: task.id,
      ),
    );
    await schedules.createSchedule(
      ScheduleDraft(
        title: '明天下午的复盘',
        window: ScheduleWindow.timed(
          startsAt: DateTime(2026, 11, 19, 10),
          endsAt: DateTime(2026, 11, 19, 11),
        ),
      ),
    );
    final completedSchedule = await schedules.createSchedule(
      ScheduleDraft(
        title: '已经完成的整理',
        window: ScheduleWindow.timed(
          startsAt: DateTime(2026, 11, 16, 10),
          endsAt: DateTime(2026, 11, 16, 11),
        ),
      ),
    );
    await schedules.setScheduleCompletion(
      completedSchedule.id,
      isCompleted: true,
    );
    // Phase 3：国策树样本——根节点点亮、子节点未点亮（即熄灭态），看板顶部
    // 因此显示「点亮 1 / 待确认 0 / 熄灭 1」，国策树页也有真实分支而不是空态
    // 引导。两张卡都在同一个检查点窗口内，不跨天结算。
    final rootNationalFocus = await tree.createCard(
      const NationalFocusCardDraft(
        name: '根国策',
        triggerCondition: '打开今天的待办清单',
        action: '坐到书桌前先写下今天的第一步。',
      ),
    );
    await tree.placeCard(cardId: rootNationalFocus.id, parentId: null);
    await tree.lightCard(rootNationalFocus.id);
    final childNationalFocus = await tree.createCard(
      const NationalFocusCardDraft(
        name: '开始前写第一步',
        triggerCondition: '每次开始专注之前',
        action: '先写下一句话的目标，再决定这件事是否值得 25 分钟。',
      ),
    );
    await tree.placeCard(
      cardId: childNationalFocus.id,
      parentId: rootNationalFocus.id,
    );
    // Phase 5：树上的第三张卡承载「已内化」——成功天数跨过 180 天门槛后，详细
    // 视图胶囊行出现「已内化」微标；同一画布里根节点靠更粗的等宽外框区分，
    // 卡片无顶部状态条、规则最多三行，熄灭子节点保留灰态。它保持点亮，所以看板
    // 顶部计数是「点亮 2 / 待确认 0 / 熄灭 1」：待确认仍为 0，顶槽默认页签
    // 不会被这张卡改写，单栏胶囊的两种页签都能各截一张。
    final internalizedNationalFocus = await tree.createCard(
      const NationalFocusCardDraft(
        name: '每天先复盘再开始',
        triggerCondition: '每天开始工作之前',
        action: '先用五分钟写下昨天的复盘，再决定今天的第一件事。',
      ),
    );
    await tree.placeCard(
      cardId: internalizedNationalFocus.id,
      parentId: rootNationalFocus.id,
    );
    await tree.lightCard(internalizedNationalFocus.id);
    // 成功天数只由真实推进写入；这里直接落到 180 天门槛，让「已内化」微标与
    // 180 天连击在同一张真实卡片上同时可见（详细视图两行规则照常渲染）。
    await (database.update(database.localNationalFocusCards)
          ..where((row) => row.userId.equals(userId))
          ..where((row) => row.id.equals(internalizedNationalFocus.id)))
        .write(
          LocalNationalFocusCardsCompanion(
            state: Value(NationalFocusCardState.lit.storageValue),
            successfulDays: const Value(180),
            currentConsecutiveDays: const Value(180),
            bestConsecutiveDays: const Value(180),
          ),
        );
    // Phase 4：三条已回顾（reviewedAt 非空）的历史国策失败记录，检查点落在
    // 11 月 12 / 14 / 16 日（04:00Z = 上海当天 12:00，与看板按账号时区归日
    // 的规则一致）。字段与 LocalNationalFocusFailures 完全一一对应，树快照
    // 与 _failureFromRow 的读取顺序一致；reviewedAt 已回填，所以真实设备
    // 看板截图不会出现顶栏「待回顾」提醒。配合上面的 90 分钟会话，同一张
    // 月历上可以同时目检 5 种格态。
    final childSnapshot = jsonEncode({
      'cards': [
        <String, Object?>{
          'id': childNationalFocus.id,
          'name': '开始前写第一步',
          'triggerCondition': '每次开始专注之前',
          'action': '先写下一句话的目标，再决定这件事是否值得 25 分钟。',
          'effectiveTriggerCondition': '每次开始专注之前',
          'effectiveAction': '先写下一句话的目标，再决定这件事是否值得 25 分钟。',
          'activeStrengtheningLevel': 0,
          'iconKey': null,
          'scope': null,
          'exceptionNotes': null,
          'isInTree': true,
          'parentId': rootNationalFocus.id,
          'groupId': null,
          'parentGroupId': null,
          'state': NationalFocusCardState.pendingTodayConfirmation.storageValue,
          'successfulDays': 0,
          'currentConsecutiveDays': 0,
          'bestConsecutiveDays': 0,
          'maintenanceCycleStarted': true,
          'failureReason': null,
          'cascadeSourceCardId': null,
          'cascadeSourceGroupId': null,
          'cascadePriorState': null,
          'failureSourceCardId': null,
          'createdAt': childNationalFocus.createdAt.toUtc().toIso8601String(),
          'updatedAt': childNationalFocus.updatedAt.toUtc().toIso8601String(),
        },
      ],
      'groups': <Object?>[],
    });
    for (final day in const [12, 14, 16]) {
      await database
          .into(database.localNationalFocusFailures)
          .insert(
            LocalNationalFocusFailuresCompanion.insert(
              userId: userId,
              id: 'ui-baseline-failure-202611$day',
              batchId: 'ui-baseline-batch-202611$day',
              cardId: childNationalFocus.id,
              checkpointAt: DateTime.utc(2026, 11, day, 4),
              cause: NationalFocusFailureCause.missedConfirmation.storageValue,
              failureReason: const Value(null),
              sharedExplanation: const Value(null),
              treeSnapshot: childSnapshot,
              reviewedAt: Value(now),
            ),
          );
    }
    // 同一检查点再加两条：11 月 12 日共有 3 条失败，用于目检精确条数
    // 徽章、前两条直出与「展开其余 N 条」的折叠状态。
    for (final variant in const [2, 3]) {
      await database
          .into(database.localNationalFocusFailures)
          .insert(
            LocalNationalFocusFailuresCompanion.insert(
              userId: userId,
              id: 'ui-baseline-failure-20261112-$variant',
              batchId: 'ui-baseline-batch-20261112',
              cardId: childNationalFocus.id,
              checkpointAt: DateTime.utc(2026, 11, 12, 4),
              cause: NationalFocusFailureCause.missedConfirmation.storageValue,
              failureReason: const Value(null),
              sharedExplanation: const Value(null),
              treeSnapshot: childSnapshot,
              reviewedAt: Value(now),
            ),
          );
    }

    final boundaryKey = GlobalKey();
    var androidSurfaceReady = false;
    Future<void> shot(String name) async {
      if (Platform.isAndroid) {
        if (!androidSurfaceReady) {
          await binding.convertFlutterSurfaceToImage();
          await tester.pump();
          androidSurfaceReady = true;
        }
        await binding.takeScreenshot(name);
      } else {
        final object = boundaryKey.currentContext?.findRenderObject();
        if (object is! RenderRepaintBoundary) {
          fail('screenshot "$name": repaint boundary not found');
        }
        final image = await object.toImage(
          pixelRatio: tester.view.devicePixelRatio,
        );
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        if (data == null) fail('screenshot "$name": PNG encoding failed');
        final directory = Directory('build/ui-layout-evidence/$_dir');
        await directory.create(recursive: true);
        final file = File('${directory.path}/$name.png');
        if (await file.exists()) {
          fail('screenshot "$name": refusing to overwrite');
        }
        await file.writeAsBytes(data.buffer.asUint8List());
      }
      print('[ui-baseline] shot=$name dir=$_dir');
    }

    // 桌面窗口被遮挡时 pumpAndSettle 可能等不到新帧；固定推进两帧更稳。
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
    }

    Future<void> openDestination(String label) async {
      final bar = find.byType(NavigationBar);
      final rail = find.byType(NavigationRail);
      final host = bar.evaluate().isNotEmpty ? bar : rail;
      await tester.tap(find.descendant(of: host, matching: find.text(label)));
      await settle();
    }

    /// 零时长滚动到目标：不等待动画帧，避免桌面窗口被遮挡时 pump 卡住。
    Future<void> reveal(Finder finder) async {
      await Scrollable.ensureVisible(
        tester.element(finder),
        duration: Duration.zero,
      );
      await settle();
    }

    Future<void> tapDay(String ymd) async {
      final finder = find.byKey(ValueKey('plan-day-$ymd'));
      await reveal(finder);
      await tester.tap(finder);
      await settle();
    }

    Future<void> resetCalendarScroll() async {
      await reveal(find.byKey(const ValueKey('plan-month-label')));
    }

    /// 有限次轮询等待：真实设备上的平台通道（视图偏好、设备通知权限）、路由
    /// 动画与数据流都是异步的，桌面窗口被遮挡时又不能用 pumpAndSettle。超时
    /// 直接按截图契约失败，绝不静默跳过让基线缺口混过去。
    Future<void> waitFor(Finder finder, {required String reason}) async {
      for (var attempt = 0; attempt < 40; attempt++) {
        if (finder.evaluate().isNotEmpty) return;
        await tester.pump(const Duration(milliseconds: 80));
      }
      expect(finder, findsWidgets, reason: reason);
    }

    /// 等瞬时提示消失（例如「正在更新视图…」），过渡态不写进基线。
    Future<void> waitUntilGone(Finder finder) async {
      for (var attempt = 0; attempt < 40; attempt++) {
        if (finder.evaluate().isEmpty) return;
        await tester.pump(const Duration(milliseconds: 80));
      }
    }

    /// 等到加载菊花消失、[content] 已经渲染：Android 真机上隔离库的异步
    /// 读取晚于桌面，固定 350ms 会截到 CircularProgressIndicator。最多轮询
    /// 5 秒，超时按截图契约失败，绝不把加载态悄悄写进基线。
    Future<void> waitUntilLoaded(
      Finder content, {
      required String reason,
    }) async {
      for (var attempt = 0; attempt < 50; attempt++) {
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty &&
            content.evaluate().isNotEmpty) {
          return;
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.byType(CircularProgressIndicator),
        findsNothing,
        reason: reason,
      );
      expect(content, findsWidgets, reason: reason);
    }

    /// 目标可能还在懒加载列表的可视区外（尚未构建）：先按页滚到它出现，
    /// 再交给 [reveal] 揭示到视口。绝不以「找不到」静默跳过截图状态。
    Future<void> revealInList(Finder page, Finder target) async {
      if (target.evaluate().isEmpty) {
        final scrollable = find.descendant(
          of: page,
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          target,
          240,
          scrollable: scrollable.first,
          maxScrolls: 30,
        );
      }
      await reveal(target);
    }

    /// 把包含 [descendant] 的滚动容器拉回顶部。
    ///
    /// 五个目的地由 IndexedStack 常驻，切换目的地不会重置各页自己的滚动
    /// 位置：进过二级页再回来时必须显式复位，否则矩阵下一轮的同名截图会带
    /// 上上一轮的偏移。
    Future<void> scrollToTop(Finder descendant) async {
      final scrollable = find.ancestor(
        of: descendant,
        matching: find.byType(Scrollable),
      );
      if (scrollable.evaluate().isEmpty) return;
      final state = tester.state<ScrollableState>(scrollable.first);
      if (state.position.pixels == state.position.minScrollExtent) return;
      state.position.jumpTo(state.position.minScrollExtent);
      await settle();
    }

    /// 专注历史正文：有记录时是链式时间轴，没有记录时是空态；两者都算
    /// 「页面已加载完成」，加载菊花不在此列。
    Finder historyContent() => find.byWidgetPredicate((widget) {
      final key = widget.key;
      if (key is! ValueKey<String>) return false;
      return key.value == 'focus-history-timeline' ||
          key.value == 'focus-history-empty';
    });

    /// 国策树节点：简洁视图是 national-focus-node-*，详细视图是
    /// national-focus-card-*，两种都算「树已渲染」。
    Finder nationalTreeNode() => find.byWidgetPredicate((widget) {
      final key = widget.key;
      if (key is! ValueKey<String>) return false;
      return key.value.startsWith('national-focus-node-') ||
          key.value.startsWith('national-focus-card-');
    });

    /// 国策视图偏好菜单：整个应用只有国策树页有 PactaPopupMenuButton<bool>，
    /// 这里仍按页面收敛，避免以后别的页面加同类菜单时取到错误的那个。
    Finder nationalViewMenu() => find.descendant(
      of: find.byType(NationalFocusTreePage),
      matching: find.byType(PactaPopupMenuButton<bool>),
    );

    Finder nationalViewLabel(String label) =>
        find.descendant(of: nationalViewMenu(), matching: find.text(label));

    Future<void> captureAll(String suffix) async {
      final wanted = _pages.split(',').map((page) => page.trim()).toSet();
      const known = {
        'focus',
        'plan-goals',
        'plan-calendar',
        'my',
        'personal-memory',
        'national',
        'board',
      };
      final unknown = wanted.difference(known);
      if (unknown.isNotEmpty) {
        fail('UI_BASELINE_PAGES 含未知页面：${unknown.join(', ')}');
      }
      if (wanted.contains('focus')) {
        await openDestination('专注链');
        await shot('focus-$suffix');
        if (suffix.endsWith('-s1.0')) {
          // Phase 5：专注历史的链式时间轴必须单独成基线——11 月 17 日的
          // #1 -> 断链 与 11 月 18 日的 #1 -> #2 -> #3 在同一条链上回放。
          // 只在 1x 字号追加，2x 不重复膨胀；截完立刻 pop 回专注链。
          final historyEntry = find.byKey(
            const ValueKey('focus-history-entry'),
          );
          await reveal(historyEntry);
          await tester.tap(historyEntry);
          await settle();
          await waitFor(
            find.byType(FocusHistoryPage),
            reason: '点「历史」应进入《专注历史》，截图不得静默跳过',
          );
          await waitUntilLoaded(
            historyContent(),
            reason: '《专注历史》应完成加载并回放出链式时间轴或空态',
          );
          await settle();
          await shot('focus-history-$suffix');
          Navigator.of(tester.element(find.byType(FocusHistoryPage))).pop();
          await settle();
          expect(
            find.byType(FocusHistoryPage),
            findsNothing,
            reason: '截完必须干净返回专注链，矩阵下一轮不得停在历史页',
          );
        }
      }
      if (wanted.contains('plan-goals') || wanted.contains('plan-calendar')) {
        await openDestination('计划');
        if (wanted.contains('plan-goals')) {
          await shot('plan-goals-$suffix');
          final taskTile = find
              .ancestor(
                of: find.text(_seedTaskTitle),
                matching: find.byType(ListTile),
              )
              .first;
          final taskCheck = find.descendant(
            of: taskTile,
            matching: find.byType(PactaCheckCircle),
          );
          await reveal(taskCheck);
          await tester.tap(taskCheck);
          await settle();
          await shot('plan-goals-checked-$suffix');
          await tester.tap(taskCheck);
          await settle();
          // Phase 3：第二个目标带单行描述——收起后上下内边距严格对称，头部
          // 末行到首条任务的间距与无描述目标一致。独立后缀，不覆盖既有基线。
          final weeklyHeader = find.byKey(
            ValueKey('goal-header-${weeklyGoal.id}'),
          );
          await reveal(weeklyHeader);
          await tester.tap(weeklyHeader);
          await settle();
          await shot('plan-goals-collapsed-$suffix');
          await tester.tap(weeklyHeader);
          await settle();
          await reveal(find.byType(PactaPageHeader));
        }
        if (wanted.contains('plan-calendar')) {
          await tester.tap(find.text('日历'));
          await settle();
          await shot('plan-calendar-$suffix');
          final scheduleTile = find.byKey(
            ValueKey('schedule-${todaySchedule.id}'),
          );
          expect(
            scheduleTile,
            findsOneWidget,
            reason: '计划日历应显示今日种子安排，截图不得静默跳过',
          );
          final scheduleCheck = find.descendant(
            of: scheduleTile,
            matching: find.byType(PactaCheckCircle),
          );
          await reveal(scheduleCheck);
          await shot('plan-calendar-schedule-unchecked-$suffix');
          await tester.tap(scheduleCheck);
          await settle();
          await shot('plan-calendar-schedule-checked-$suffix');
          await tester.tap(scheduleCheck);
          await settle();
          // 有安排=黄、全部完成=绿、选中=蓝；选中日 20 无安排，让 16/18/19
          // 的状态同时出现。
          await tapDay('2026-11-20');
          await shot('plan-calendar-day-states-$suffix');
          await tapDay('2026-11-19');
          await shot('plan-calendar-selected-plan-$suffix');
          await tapDay('2026-11-21');
          await shot('plan-calendar-no-plans-$suffix');
          // 选中态移开后，今日只剩描边：两种状态必须仍可分辨。
          await tapDay('2026-11-01');
          await shot('plan-calendar-today-outline-$suffix');
          // 上一个月：10 月是法定节假日最密集的一个月，放假日底色要能判读。
          await reveal(find.byIcon(Icons.chevron_left));
          await tester.tap(find.byIcon(Icons.chevron_left));
          await settle();
          await shot('plan-calendar-holiday-$suffix');
          await reveal(find.byIcon(Icons.chevron_right));
          await tester.tap(find.byIcon(Icons.chevron_right));
          await settle();
          await tapDay('2026-11-18');
          await resetCalendarScroll();
          await tester.tap(find.text('目标'));
          await settle();
        }
      }
      if (wanted.contains('my')) {
        await openDestination('我的');
        await shot('my-$suffix');
        if (suffix.endsWith('-s1.0')) {
          // Phase 5：《通知与设备权限》是设备级设置面，独立截图后干净返回，
          // 并把《我的》滚回顶部，后面的目的地切换与下一轮矩阵都不带偏移。
          final entry = find.text('通知与设备权限');
          await reveal(entry);
          await tester.tap(entry);
          await settle();
          await waitFor(
            find.byType(FocusNotificationSettingsPage),
            reason: '点「通知与设备权限」应进入设备级设置页',
          );
          await waitFor(find.text('后台运行与系统权限'), reason: '设备级设置页应完成权限读取并渲染分组');
          await waitUntilLoaded(
            find.text('后台运行与系统权限'),
            reason: '设备级设置页应完成权限读取，不得截到加载中状态',
          );
          await settle();
          await shot('notifications-$suffix');
          // 系统日历导入来源页：设备权限状态、说明与导入入口。
          final calendarSources = find.byKey(
            const Key('open-calendar-sources'),
          );
          await reveal(calendarSources);
          await tester.tap(calendarSources);
          await settle();
          await waitFor(
            find.byType(SystemCalendarImportPage),
            reason: '点系统日历导入应进入来源页',
          );
          await settle();
          await shot('system-calendar-import-$suffix');
          Navigator.of(tester.element(find.byType(SystemCalendarImportPage)))
              .pop();
          await settle();
          await waitFor(
            find.byType(FocusNotificationSettingsPage),
            reason: '截完系统日历导入应回到设备级设置页',
          );
          Navigator.of(
            tester.element(find.byType(FocusNotificationSettingsPage)),
          ).pop();
          await settle();
          expect(
            find.byType(FocusNotificationSettingsPage),
            findsNothing,
            reason: '截完必须干净返回《我的》',
          );
          await scrollToTop(find.text('通知与设备权限'));
        }
      }
      if (wanted.contains('personal-memory')) {
        if (suffix.endsWith('-s1.0')) {
          // 个人记忆入口位于「我的 → 开放能力」页内：先进入能力页，等入口卡
          // 读取完摘要，再截图并进入《个人记忆》。只在 1x 字号追加，避免
          // 同一组设备状态在 2x 字号下重复膨胀。
          await openDestination('我的');
          final capabilitiesEntry = find.byKey(
            const ValueKey('national-focus-ai-entry'),
          );
          await reveal(capabilitiesEntry);
          await tester.tap(capabilitiesEntry);
          await settle();
          await waitFor(
            find.byKey(const ValueKey('national-focus-ai-analysis-page')),
            reason: '点「开放能力」应进入能力管理页，截图不得静默跳过',
          );
          await waitUntilLoaded(
            find.text('Antigravity'),
            reason: '开放能力页应完成已授权连接读取',
          );
          final memoryEntry = find.byKey(
            const ValueKey('personal-memory-entry'),
          );
          await shot('my-open-capabilities-top-$suffix');
          await tester.tap(
            find.byKey(const ValueKey('national-focus-ai-builtin-skills')),
          );
          await settle();
          await waitFor(
            find.byKey(
              const ValueKey('national-focus-ai-builtin-skills-dialog'),
            ),
            reason: '点顶卡「内置技能」应弹出技能说明对话框',
          );
          await shot('my-open-capabilities-skills-dialog-$suffix');
          await tester.tap(find.text('知道了'));
          await settle();
          final capabilitiesPage = find.byKey(
            const ValueKey('national-focus-ai-analysis-page'),
          );
          await revealInList(capabilitiesPage, find.text('自建 Agent'));
          await shot('my-open-capabilities-clients-$suffix');
          await revealInList(
            capabilitiesPage,
            find.textContaining('查询失败记录（2025-12-02 至 2026-12-01）'),
          );
          await shot('my-open-capabilities-audit-collapsed-$suffix');
          final memoryWriteLog = find.byKey(
            const ValueKey('national-focus-ai-audit-baseline-audit-3'),
          );
          await revealInList(capabilitiesPage, memoryWriteLog);
          await tester.tap(memoryWriteLog);
          await settle();
          await shot('my-open-capabilities-log-expanded-$suffix');
          await tester.tap(memoryWriteLog);
          await settle();
          final legacyMemoryWriteLog = find.byKey(
            const ValueKey('national-focus-ai-audit-baseline-audit-legacy'),
          );
          await revealInList(capabilitiesPage, legacyMemoryWriteLog);
          await tester.tap(legacyMemoryWriteLog);
          await settle();
          await shot('my-open-capabilities-log-legacy-unnumbered-$suffix');
          await tester.tap(legacyMemoryWriteLog);
          await settle();
          await revealInList(capabilitiesPage, memoryEntry);
          await waitFor(
            find.textContaining('已设置核心摘要'),
            reason: '入口卡应完成摘要读取并展示核心摘要状态与条目数',
          );
          await shot('my-personal-memory-entry-$suffix');
          await tester.tap(memoryEntry);
          await settle();
          await waitFor(
            find.byKey(const ValueKey('personal-memory-page')),
            reason: '点「个人记忆」应进入《个人记忆》',
          );
          await waitUntilLoaded(
            find.byKey(const ValueKey('personal-memory-core-summary')),
            reason: '《个人记忆》应完成加载并展示核心摘要与主题条目',
          );
          await settle();
          await shot('personal-memory-populated-$suffix');

          final coreSummaryCard = find.byKey(
            const ValueKey('personal-memory-core-summary'),
          );
          await revealInList(
            find.byKey(const ValueKey('personal-memory-page')),
            coreSummaryCard,
          );
          await tester.tap(coreSummaryCard);
          await settle();
          await waitFor(
            find.byKey(const ValueKey('personal-memory-core-summary-field')),
            reason: '点核心摘要卡应进入编辑页',
          );
          expect(
            find.byKey(const ValueKey('personal-memory-save')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('personal-memory-core-summary-count')),
            findsOneWidget,
          );
          await shot('core-summary-editor-$suffix');
          Navigator.of(
            tester.element(
              find.byKey(const ValueKey('personal-memory-core-summary-field')),
            ),
          ).pop();
          await settle();
          await waitUntilLoaded(
            find.byKey(const ValueKey('personal-memory-core-summary')),
            reason: '返回《个人记忆》后应重新展示核心摘要',
          );

          // 顶栏「历史版本」：列表 → 首条版本的只读预览，逐屏截图后原路返回。
          await tester.tap(
            find.byKey(const ValueKey('personal-memory-history-entry')),
          );
          await settle();
          await waitFor(
            find.byKey(const ValueKey('personal-memory-history-page')),
            reason: '点顶栏历史入口应进入《历史版本》',
          );
          await waitUntilLoaded(
            find.byKey(const ValueKey('personal-memory-history-list')),
            reason: '《历史版本》应完成加载并列出 3 条版本记录',
          );
          await settle();
          await shot('personal-memory-history-$suffix');
          final firstVersion = find.byKey(
            const ValueKey('personal-memory-history-version-3'),
          );
          await reveal(firstVersion);
          await tester.tap(firstVersion);
          await settle();
          await waitFor(
            find.byKey(
              const ValueKey('personal-memory-history-preview-summary'),
            ),
            reason: '点首条版本应进入只读预览并展示核心摘要',
          );
          await waitUntilLoaded(
            find.byKey(
              const ValueKey('personal-memory-history-preview-summary'),
            ),
            reason: '版本预览应完成加载，不得截到加载菊花',
          );
          await settle();
          await shot('personal-memory-history-preview-$suffix');
          Navigator.of(
            tester.element(
              find.byKey(const ValueKey('personal-memory-history-preview')),
            ),
          ).pop();
          await settle();
          expect(
            find.byKey(const ValueKey('personal-memory-history-page')),
            findsOneWidget,
            reason: '截完预览应干净返回《历史版本》',
          );
          Navigator.of(
            tester.element(
              find.byKey(const ValueKey('personal-memory-history-page')),
            ),
          ).pop();
          await settle();
          await waitUntilLoaded(
            find.byKey(const ValueKey('personal-memory-core-summary')),
            reason: '返回《个人记忆》后应以最新内容完成刷新',
          );

          // 危险区两步确认：第一张说明影响，第二张是真正的破坏性按钮。
          final clearTile = find.byKey(
            const ValueKey('personal-memory-clear-all'),
          );
          await revealInList(
            find.byKey(const ValueKey('personal-memory-page')),
            clearTile,
          );
          await tester.tap(clearTile);
          await settle();
          await waitFor(find.text('清空全部个人记忆？'), reason: '危险区应弹出第一步清空确认');
          await shot('personal-memory-clear-all-dialog-1-$suffix');
          await tester.tap(
            find.byKey(const ValueKey('personal-memory-clear-all-continue')),
          );
          await settle();
          await waitFor(find.text('确认清空全部个人记忆'), reason: '第一步继续后应弹出最终清空确认');
          await shot('personal-memory-clear-all-dialog-2-$suffix');
          await tester.tap(find.text('取消'));
          await settle();
          await waitFor(clearTile, reason: '取消后应回到《个人记忆》且内容不变');

          // 空态：替身切成 revision+1 的空内容，刷新后截取引导卡片。
          personalMemory.memory = PersonalMemory(
            revision: 4,
            updatedAt: DateTime.utc(2026, 12, 6, 9),
            coreSummary: '',
            entries: const [],
          );
          await tester.tap(
            find.byKey(const ValueKey('personal-memory-refresh')),
          );
          await settle();
          await waitUntilLoaded(
            find.byKey(const ValueKey('personal-memory-copy-prompt')),
            reason: '刷新为空内容后应展示「还没有个人记忆」的空态引导',
          );
          await settle();
          await shot('personal-memory-empty-$suffix');

          // 离线删除：恢复有内容态，进入首条编辑器，替身拦截保存后截错误。
          personalMemory.memory = _populatedPersonalMemory();
          await tester.tap(
            find.byKey(const ValueKey('personal-memory-refresh')),
          );
          await settle();
          await waitUntilLoaded(
            find.byKey(const ValueKey('personal-memory-core-summary')),
            reason: '恢复有内容后应重新展示核心摘要与条目',
          );
          final firstEntry = find.byKey(
            const ValueKey('personal-memory-entry-row-entry-1'),
          );
          await revealInList(
            find.byKey(const ValueKey('personal-memory-page')),
            firstEntry,
          );
          await tester.tap(firstEntry);
          await settle();
          await waitFor(
            find.byKey(const ValueKey('personal-memory-entry-editor')),
            reason: '点首条主题应进入条目编辑页',
          );
          personalMemory.failWrites = true;
          await tester.tap(
            find.byKey(const ValueKey('personal-memory-entry-delete')),
          );
          await settle();
          await waitFor(find.text('确认删除'), reason: '删除前应出现确认对话框');
          await tester.tap(find.text('确认删除'));
          await settle();
          await revealInList(
            find.byKey(const ValueKey('personal-memory-entry-editor')),
            find.textContaining('删除条目需要联网'),
          );
          await waitFor(
            find.textContaining('删除条目需要联网'),
            reason: '离线删除失败应在编辑页保留并提示',
          );
          await reveal(find.textContaining('删除条目需要联网'));
          await settle();
          await shot('personal-memory-delete-offline-$suffix');
          personalMemory.failWrites = false;
          Navigator.of(
            tester.element(
              find.byKey(const ValueKey('personal-memory-entry-editor')),
            ),
          ).pop();
          await settle();

          // 回到《我的》顶部，后续目的地与下一轮矩阵都不带二级页或滚动偏移。
          Navigator.of(
            tester.element(find.byKey(const ValueKey('personal-memory-page'))),
          ).pop();
          await settle();
          await waitFor(
            find.byKey(const ValueKey('national-focus-ai-analysis-page')),
            reason: '返回后应回到「开放能力」',
          );
          Navigator.of(
            tester.element(
              find.byKey(const ValueKey('national-focus-ai-analysis-page')),
            ),
          ).pop();
          await settle();
          expect(
            find.byKey(const ValueKey('national-focus-ai-analysis-page')),
            findsNothing,
            reason: '个人记忆截图组结束后应干净返回《我的》',
          );
          await scrollToTop(
            find.byKey(const ValueKey('national-focus-ai-entry')),
          );
        }
      }
      if (wanted.contains('national')) {
        await openDestination('国策树');
        await waitFor(
          nationalTreeNode(),
          reason: '国策树应渲染真实节点（根 / 熄灭 / 已内化），不得截成空态',
        );
        await shot('national-$suffix');
        if (suffix.endsWith('-s1.0')) {
          // 默认是简洁视图，详细视图的根徽标、3dp 状态色条与恒两行国策规则
          // 需要一张独立基线。亮暗两轮都跑；离开前把偏好切回进入时的状态，
          // s2.0 与下一轮矩阵因此不会继承详细视图。
          final menu = nationalViewMenu();
          await reveal(menu);
          // 弹层有自己的过渡动画：先让菜单完全展开，再点目标项，绝不在动画
          // 中间点到相邻项。
          Future<void> selectView(String label) async {
            // 偏好读写期间菜单是禁用态：先等「正在更新视图…」消失，再展开。
            await waitUntilGone(find.text('正在更新视图…'));
            await tester.tap(menu);
            await settle();
            await tester.pump(const Duration(milliseconds: 300));
            await waitFor(find.text(label), reason: '国策视图菜单应展开并给出「$label」项');
            await tester.tap(find.text(label).last);
            await settle();
          }

          final startedDetailed = nationalViewLabel('详细视图')
              .evaluate()
              .isNotEmpty;
          if (!startedDetailed) {
            await selectView('详细视图');
          }
          await waitFor(nationalViewLabel('详细视图'), reason: '国策树应切到详细视图');
          await waitUntilGone(find.text('正在更新视图…'));
          await waitFor(
            nationalViewLabel('详细视图'),
            reason: '国策视图偏好写入完成后详细视图应保持选中',
          );
          await shot('national-detailed-$suffix');
          if (!startedDetailed) {
            await selectView('简洁视图');
            await waitFor(
              nationalViewLabel('简洁视图'),
              reason: '离开前应恢复简洁视图偏好，避免污染后续轮次',
            );
            await waitUntilGone(find.text('正在更新视图…'));
          }
        }
      }
      if (wanted.contains('board')) {
        await openDestination('看板');
        await waitFor(
          find.byKey(const ValueKey('board-focus-national-card')),
          reason: '看板融合卡应渲染，截图不得静默跳过',
        );
        await shot('board-$suffix');
        if (suffix.endsWith('-s1.0')) {
          // 单栏顶槽的胶囊切换栏只在有置顶目标（或目标读取失败）时出现；
          // 宽屏两栏把置顶目标交给左栏摘要，顶槽没有胶囊，直接跳过。
          final statusPill = find.byKey(
            const ValueKey('board-top-slot-status'),
          );
          final pinnedPill = find.byKey(
            const ValueKey('board-top-slot-pinned'),
          );
          final hasTopSlotSwitch =
              statusPill.evaluate().isNotEmpty &&
              pinnedPill.evaluate().isNotEmpty;
          // 顶槽默认页签：今日待确认数为 0 时默认展示置顶目标，否则国策状态。
          // 截完按同一规则复位，矩阵下一轮的同名截图才不会串态。
          final defaultTab =
              find
                  .byKey(const ValueKey('board-today-national-focus'))
                  .evaluate()
                  .isNotEmpty
              ? 'status'
              : 'pinned';
          if (hasTopSlotSwitch) {
            await reveal(statusPill);
            await tester.tap(statusPill);
            await settle();
            await waitFor(find.text('今日国策状态'), reason: '国策状态页签应展示今日国策状态');
            // AnimatedSwitcher 退出后 AnimatedSize 还要单独收一轮，多等一帧
            // 才能截到最终高度，而不是过渡中的中间态。
            await settle();
            await shot('board-status-$suffix');
            await reveal(pinnedPill);
            await tester.tap(pinnedPill);
            await settle();
            await waitFor(
              find.byKey(ValueKey('board-pinned-goal-${weeklyGoal.id}')),
              reason: '两条置顶目标都应完整展示',
            );
            expect(
              find.text('置顶目标（2）'),
              findsOneWidget,
              reason: '顶槽胶囊使用两条置顶目标的全角计数',
            );
            expect(
              find.text('查看全部 3 个 →'),
              findsNothing,
              reason: '两条置顶目标不出现第三条出口',
            );
            await settle();
            await shot('board-pinned-$suffix');
          }
          // 11 月 12 日：90 分钟专注 + 历史国策失败记录。点日期格后顶槽切到
          // 「11月12日国策记录」，历史结论与今日实时状态可在同一张卡上对照。
          final pastDay = find.byKey(const ValueKey('board-focus-day-12'));
          await reveal(pastDay);
          await tester.tap(pastDay);
          await settle();
          await waitFor(
            find.text('11月12日国策记录'),
            reason: '点选 11 月 12 日后顶槽应显示当日国策记录',
          );
          await waitFor(find.text('3 条失败'), reason: '3 条历史失败记录应加载完成');
          await reveal(
            find.byKey(const ValueKey('board-today-national-focus')),
          );
          await settle();
          await shot('board-past-day-$suffix');
          // 3 条失败：先目检前两条直出与「展开其余 1 条」，再展开收起各一张。
          await tester.tap(
            find.byKey(const ValueKey('board-failure-details-toggle')),
          );
          await settle();
          await waitFor(find.text('收起'), reason: '展开后应出现「收起」入口');
          await shot('board-past-day-expanded-$suffix');
          await tester.tap(
            find.byKey(const ValueKey('board-failure-details-toggle')),
          );
          await settle();
          await waitFor(find.text('展开其余 1 条'), reason: '收起后应恢复折叠入口');

          // 11 月 14 日：只有 1 条失败，用于目检单条直出精确徽章。
          final oneFailureDay = find.byKey(
            const ValueKey('board-focus-day-14'),
          );
          await reveal(oneFailureDay);
          await tester.tap(oneFailureDay);
          await settle();
          await waitFor(
            find.text('11月14日国策记录'),
            reason: '点选 11 月 14 日后顶槽应显示当日国策记录',
          );
          await waitFor(find.text('1 条失败'), reason: '单条失败应显示精确徽章');
          await reveal(
            find.byKey(const ValueKey('board-today-national-focus')),
          );
          await settle();
          await shot('board-past-day-one-failure-$suffix');

          // 历史无失败日与未来日：两种诚实结论各留一张对照。
          final emptyPastDay = find.byKey(const ValueKey('board-focus-day-9'));
          await reveal(emptyPastDay);
          await tester.tap(emptyPastDay);
          await settle();
          await waitFor(find.text('当天无失败记录，历史状态未知'), reason: '历史无失败日必须显式显示未知');
          await reveal(
            find.byKey(const ValueKey('board-today-national-focus')),
          );
          await settle();
          await shot('board-history-none-$suffix');

          // 图例 + 日期详情：把日期详情顶到视口约三分之一处，热力图例仍
          // 留在同一张截图里，用于目检两行图例的左右对齐与箭头居中。
          await Scrollable.ensureVisible(
            tester.element(find.text('日期详情')),
            alignment: 0.35,
            duration: Duration.zero,
          );
          await settle();
          await shot('board-legend-detail-$suffix');

          final futureDay = find.byKey(const ValueKey('board-focus-day-20'));
          await reveal(futureDay);
          await tester.tap(futureDay);
          await settle();
          await waitFor(find.text('尚未到达结算时间'), reason: '未来日必须显示尚未到达结算时间');
          await reveal(
            find.byKey(const ValueKey('board-today-national-focus')),
          );
          await settle();
          await shot('board-future-$suffix');

          // 复位到今天：顶槽标题、日期详情与日格选中态都回到默认。
          final todayCell = find.byKey(const ValueKey('board-focus-day-18'));
          await reveal(todayCell);
          await tester.tap(todayCell);
          await settle();
          await waitFor(find.text('今日国策状态'), reason: '恢复今天后顶槽应回到今日国策状态');
          if (hasTopSlotSwitch && defaultTab == 'pinned') {
            await reveal(pinnedPill);
            await tester.tap(pinnedPill);
            await settle();
            await waitFor(
              find.byKey(ValueKey('board-pinned-goal-${weeklyGoal.id}')),
              reason: '复位到默认的置顶目标页签',
            );
          }
          // 日期详情：有效专注与只读安排两块 tonal 容器。
          await reveal(
            find.byKey(const ValueKey('board-focus-day-duration-panel')),
          );
          await settle();
          await shot('board-day-detail-$suffix');
          await scrollToTop(
            find.byKey(const ValueKey('board-focus-national-card')),
          );
        }
      }
    }

    try {
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: PactaApp(
            authRepository: FakeAuthRepository()..signedInUser = userId,
            displayClock: () => DateTime(2026, 11, 18, 9),
            taskRepositoryFactory: (_) => tasks,
            focusRepositoryFactory: (_) => focus,
            nationalFocusRepositoryFactory: (_) => tree,
            chainSignalsRepositoryFactory: (_) => signals,
            scheduleRepositoryFactory: (_) => schedules,
            nationalFocusMcpUrl:
                'https://pacta.example/functions/v1/national-focus-mcp/mcp',
            nationalFocusAiGrantRepositoryFactory: (_) =>
                _FakeBaselineGrantRepository(DateTime.now().toUtc()),
            personalMemoryRepositoryFactory: (_) => personalMemory,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sizes = _mode == 'matrix'
          ? _sizes
          : [tester.view.physicalSize / tester.view.devicePixelRatio];
      for (final size in sizes) {
        if (_mode == 'matrix') {
          final dpr = tester.view.devicePixelRatio;
          tester.view.physicalSize = size * dpr;
          await settle();
        }
        for (final brightness in Brightness.values) {
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          for (final scale in const [1.0, 2.0]) {
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            await settle();
            final suffix =
                '${size.width.toInt()}x${size.height.toInt()}-'
                '${brightness == Brightness.dark ? 'dark' : 'light'}-'
                's${scale.toStringAsFixed(1)}';
            _printMetrics(tester, suffix);
            await captureAll(suffix);
          }
        }
      }
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
      if (Platform.isWindows) {
        // Windows 上的鼠标反馈：把指针悬停在主操作上再截一张。
        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        tester.platformDispatcher.textScaleFactorTestValue = 1;
        final dpr = tester.view.devicePixelRatio;
        tester.view.physicalSize = const Size(1280, 800) * dpr;
        await settle();
        await openDestination('专注链');
        final gesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);
        final target = find.byKey(const ValueKey('focus-task-picker-entry'));
        await gesture.moveTo(tester.getCenter(target));
        await settle();
        await shot('focus-1280x800-light-s1.0-hover');
        tester.platformDispatcher.clearTextScaleFactorTestValue();
        tester.platformDispatcher.clearPlatformBrightnessTestValue();
      }
    } finally {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await focus.dispose();
      await tree.dispose();
      await schedules.dispose();
      await database.close();
    }
  });
}

void _printMetrics(WidgetTester tester, String label) {
  final view = tester.view;
  final logical = view.physicalSize / view.devicePixelRatio;
  final media = MediaQuery.of(tester.element(find.byType(PactaApp)));
  print(
    '[ui-baseline] $label platform=${Platform.operatingSystem} '
    'logical=${logical.width.toStringAsFixed(1)}x'
    '${logical.height.toStringAsFixed(1)} dpr=${view.devicePixelRatio} '
    'textScaler=${media.textScaler.scale(1.0)}',
  );
}
