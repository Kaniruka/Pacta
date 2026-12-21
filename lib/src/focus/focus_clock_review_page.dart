import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import 'effective_duration_text.dart';
import 'focus_models.dart';
import 'focus_repository.dart';

/// User entry for clock-adjusted Focus Session intervals.
///
/// Deferring keeps the original wall-clock readings and the pending marker in
/// the synchronized Focus Session source. Resolving accepts the captured
/// monotonic estimate or retains only intervals whose duration is known.
class FocusClockReviewPage extends StatefulWidget {
  const FocusClockReviewPage({
    super.key,
    required this.repository,
    this.displayTimeZoneId,
  });

  final FocusRepository repository;
  final String? displayTimeZoneId;

  @override
  State<FocusClockReviewPage> createState() => _FocusClockReviewPageState();
}

class _FocusClockReviewPageState extends State<FocusClockReviewPage> {
  final Set<String> _busyCaseIds = {};

  Future<void> _defer(FocusClockReviewCase reviewCase) async {
    await _run(reviewCase, () async {
      await widget.repository.deferClockReviewCase(reviewCase.id);
      _showMessage('已暂缓；原始时间证据仍会保留并同步。');
    });
  }

  Future<void> _resolve(
    FocusClockReviewCase reviewCase,
    FocusClockReviewDecision decision,
  ) async {
    await _run(reviewCase, () async {
      await widget.repository.resolveClockReviewCase(
        caseId: reviewCase.id,
        decision: decision,
      );
      _showMessage('已更新专注统计和记录顺序。');
    });
  }

  Future<void> _run(
    FocusClockReviewCase reviewCase,
    Future<void> Function() action,
  ) async {
    if (_busyCaseIds.contains(reviewCase.id)) return;
    setState(() => _busyCaseIds.add(reviewCase.id));
    try {
      await action();
    } catch (error) {
      _showMessage(formatUserError(error));
    } finally {
      if (mounted) setState(() => _busyCaseIds.remove(reviewCase.id));
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const PactaBackButton(),
      title: const Text('设备时间核对'),
    ),
    body: StreamBuilder<List<FocusClockReviewCase>>(
      stream: widget.repository.watchClockReviewCases(),
      builder: (context, snapshot) {
        final cases = snapshot.data ?? const <FocusClockReviewCase>[];
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const PactaPageLoadingIndicator();
        }
        if (cases.isEmpty) {
          return const Center(child: Text('没有待核对的设备时间记录'));
        }
        return SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView.separated(
                padding: PactaSpacing.pageInsets(
                  context,
                  bottom: PactaSpacing.lg,
                ),
                itemCount: cases.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: PactaSpacing.md),
                itemBuilder: (context, index) =>
                    _reviewCard(context, cases[index]),
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _reviewCard(BuildContext context, FocusClockReviewCase reviewCase) {
    final interval = reviewCase.interval;
    final direction = switch (reviewCase.direction) {
      FocusClockChangeDirection.forward => '前跳',
      FocusClockChangeDirection.backward => '后跳',
    };
    final uncertainSeconds = reviewCase.uncertainSeconds;
    final busy = _busyCaseIds.contains(reviewCase.id);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(PactaSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.schedule, size: PactaIconSizes.compact),
                const SizedBox(width: PactaSpacing.sm),
                Expanded(
                  child: Text(
                    '设备时钟$direction',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (reviewCase.isDeferred) const Chip(label: Text('已暂缓')),
              ],
            ),
            const SizedBox(height: PactaSpacing.sm),
            Text('专注记录：${reviewCase.sessionId}'),
            const SizedBox(height: PactaSpacing.xs),
            Text(
              '原始设备时间：${_formatDateTime(interval.observedStartedAt ?? interval.startedAt, widget.displayTimeZoneId)}'
              ' → ${_formatDateTime(interval.observedEndedAt ?? interval.endedAt, widget.displayTimeZoneId)}',
            ),
            const SizedBox(height: PactaSpacing.xs),
            Text(
              '跳变前已确认 ${formatExactEffectiveDuration(reviewCase.reliableSeconds)}',
            ),
            Text(
              uncertainSeconds == null
                  ? '跳变期间缺少连续计时证据，这段时间暂不计入。'
                  : '跳变期间连续计时约 ${formatExactEffectiveDuration(uncertainSeconds)}；原始时间仍待核对。',
            ),
            const SizedBox(height: PactaSpacing.cardInfoActionGap),
            if (busy)
              const PactaSectionLoadingIndicator(padding: EdgeInsets.zero),
            if (!busy)
              Wrap(
                spacing: PactaSpacing.sm,
                runSpacing: PactaSpacing.xs,
                children: [
                  TextButton.icon(
                    onPressed: () => _defer(reviewCase),
                    icon: const Icon(Icons.snooze, size: PactaIconSizes.sm),
                    label: const Text('稍后处理'),
                  ),
                  FilledButton.tonal(
                    onPressed: () => _resolve(
                      reviewCase,
                      reviewCase.canAcceptMonotonicEstimate
                          ? FocusClockReviewDecision.acceptMonotonicEstimate
                          : FocusClockReviewDecision.keepReliableTimeOnly,
                    ),
                    child: Text(
                      reviewCase.canAcceptMonotonicEstimate
                          ? '采用连续计时并核对顺序'
                          : '仅保留已确认时间',
                    ),
                  ),
                  if (reviewCase.canAcceptMonotonicEstimate)
                    TextButton(
                      onPressed: () => _resolve(
                        reviewCase,
                        FocusClockReviewDecision.keepReliableTimeOnly,
                      ),
                      child: const Text('排除这段不确定时间'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

String _formatDateTime(DateTime? value, [String? timeZoneId]) => value == null
    ? '未记录'
    : formatPactaDateTimeSeconds(value, timeZoneId: timeZoneId);
