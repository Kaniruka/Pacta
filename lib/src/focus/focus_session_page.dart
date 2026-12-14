import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';
import 'chain_signals_card.dart';
import 'focus_flow_helpers.dart';
import 'focus_models.dart';
import 'focus_session_shared.dart';

class FocusSessionPage extends ConsumerStatefulWidget {
  const FocusSessionPage({
    super.key,
    required this.session,
    required this.taskTitle,
  });

  final FocusSession session;
  final String taskTitle;

  @override
  ConsumerState<FocusSessionPage> createState() => _FocusSessionPageState();
}

class _FocusSessionPageState extends ConsumerState<FocusSessionPage> {
  Timer? _timer;
  FocusSession? _current;
  bool _busy = false;

  /// 前台主动结束正在进行：这段时间里的状态跳变由本次操作负责，
  /// 轮询不得再补发一条系统结束通知。
  bool _settlingByUserAction = false;

  /// 账号显示时区只影响「预计 HH:mm 结束」这一行；读不到就回退本地时间。
  late final Future<String?> _displayTimeZoneId;

  /// 本场所在的链当前连续；读不到按 0，不伪造连胜。
  int _streak = 0;

  @override
  void initState() {
    super.initState();
    _current = widget.session;
    _displayTimeZoneId = readAccountDisplayTimeZone(ref);
    unawaited(_syncSessionNotification(widget.session));
    unawaited(_loadStreak(widget.session.mode));
    _refresh();
    _timer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _refresh(),
    );
  }

  Future<void> _refresh() async {
    final session = await ref
        .read(focusRepositoryProvider)
        .getSession(widget.session.id);
    if (!mounted || session == null) return;
    final previous = _current;
    // 倒计时文本与进度条取决于“现在”，所以每次轮询都要重建：
    // 只按 status/endsAt/pausedAt 跳变才刷新会让停表停在初始 MM:SS。
    setState(() => _current = session);
    // 已结算就停表：页面尚未退栈时不再每 250ms 轮询数据库。
    if (!session.isUnfinished) _timer?.cancel();
    // 通知与结束事件仍只跟随状态跳变，不能随每秒轮询重复推送。
    if (previous?.status != session.status ||
        previous?.endsAt != session.endsAt ||
        previous?.pausedAt != session.pausedAt) {
      // 只有自然到点才补一条结束通知：提前完成、放弃与事后改判都是用户在
      // 前台亲手结束的，页面已经给出结果，再推一条系统通知就是重复。
      if (previous?.isUnfinished == true &&
          !session.isUnfinished &&
          !_settlingByUserAction) {
        unawaited(
          ref
              .read(focusNotificationServiceProvider)
              .sessionEnded(
                sessionId: session.id,
                appointmentId: session.appointmentId,
                taskTitle: widget.taskTitle,
                status: session.status,
              ),
        );
      }
      unawaited(_syncSessionNotification(session));
    }
  }

  /// 读取本场所在链的当前连续；页面每 250ms 轮询，但不为一条数字重复读库。
  Future<void> _loadStreak(FocusChainMode mode) async {
    int streak;
    try {
      streak =
          focusStreakByMode(
            await ref.read(focusRepositoryProvider).getChainRecords(),
          )[mode] ??
          0;
    } catch (_) {
      streak = 0;
    }
    if (!mounted) return;
    setState(() => _streak = streak);
  }

  Future<void> _syncSessionNotification(FocusSession? session) async {
    try {
      await ref
          .read(focusNotificationServiceProvider)
          .sync(
            session: session?.isUnfinished == true ? session : null,
            taskTitle: widget.taskTitle,
          );
    } catch (_) {
      // A notification failure does not affect the focus session.
    }
  }

  Future<void> _togglePause() async {
    final session = _current;
    if (session == null || _busy) return;
    String? ruleText;
    if (!session.isPaused) {
      final repository = ref.read(focusRepositoryProvider);
      final rules = await repository.getPrecedentRules();
      if (!mounted) return;
      ruleText = await showPrecedentRulePicker(
        context,
        repository: repository,
        rules: rules,
        confirmLabel: '确认暂停',
      );
      if (ruleText == null || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final repository = ref.read(focusRepositoryProvider);
      _current = session.isPaused
          ? await repository.resumeSession(session.id)
          : await repository.pauseSession(session.id, ruleText: ruleText!);
      await _syncSessionNotification(_current);
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _completeEarly() async {
    final session = _current;
    if (session == null || !session.isUnfinished || _busy) return;
    final repository = ref.read(focusRepositoryProvider);
    final rules = await repository.getPrecedentRules();
    if (!mounted) return;
    final ruleText = await showPrecedentRulePicker(
      context,
      repository: repository,
      rules: rules,
      confirmLabel: '选择依据',
    );
    if (ruleText == null || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认提前完成？'),
        content: Text('本次专注将按实际有效时间完成，并生成一个专注节点。\n依据：$ruleText'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('返回'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('提前完成'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    _settlingByUserAction = true;
    try {
      _current = await ref
          .read(focusRepositoryProvider)
          .completeEarlySession(sessionId: session.id, ruleText: ruleText);
      // 主动结束只做收尾：清掉进行中的常驻通知与待发倒计时闹钟，
      // 不再补发 sessionEnded（自然到点由 _refresh 负责）。
      await _syncSessionNotification(_current);
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      _settlingByUserAction = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _abandon() async {
    final session = _current;
    if (session == null || !session.isUnfinished || _busy) return;
    final reason = await showTextEditor(
      context,
      title: '放弃专注',
      label: '失败原因',
      initial: '',
      required: true,
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    _settlingByUserAction = true;
    try {
      // 填原因与归零可能只差一拍：abandonSession 现在先结算再判失败，
      // 已经到点的会话会被直接改成失败，而不是抛「不能改为失败」。
      _current = await ref
          .read(focusRepositoryProvider)
          .abandonSession(sessionId: session.id, failureReason: reason);
      await _syncSessionNotification(_current);
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      _settlingByUserAction = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 已结算页的事后改判：只对「已完成」开放，失败态没有第二次入口。
  Future<void> _markFailed() async {
    final session = _current;
    if (session == null || session.isUnfinished || session.isFailed || _busy) {
      return;
    }
    final reason = await showFocusFailureReasonDialog(
      context,
      description: markFailedConsequenceHint,
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      _current = await ref
          .read(focusRepositoryProvider)
          .markSessionFailed(sessionId: session.id, failureReason: reason);
      await _syncSessionNotification(_current);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已判定为失败：专注节点已移除，链连击已重算。')));
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(formatUserError(error))));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _current ?? widget.session;
    final now = ref.watch(displayClockProvider)().toUtc();
    final reference = session.isPaused ? (session.pausedAt ?? now) : now;
    final remaining = session.endsAt.difference(reference);
    // 微秒向上取整：刚进入页面的第 0 秒区间（如还剩 1499.6 秒）仍显示完整的
    // 25:00，而不是立刻掉成 24:59；只有真正归零才显示 00:00。
    final remainingSeconds = ceilRemainingSeconds(
      remaining,
      session.durationSeconds,
    );
    final progress = session.durationSeconds == 0
        ? 1.0
        : 1 - (remainingSeconds / session.durationSeconds);
    final settled = !session.isUnfinished;
    final settledText = _settledStatusText(session);
    return Scaffold(
      appBar: AppBar(
        leading: const PactaBackButton(),
        title: const Text('专注进行中'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: PactaSpacing.pageInsets(context),
            children: [
              Card(
                key: const ValueKey('focus-session-countdown-card'),
                child: Padding(
                  // 与预约准备页同一套 16dp 内边距节奏：矮视口下按钮仍可点。
                  padding: const EdgeInsets.all(PactaSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.taskTitle,
                        style: Theme.of(context).textTheme.titleMedium,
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
                            label: session.mode.label,
                            icon: Icons.timelapse,
                            tone: PactaStatusBadgeTone.primary,
                          ),
                          // 状态胶囊行带出本场这条链的当前连续：完成即为下一档。
                          FocusStreakBadge(
                            key: const ValueKey('focus-session-streak-badge'),
                            current: _streak,
                            semanticsLabel:
                                '${session.mode.label}当前连续 $_streak 次',
                          ),
                          if (session.isPaused)
                            const PactaStatusBadge(
                              label: '已暂停',
                              icon: Icons.pause_circle_outline,
                              tone: PactaStatusBadgeTone.warning,
                            ),
                          if (settled)
                            PactaStatusBadge(
                              label: session.isFailed
                                  ? '已失败'
                                  : session.isEarlyCompleted
                                  ? '提前完成'
                                  : '已完成',
                              icon: session.isFailed
                                  ? Icons.link_off
                                  : Icons.check_circle_outline,
                              tone: session.isFailed
                                  ? PactaStatusBadgeTone.error
                                  : PactaStatusBadgeTone.success,
                            ),
                        ],
                      ),
                      const SizedBox(height: PactaSpacing.lg),
                      Text(
                        settled ? '00:00' : formatClock(remainingSeconds),
                        style: Theme.of(context).textTheme.displayLarge
                            ?.copyWith(
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                              fontWeight: PactaFonts.semibold,
                            ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: PactaSpacing.md),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(PactaSpacing.xs),
                        child: LinearProgressIndicator(
                          value: settled ? 1.0 : progress.clamp(0.0, 1.0),
                          minHeight: 6,
                        ),
                      ),
                      if (!settled) ...[
                        const SizedBox(height: PactaSpacing.sm),
                        if (session.isPaused)
                          Text(
                            '已暂停，预计时间待继续',
                            style: expectedEndStyle(context),
                            textAlign: TextAlign.center,
                          )
                        else
                          ExpectedEndClock(
                            endsAt: session.endsAt,
                            suffix: '结束',
                            timeZoneId: _displayTimeZoneId,
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              if (settledText != null) ...[
                const SizedBox(height: PactaSpacing.md),
                Text(
                  settledText,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              if (session.isUnfinished) ...[
                const SizedBox(height: PactaSpacing.lg),
                // 上排：暂停/继续与提前完成等宽并排，两个动作一眼可比。
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        key: const ValueKey('focus-session-pause-button'),
                        onPressed: _busy ? null : _togglePause,
                        icon: Icon(
                          session.isPaused ? Icons.play_arrow : Icons.pause,
                          size: PactaIconSizes.sm,
                        ),
                        label: Text(session.isPaused ? '继续' : '暂停'),
                      ),
                    ),
                    const SizedBox(width: PactaSpacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey(
                          'focus-session-early-complete-button',
                        ),
                        onPressed: _busy ? null : _completeEarly,
                        icon: const Icon(
                          Icons.check_circle_outline,
                          size: PactaIconSizes.sm,
                        ),
                        label: const Text('提前完成'),
                      ),
                    ),
                  ],
                ),
                // 下排：放弃是破坏性动作，单独一行、错误色，命中区仍 48dp。
                const SizedBox(height: PactaSpacing.sm),
                Center(
                  child: TextButton(
                    key: const ValueKey('focus-session-abandon-button'),
                    onPressed: _busy ? null : _abandon,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    child: const Text('放弃专注'),
                  ),
                ),
              ],
              if (settled) ...[
                const SizedBox(height: PactaSpacing.lg),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('返回上一页'),
                ),
                // 已结算页面还能改判一次：只对「已完成」出现，失败态收起入口。
                if (!session.isFailed) ...[
                  const SizedBox(height: PactaSpacing.sm),
                  Center(
                    child: TextButton(
                      key: const ValueKey('focus-session-mark-failed-button'),
                      onPressed: _busy ? null : _markFailed,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      child: const Text('判定为失败'),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 结算后的状态说明：只保留失败原因、提前完成依据与完成事实。
///
/// 不再复述「归零后自动结算」「任务仍需单独确认」这类规则说教：
/// 规则在开始弹窗里已经讲过，结算页只回答「这一次怎么了」。
String? _settledStatusText(FocusSession session) {
  if (session.isFailed) {
    return '本次专注已失败，已保留有效投入时间。\n'
        '失败原因：${session.failureReason ?? '未填写'}';
  }
  if (session.isEarlyCompleted) {
    return '已获准提前完成，已生成一个专注节点并记录有效时间。\n'
        '依据：${session.completionRuleText ?? '未记录'}';
  }
  if (session.status == FocusSessionStatus.completed) {
    return '本次专注已完成，已生成一个专注节点并记录有效时间。';
  }
  return null;
}
