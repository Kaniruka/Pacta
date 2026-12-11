import 'dart:async';

import 'package:flutter/material.dart' hide FocusNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../tasks/task_models.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_page_header.dart';
import 'chain_signals_card.dart';
import 'focus_flow_helpers.dart';
import 'focus_history_page.dart';
import 'focus_models.dart';
import 'focus_precedent_rules.dart';
import 'focus_recovery_strip.dart';
import 'focus_repository.dart';
import 'focus_session_pages.dart';
import 'focus_start_bar.dart';
import 'focus_start_selection.dart';
import 'focus_statistics.dart';
import 'focus_task_picker_page.dart';

export 'focus_history_page.dart' show FocusHistoryPage;
export 'focus_precedent_rules.dart' show PrecedentRulesCard, PrecedentRulesPage;
export 'focus_task_picker_page.dart' show FocusTaskPickerPage;

class FocusChainPage extends ConsumerStatefulWidget {
  const FocusChainPage({super.key});

  @override
  ConsumerState<FocusChainPage> createState() => _FocusChainPageState();
}

class _FocusChainPageState extends ConsumerState<FocusChainPage> {
  bool _openingTaskPicker = false;
  bool _wasCurrentRoute = true;
  FocusRepository? _projectionRepository;
  String? _projectionSignature;
  late Future<List<FocusChainRecord>> _chainRecordsFuture;
  late Future<AppointmentChainRecord> _appointmentChainRecordFuture;
  late Future<List<AppointmentPreparation>> _appointmentsFuture;
  late Stream<AppointmentPreparation?> _activeAppointmentStream;
  late Future<List<PrecedentRule>> _precedentRulesFuture;

  @override
  void initState() {
    super.initState();
    _activeAppointmentStream = ref
        .read(focusRepositoryProvider)
        .watchActiveAppointment();
    _appointmentsFuture = ref.read(focusRepositoryProvider).getAppointments();
    _precedentRulesFuture = ref
        .read(focusRepositoryProvider)
        .getPrecedentRules();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 预约准备页会经 pushReplacement 切换到专注页，导致 _openAppointment 的
    // await 在切换瞬间就提前返回；监听当前路由恢复为前台，统一在真正回到
    // 首屏时刷新预约状态与「下必为例」许可条数。
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (isCurrent && !_wasCurrentRoute) {
      _refreshActiveAppointment();
      _refreshPrecedentRules();
    }
    _wasCurrentRoute = isCurrent;
  }

  void _refreshActiveAppointment() {
    if (mounted) {
      setState(() {
        final repository = ref.read(focusRepositoryProvider);
        _activeAppointmentStream = repository.watchActiveAppointment();
        _appointmentChainRecordFuture = repository.getAppointmentChainRecord();
        // 预约链的“累计/平均”与首屏同源：预约结算、取消或提前进入后
        // 必须重新读已结算记录，否则统计停在上一份快照。
        _appointmentsFuture = repository.getAppointments();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final taskRepository = ref.watch(taskRepositoryProvider);
    final focusRepository = ref.watch(focusRepositoryProvider);
    final signalsRepository = ref.watch(chainSignalsRepositoryProvider);
    return StreamBuilder<List<Goal>>(
      stream: taskRepository.watchGoals(includeDeleted: true),
      initialData: const [],
      builder: (context, snapshot) {
        final taskTitles = <String, String>{
          for (final goal in snapshot.data ?? const <Goal>[])
            for (final task in goal.tasks) task.id: taskDisplayTitle(task),
        };
        final allTasks = [
          for (final goal in snapshot.data ?? const <Goal>[]) ...goal.tasks,
        ];
        final tasks = [
          for (final goal in snapshot.data ?? const <Goal>[])
            if (!goal.isDeleted)
              for (final task in goal.tasks)
                if (!task.isDeleted && !task.isComplete) task,
        ];
        return StreamBuilder<List<FocusSession>>(
          stream: focusRepository.watchSessions(),
          initialData: const [],
          builder: (context, sessionsSnapshot) {
            final sessions = sessionsSnapshot.data ?? const <FocusSession>[];
            _updateProjectionFutures(focusRepository, sessions);
            final statistics = focusStatisticsByMode(sessions);
            final active = sessions
                .where((session) => session.isUnfinished)
                .firstOrNull;
            final activeTask = active == null
                ? null
                : allTasks
                      .where((task) => task.id == active.taskId)
                      .firstOrNull;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: PactaSpacing.maxContentWidth,
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        key: const ValueKey('focus-chain-list'),
                        padding: PactaSpacing.pageInsets(
                          context,
                          top: PactaSpacing.lg,
                          bottom: PactaSpacing.xs,
                        ),
                        children: [
                          PactaPageHeader(
                            title: '专注链',
                            trailing: TextButton.icon(
                              key: const ValueKey('focus-history-entry'),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(64, 48),
                              ),
                              icon: const Icon(
                                Icons.history,
                                size: PactaIconSizes.sm,
                              ),
                              label: const Text('历史'),
                              onPressed: () => Navigator.of(context).push<void>(
                                MaterialPageRoute<void>(
                                  builder: (_) => const FocusHistoryPage(),
                                ),
                              ),
                            ),
                          ),
                          if (active != null)
                            FocusRecoveryStrip(
                              key: const ValueKey('focus-recovery-session'),
                              icon: active.isPaused
                                  ? Icons.pause_circle_outline
                                  : Icons.timer_outlined,
                              title: active.isPaused ? '已暂停的专注' : '已有进行中的专注',
                              subtitle: activeTask == null
                                  ? '原任务'
                                  : taskDisplayTitle(activeTask),
                              trailing: FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(96, 48),
                                ),
                                onPressed: () => _openSession(
                                  active,
                                  taskTitles[active.taskId] ?? '原任务',
                                ),
                                child: const Text('返回专注'),
                              ),
                            ),
                          StreamBuilder<AppointmentPreparation?>(
                            key: const ValueKey('focus-active-appointment'),
                            stream: _activeAppointmentStream,
                            builder: (context, appointmentSnapshot) {
                              final appointment = appointmentSnapshot.data;
                              if (appointment == null) {
                                return const SizedBox.shrink();
                              }
                              final title =
                                  taskTitles[appointment.taskId] ?? '原预约任务';
                              return FocusRecoveryStrip(
                                key: const ValueKey(
                                  'focus-recovery-appointment',
                                ),
                                icon: Icons.event_available,
                                title: '已有预约准备',
                                subtitle: title,
                                tone: FocusRecoveryStripTone.secondary,
                                actions: [
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      minimumSize: const Size(0, 48),
                                    ),
                                    onPressed: () =>
                                        _openAppointment(appointment, title),
                                    child: const Text('返回准备'),
                                  ),
                                  FilledButton.tonal(
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      minimumSize: const Size(0, 48),
                                    ),
                                    onPressed: () =>
                                        _enterAppointment(appointment, title),
                                    child: const Text('提前进入专注'),
                                  ),
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      minimumSize: const Size(0, 48),
                                    ),
                                    onPressed: () =>
                                        _cancelAppointment(appointment),
                                    child: const Text('取消预约'),
                                  ),
                                ],
                              );
                            },
                          ),
                          // 恢复条与下方统计表之间留出一档标准间距，
                          // 让恢复提示与数据卡各自成块，不再贴在一起。
                          const SizedBox(height: PactaSpacing.md),
                          FutureBuilder<List<FocusChainRecord>>(
                            future: _chainRecordsFuture,
                            builder: (context, recordSnapshot) {
                              if (recordSnapshot.hasError) {
                                return _recordReadError();
                              }
                              if (!recordSnapshot.hasData) {
                                return const LinearProgressIndicator();
                              }
                              return FutureBuilder<AppointmentChainRecord>(
                                future: _appointmentChainRecordFuture,
                                builder: (context, appointmentSnapshot) {
                                  if (appointmentSnapshot.hasError) {
                                    return _recordReadError();
                                  }
                                  if (!appointmentSnapshot.hasData) {
                                    return const LinearProgressIndicator();
                                  }
                                  return FutureBuilder<
                                    List<AppointmentPreparation>
                                  >(
                                    future: _appointmentsFuture,
                                    builder: (context, appointmentsSnapshot) {
                                      // 预约链的「累计/平均」与专注链同一统计
                                      // 类型，读取口径也完全一致：失败就交给
                                      // 重试卡，不能把未知的准备时长回落成
                                      // 0分00秒，让用户以为预约从未发生。
                                      if (appointmentsSnapshot.hasError) {
                                        return _recordReadError();
                                      }
                                      if (!appointmentsSnapshot.hasData) {
                                        return const LinearProgressIndicator();
                                      }
                                      final appointmentStatistics =
                                          appointmentPreparationStatistics(
                                            appointmentsSnapshot.data!,
                                          );
                                      return FocusChainOverview(
                                        repository: signalsRepository,
                                        records: recordSnapshot.data!,
                                        appointmentRecord:
                                            appointmentSnapshot.data,
                                        statistics: statistics,
                                        appointmentStatistics:
                                            appointmentStatistics,
                                      );
                                    },
                                  );
                                },
                              );
                            },
                          ),
                          const SizedBox(height: PactaSpacing.sm),
                          _allowanceEntry(context),
                        ],
                      ),
                    ),
                    FocusStartBar(
                      taskCount: tasks.length,
                      busy: _openingTaskPicker,
                      onPressed: _openTaskPicker,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// 下必为例入口：首屏只负责进入完整管理页。
  ///
  /// 整张卡只有一个点击目标（行本身），不再让行内按钮重复一次同样的动作。
  Widget _allowanceEntry(BuildContext context) =>
      FutureBuilder<List<PrecedentRule>>(
        future: _precedentRulesFuture,
        builder: (context, snapshot) {
          final count = snapshot.data?.length;
          final subtitle = snapshot.hasError
              ? '读取失败，进入管理后可重试'
              : count == null
              ? '读取中…'
              : '$count 条持续许可';
          // 与信号卡同一套分组语法：单行设置项 + 右侧箭头，整行 48dp 命中区。
          return PactaGroupedList(
            key: const ValueKey('focus-allowance-entry'),
            children: [
              PactaSettingsTile(
                tileKey: const ValueKey('focus-allowance-manage'),
                leadingIcon: Icons.rule_outlined,
                title: '下必为例',
                subtitle: subtitle,
                statusBadge: snapshot.hasError
                    ? const PactaStatusBadge(
                        label: '读取失败',
                        tone: PactaStatusBadgeTone.error,
                      )
                    : null,
                onTap: _openPrecedentRules,
              ),
            ],
          );
        },
      );

  Widget _recordReadError() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('链记录读取失败，请重试。'),
        TextButton(
          onPressed: () => setState(() {
            final repository = ref.read(focusRepositoryProvider);
            _chainRecordsFuture = repository.getChainRecords();
            _appointmentChainRecordFuture = repository
                .getAppointmentChainRecord();
            _appointmentsFuture = repository.getAppointments();
          }),
          child: const Text('重试'),
        ),
      ],
    ),
  );

  void _updateProjectionFutures(
    FocusRepository repository,
    List<FocusSession> sessions,
  ) {
    final signature = sessions
        .map(
          (session) =>
              '${session.id}:${session.taskId}:${session.mode.storageValue}:'
              '${session.status.storageValue}:${session.reviewDisposition.storageValue}:'
              '${session.effectiveSeconds}:${session.completedAt}',
        )
        .join('|');
    if (identical(_projectionRepository, repository) &&
        _projectionSignature == signature) {
      return;
    }
    _projectionRepository = repository;
    _projectionSignature = signature;
    _chainRecordsFuture = repository.getChainRecords();
    _appointmentChainRecordFuture = repository.getAppointmentChainRecord();
    _appointmentsFuture = repository.getAppointments();
  }

  Future<void> _openTaskPicker() async {
    if (_openingTaskPicker) return;
    setState(() => _openingTaskPicker = true);
    try {
      final repository = ref.read(focusRepositoryProvider);
      final activeSession = await repository.getActiveSession();
      final activeAppointment = activeSession == null
          ? await repository.getActiveAppointment()
          : null;
      final recovered = activeSession != null || activeAppointment != null;
      final mode = recovered
          ? FocusChainMode.regular
          : await repository.getLastMode();
      // 首屏已经读过链记录：选择任务页与设置弹窗直接拿到当前连续，
      // 两页都不必再各查一次；读失败只退回 0，不阻塞开始流程。
      final streaks = recovered ? null : await _readStreaks(repository);
      if (!mounted) return;
      // 弹窗刚创建的对象自带任务标题（用户点的就是那张卡），标题随结果一起
      // 回来；只有从已有流程恢复时才按原逻辑回查一次任务树。
      final selection = recovered
          ? FocusStartSelection.fromObject(activeSession ?? activeAppointment!)
          : await Navigator.of(context).push<FocusStartSelection>(
              MaterialPageRoute<FocusStartSelection>(
                builder: (_) =>
                    FocusTaskPickerPage(initialMode: mode, streaks: streaks),
              ),
            );
      if (!mounted || selection == null) return;
      final taskTitle =
          selection.taskTitle ??
          switch (selection) {
            FocusSessionStartSelection(:final session) => await _findTaskTitle(
              session.taskId,
              '原任务',
            ),
            FocusAppointmentStartSelection(:final appointment) =>
              await _findTaskTitle(appointment.taskId, '原预约任务'),
          };
      if (!mounted) return;
      switch (selection) {
        case FocusSessionStartSelection(:final session):
          _openSession(session, taskTitle);
        case FocusAppointmentStartSelection(:final appointment):
          await _openAppointment(appointment, taskTitle);
      }
      _refreshActiveAppointment();
    } catch (error) {
      if (mounted) showFocusError(context, error);
    } finally {
      if (mounted) setState(() => _openingTaskPicker = false);
    }
  }

  /// 三链当前连续：读失败按 0 计，选择任务页不会因为一次读库失败卡住。
  Future<Map<FocusChainMode, int>?> _readStreaks(
    FocusRepository repository,
  ) async {
    try {
      return focusStreakByMode(await repository.getChainRecords());
    } catch (_) {
      return null;
    }
  }

  /// 只在恢复已有流程时用到：按 taskId 回查标题，读不到就退回占位文案。
  Future<String> _findTaskTitle(String taskId, String fallback) async {
    try {
      final goals = await ref
          .read(taskRepositoryProvider)
          .getGoals(includeDeleted: true);
      return findTaskTitle(goals, taskId) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  Future<void> _openAppointment(
    AppointmentPreparation appointment,
    String taskTitle,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AppointmentPreparationPage(
          appointment: appointment,
          taskTitle: taskTitle,
        ),
      ),
    );
    _refreshActiveAppointment();
    // 准备页可经 pushReplacement 进入专注页并从暂停弹窗新建下必为例；
    // 从预约入口退回首屏时同样需要刷新许可数量。
    _refreshPrecedentRules();
  }

  Future<void> _enterAppointment(
    AppointmentPreparation appointment,
    String taskTitle,
  ) async {
    try {
      final session = await ref
          .read(focusRepositoryProvider)
          .enterAppointmentEarly(appointment.id);
      if (!mounted) return;
      await ref
          .read(focusNotificationServiceProvider)
          .appointmentEnteredFocus(
            appointmentId: appointment.id,
            taskTitle: taskTitle,
          );
      await ref
          .read(focusNotificationServiceProvider)
          .sync(session: session, taskTitle: taskTitle);
      _openSession(session, taskTitle);
    } catch (error) {
      if (mounted) showFocusError(context, error);
    } finally {
      _refreshActiveAppointment();
    }
  }

  Future<void> _cancelAppointment(AppointmentPreparation appointment) async {
    final reason = await showTextEditor(
      context,
      title: '取消预约准备',
      label: '失败原因',
      initial: '',
      required: true,
    );
    if (reason == null || !mounted) return;
    try {
      await ref
          .read(focusRepositoryProvider)
          .cancelAppointment(
            appointmentId: appointment.id,
            failureReason: reason,
          );
      await ref.read(focusNotificationServiceProvider).sync(taskTitle: '当前任务');
      _refreshActiveAppointment();
    } catch (error) {
      if (mounted) showFocusError(context, error);
    }
  }

  Future<void> _openPrecedentRules() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PrecedentRulesPage()),
    );
    _refreshPrecedentRules();
  }

  Future<void> _openSession(FocusSession session, String taskTitle) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            FocusSessionPage(session: session, taskTitle: taskTitle),
      ),
    );
    _refreshPrecedentRules();
  }

  void _refreshPrecedentRules() {
    if (!mounted) return;
    // 暂停弹窗里的「新建并使用」或管理页都会改规则集合；回到首屏时
    // 必须重读许可列表，否则入口副标题停在旧数量。
    setState(() {
      _precedentRulesFuture = ref
          .read(focusRepositoryProvider)
          .getPrecedentRules();
    });
  }
}
