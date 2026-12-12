import 'package:flutter/material.dart';

import '../focus/focus_clock_review_page.dart';
import '../focus/focus_models.dart';
import '../focus/focus_repository.dart';
import '../national_focus/national_focus_failure_pages.dart';
import '../national_focus/national_focus_models.dart';
import '../national_focus/national_focus_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';

/// 启动目的地顶部的条件提醒：时钟核对、未回顾的国策失败、待今日确认。
///
/// 这些入口原先只挂在看板上；看板让位给数据后，它们跟随用户设置的启动
/// 目的地出现在首屏顶部，任何操作入口都不会因此丢失。没有内容时整块高度
/// 为零，首屏不预留空位。
class PactaStartupAlerts extends StatelessWidget {
  const PactaStartupAlerts({
    super.key,
    required this.focusRepository,
    required this.nationalFocusRepository,
    required this.displayTimeZoneId,
    required this.checkpointTimeZoneId,
    required this.onOpenNationalFocus,
  });

  final FocusRepository focusRepository;
  final NationalFocusRepository nationalFocusRepository;
  final String displayTimeZoneId;
  final String checkpointTimeZoneId;

  /// 待确认提醒的去向：切到践行 → 国策树。
  final VoidCallback onOpenNationalFocus;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ClockReviewAlert(
          repository: focusRepository,
          displayTimeZoneId: displayTimeZoneId,
        ),
        _FailureReviewAlert(
          repository: nationalFocusRepository,
          displayTimeZoneId: displayTimeZoneId,
          checkpointTimeZoneId: checkpointTimeZoneId,
        ),
        _DailyConfirmationAlert(
          repository: nationalFocusRepository,
          onOpen: onOpenNationalFocus,
        ),
      ],
    );
  }
}

class _ClockReviewAlert extends StatelessWidget {
  const _ClockReviewAlert({required this.repository, this.displayTimeZoneId});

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
        // 间距挂在有内容的提醒上：没有提醒时整块高度为零，首屏不多出一
        // 档空顶（页头与其它目的地保持同一 y 坐标）。
        return Padding(
          padding: const EdgeInsets.only(top: PactaSpacing.md),
          child: Card(
            key: const ValueKey('pacta-startup-alert-clock-review'),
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

class _FailureReviewAlert extends StatelessWidget {
  const _FailureReviewAlert({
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
          padding: const EdgeInsets.only(top: PactaSpacing.md),
          child: Card(
            key: const ValueKey('pacta-startup-alert-failure-review'),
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

/// 今日确认提醒：只在确实有待确认节点时出现。
///
/// 国策树自己顶部的「确认（N）」胶囊仍是执行入口；这里只负责把用户带到
/// 那里，不重复确认动作，也不解释结算规则。
class _DailyConfirmationAlert extends StatelessWidget {
  const _DailyConfirmationAlert({
    required this.repository,
    required this.onOpen,
  });

  final NationalFocusRepository repository;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<NationalFocusCard>>(
      stream: repository.watchTreeCards(),
      builder: (context, snapshot) {
        final pending = (snapshot.data ?? const <NationalFocusCard>[])
            .where(
              (card) =>
                  card.state == NationalFocusCardState.pendingTodayConfirmation,
            )
            .length;
        if (pending == 0) return const SizedBox.shrink();
        final colors = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.only(top: PactaSpacing.md),
          child: Card(
            key: const ValueKey('pacta-startup-alert-daily-confirmation'),
            color: colors.tertiaryContainer,
            child: ListTile(
              leading: Icon(
                Icons.hourglass_empty,
                size: PactaIconSizes.md,
                color: colors.onTertiaryContainer,
              ),
              title: Text('今日有 $pending 个国策节点待确认'),
              subtitle: const Text('前往践行 → 国策树完成今日确认'),
              trailing: Icon(
                Icons.chevron_right,
                size: PactaIconSizes.compact,
                color: colors.onTertiaryContainer,
              ),
              onTap: onOpen,
            ),
          ),
        );
      },
    );
  }
}
