import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/focus_flow_routes.dart';
import '../tasks/task_models.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import '../ui/pacta_form_controls.dart';
import '../ui/pacta_grouped_list.dart';
import 'chain_signals_card.dart';
import 'focus_flow_helpers.dart';
import 'focus_models.dart';
import 'focus_session_page.dart';
import 'focus_session_shared.dart';

class AppointmentPreparationPage extends ConsumerStatefulWidget {
  const AppointmentPreparationPage({
    super.key,
    required this.appointment,
    required this.taskTitle,
  });

  final AppointmentPreparation appointment;
  final String taskTitle;

  @override
  ConsumerState<AppointmentPreparationPage> createState() =>
      _AppointmentPreparationPageState();
}

class _AppointmentPreparationPageState
    extends ConsumerState<AppointmentPreparationPage> {
  Timer? _timer;
  AppointmentPreparation? _current;
  List<Task>? _tasks;
  late FocusChainMode _mode;
  late String _taskId;
  late final TextEditingController _duration;
  bool _busy = false;
  String? _error;

  /// 两条链的当前连续；读不到按 0，不伪造连胜。
  Map<FocusChainMode, int> _streaks = const {};

  /// 账号显示时区只影响「预计 HH:mm 进入专注」这一行；读不到就回退本地时间。
  late final Future<String?> _displayTimeZoneId;

  @override
  void initState() {
    super.initState();
    _current = widget.appointment;
    _mode = widget.appointment.mode;
    _taskId = widget.appointment.taskId;
    _duration = TextEditingController(
      text: minutesFor(widget.appointment.durationSeconds).toString(),
    );
    _displayTimeZoneId = readAccountDisplayTimeZone(ref);
    unawaited(_syncAppointmentNotification(widget.appointment));
    unawaited(_loadStreaks());
    unawaited(_loadTasks());
    unawaited(_refresh());
    _timer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _refresh(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _loadTasks() async {
    try {
      final goals = await ref
          .read(taskRepositoryProvider)
          .getGoals(includeDeleted: true);
      final tasks = [
        for (final goal in goals)
          for (final task in goal.tasks)
            if ((!task.isComplete && !task.isDeleted) || task.id == _taskId)
              task,
      ];
      if (mounted) {
        setState(() {
          _tasks = tasks;
          // 任务分类 1:1 锁定唯一链：载入后按任务的分类校正当前模式。
          _mode = _lockedModeFor(_taskId) ?? _mode;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyFocusError(error));
    }
  }

  /// 任务对应的唯一合法链；任务列表尚未载入时返回 null。
  FocusChainMode? _lockedModeFor(String taskId) {
    for (final task in _tasks ?? const <Task>[]) {
      if (task.id == taskId) {
        return FocusChainMode.forTask(task.classification);
      }
    }
    return null;
  }

  /// 读取两条链的当前连续：状态胶囊行与模式切换共用同一份数字。
  Future<void> _loadStreaks() async {
    Map<FocusChainMode, int> streaks;
    try {
      streaks = focusStreakByMode(
        await ref.read(focusRepositoryProvider).getChainRecords(),
      );
    } catch (_) {
      streaks = focusStreakByMode(const []);
    }
    if (!mounted) return;
    setState(() => _streaks = streaks);
  }

  Future<void> _refresh() async {
    final current = await ref
        .read(focusRepositoryProvider)
        .getAppointment(widget.appointment.id);
    if (!mounted || current == null) return;
    if (current.isSucceeded) {
      final session = await ref
          .read(focusRepositoryProvider)
          .getSession(current.sessionId ?? current.id);
      if (!mounted || session == null) return;
      await ref
          .read(focusNotificationServiceProvider)
          .appointmentEnteredFocus(
            appointmentId: current.id,
            taskTitle: _taskTitle(current.taskId),
          );
      if (!mounted) return;
      unawaited(_syncFocusNotification(session));
      _timer?.cancel();
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
          settings: RouteSettings(name: focusSessionRouteName(session.id)),
          builder: (_) => FocusSessionPage(
            session: session,
            taskTitle: _taskTitle(current.taskId),
          ),
        ),
      );
      return;
    }
    if (current.isFailed) {
      _timer?.cancel();
      unawaited(_syncAppointmentNotification(null));
    }
    // 每次轮询都重建：准备倒计时与进度条按 displayClock 的当前时刻前进，
    // 只在配置变化时刷新会让停表卡在初始 MM:SS。通知仍只跟随状态跳变。
    if (mounted) setState(() => _current = current);
  }

  Future<void> _syncAppointmentNotification(
    AppointmentPreparation? appointment,
  ) async {
    try {
      await ref
          .read(focusNotificationServiceProvider)
          .sync(
            appointment: appointment?.isActive == true ? appointment : null,
            taskTitle: appointment == null
                ? widget.taskTitle
                : _taskTitle(appointment.taskId),
          );
    } catch (_) {
      // A notification failure does not affect the appointment flow.
    }
  }

  Future<void> _syncFocusNotification(FocusSession session) async {
    try {
      await ref
          .read(focusNotificationServiceProvider)
          .sync(
            session: session.isUnfinished ? session : null,
            taskTitle: _taskTitle(session.taskId),
          );
    } catch (_) {
      // A notification failure does not affect the focus session.
    }
  }

  Future<void> _saveConfig() async {
    final current = _current;
    final minutes = int.tryParse(_duration.text.trim());
    if (current == null || !current.isActive) return;
    if (minutes == null || minutes <= 0) {
      setState(() => _error = '请输入大于 0 的分钟数。');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await ref
          .read(focusRepositoryProvider)
          .updateAppointment(
            appointmentId: current.id,
            taskId: _taskId,
            mode: _mode,
            duration: Duration(minutes: minutes),
          );
      if (mounted) setState(() => _current = updated);
      unawaited(_syncAppointmentNotification(updated));
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyFocusError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _enterEarly() async {
    final current = _current;
    if (current == null || !current.isActive || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await ref
          .read(focusRepositoryProvider)
          .enterAppointmentEarly(current.id);
      if (!mounted) return;
      await ref
          .read(focusNotificationServiceProvider)
          .appointmentEnteredFocus(
            appointmentId: current.id,
            taskTitle: _taskTitle(session.taskId),
          );
      await _syncFocusNotification(session);
      if (!mounted) return;
      _timer?.cancel();
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
          settings: RouteSettings(name: focusSessionRouteName(session.id)),
          builder: (_) => FocusSessionPage(
            session: session,
            taskTitle: _taskTitle(session.taskId),
          ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyFocusError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelAppointment() async {
    final current = _current;
    if (current == null || !current.isActive || _busy) return;
    final reason = await showTextEditor(
      context,
      title: '取消预约准备',
      label: '失败原因',
      initial: '',
      required: true,
    );
    if (reason == null || !mounted) return;
    final pageRoute = ModalRoute.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(focusRepositoryProvider)
          .cancelAppointment(appointmentId: current.id, failureReason: reason);
      await _syncAppointmentNotification(null);
      if (mounted && pageRoute?.isActive == true) {
        if (pageRoute!.isCurrent) {
          pageRoute.navigator?.pop();
        } else {
          pageRoute.navigator?.removeRoute(pageRoute);
        }
      }
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyFocusError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _taskTitle(String taskId) {
    for (final task in _tasks ?? const <Task>[]) {
      if (task.id == taskId) return taskDisplayTitle(task);
    }
    return taskId == widget.appointment.taskId ? widget.taskTitle : '原预约任务';
  }

  String _friendlyFocusError(Object error) => formatUserError(error);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appointment = _current ?? widget.appointment;
    final now = ref.watch(displayClockProvider)().toUtc();
    final preparationSeconds = appointment.effectivePreparationSeconds;
    final remaining = appointment.endsAt.difference(now);
    // 微秒向上取整：刚进入准备页时（如还剩 599.4 秒）仍显示完整的 10:00，
    // 而不是立刻掉成 09:59；只有真正到达结束时刻才显示 00:00。
    final remainingSeconds = !appointment.isActive
        ? 0
        : ceilRemainingSeconds(remaining, preparationSeconds);
    final progress = preparationSeconds <= 0
        ? 0.0
        : 1 - (remainingSeconds / preparationSeconds);
    final tasks = _tasks;
    final canEdit = !_busy;
    final canProceed = !_busy;
    return Scaffold(
      appBar: AppBar(
        leading: const PactaBackButton(),
        title: const Text('预约准备'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: PactaSpacing.pageInsets(context),
            children: [
              Card(
                key: const ValueKey('appointment-countdown-card'),
                child: Padding(
                  // 16dp 而不是 24dp：800×600 这类矮视口里，倒计时卡与配置卡
                  // 之间必须让「保存配置（不重置准备时间）」无需滚动即可点。
                  padding: const EdgeInsets.all(PactaSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _taskTitle(appointment.taskId),
                        style: theme.textTheme.titleMedium,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: PactaSpacing.sm),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: PactaSpacing.xs,
                        runSpacing: PactaSpacing.xs,
                        children: [
                          PactaStatusBadge(
                            label: appointment.isActive
                                ? '准备阶段'
                                : appointment.isFailed
                                ? '预约已取消'
                                : '已进入专注',
                            icon: appointment.isActive
                                ? Icons.hourglass_top
                                : appointment.isFailed
                                ? Icons.link_off
                                : Icons.play_circle_outline,
                            tone: appointment.isActive
                                ? PactaStatusBadgeTone.primary
                                : appointment.isFailed
                                ? PactaStatusBadgeTone.error
                                : PactaStatusBadgeTone.success,
                          ),
                          // 状态胶囊行带出当前连续：本次准备结束会接上的那一档。
                          FocusStreakBadge(
                            key: const ValueKey('appointment-streak-badge'),
                            current: _streaks[_mode] ?? 0,
                            semanticsLabel:
                                '${_mode.label}当前连续 ${_streaks[_mode] ?? 0} 次',
                          ),
                          if (appointment.isActive)
                            PactaStatusBadge(
                              label:
                                  '本场准备 ${AppointmentPreparationDuration.describe(preparationSeconds)}',
                              icon: Icons.timelapse,
                            ),
                        ],
                      ),
                      const SizedBox(height: PactaSpacing.lg),
                      Text(
                        appointment.isActive
                            ? formatClock(remainingSeconds)
                            : '00:00',
                        style: theme.textTheme.displayLarge?.copyWith(
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                          fontWeight: PactaFonts.semibold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: PactaSpacing.md),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(PactaSpacing.xs),
                        child: LinearProgressIndicator(
                          value: progress.clamp(0.0, 1.0),
                          minHeight: 6,
                        ),
                      ),
                      const SizedBox(height: PactaSpacing.sm),
                      if (appointment.isActive)
                        ExpectedEndClock(
                          endsAt: appointment.endsAt,
                          suffix: '进入专注',
                          timeZoneId: _displayTimeZoneId,
                        )
                      else
                        Text(
                          appointment.isFailed
                              ? '预约已取消，预约链当前记录已清零。'
                              : '预约已成功进入专注。',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: PactaSpacing.cardStackGap),
              if (appointment.isActive)
                Card(
                  child: Padding(
                    padding: PactaSpacing.cardInsets,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '准备配置',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: PactaSpacing.md),
                        if (tasks == null)
                          const PactaSectionLoadingIndicator(
                            padding: EdgeInsets.zero,
                          )
                        else
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue:
                                tasks.any((task) => task.id == _taskId)
                                ? _taskId
                                : null,
                            decoration: pactaCardInputDecoration(
                              context,
                              labelText: '任务',
                            ),
                            items: [
                              for (final task in tasks)
                                DropdownMenuItem(
                                  value: task.id,
                                  child: Text(
                                    task.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: !canEdit
                                ? null
                                : (value) {
                                    if (value != null) {
                                      setState(() {
                                        _taskId = value;
                                        // 换任务即换链：预约与任务分类保持 1:1。
                                        _mode = _lockedModeFor(value) ?? _mode;
                                      });
                                    }
                                  },
                          ),
                        const SizedBox(height: PactaSpacing.md),
                        // 模式只读：任务分类锁定唯一链，分段只展示两条链的当前连续。
                        Semantics(
                          label: '专注模式',
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: SegmentedButton<FocusChainMode>(
                              key: const ValueKey('appointment-mode-switch'),
                              showSelectedIcon: false,
                              style: SegmentedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                visualDensity: VisualDensity.standard,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: PactaSpacing.xs,
                                  vertical: PactaSpacing.xs,
                                ),
                              ),
                              segments: [
                                for (final mode in FocusChainMode.values)
                                  ButtonSegment<FocusChainMode>(
                                    value: mode,
                                    label: FocusModeSegmentLabel(
                                      mode: mode,
                                      current: _streaks[mode] ?? 0,
                                      emphasized: _mode == mode,
                                    ),
                                  ),
                              ],
                              selected: {_mode},
                              onSelectionChanged: null,
                            ),
                          ),
                        ),
                        const SizedBox(height: PactaSpacing.md),
                        TextField(
                          controller: _duration,
                          enabled: canEdit,
                          keyboardType: TextInputType.number,
                          decoration: pactaCardInputDecoration(
                            context,
                            labelText: '专注时长（分钟）',
                            enabled: canEdit,
                          ),
                        ),
                        const SizedBox(height: PactaSpacing.md),
                        OutlinedButton(
                          onPressed: canEdit ? _saveConfig : null,
                          child: const Text('保存配置（不重置准备时间）'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: PactaSpacing.md),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: PactaSpacing.lg),
              if (appointment.isActive) ...[
                FilledButton(
                  onPressed: canProceed ? _enterEarly : null,
                  child: const Text('提前进入专注'),
                ),
                TextButton(
                  onPressed: canProceed ? _cancelAppointment : null,
                  child: const Text('取消预约并填写失败原因'),
                ),
              ] else
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('返回专注链'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
