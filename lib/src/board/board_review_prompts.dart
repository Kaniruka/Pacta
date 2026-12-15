import 'package:flutter/material.dart';

import '../focus/focus_clock_review_page.dart';
import '../focus/focus_models.dart';
import '../focus/focus_repository.dart';
import '../national_focus/national_focus_failure_pages.dart';
import '../national_focus/national_focus_models.dart';
import '../national_focus/national_focus_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';

/// 专注时间待核对提示：把用户带到 [FocusClockReviewPage]。
///
/// 看板与启动目的地顶部共用同一份组件与文案，避免两处各写一遍后悄悄
/// 分叉；有无内容由各自的流决定，没有记录时高度为零。
class PactaFocusClockReviewPrompt extends StatelessWidget {
  const PactaFocusClockReviewPrompt({
    super.key,
    required this.repository,
    this.displayTimeZoneId,
    this.topSpacing = 0,
  });

  final FocusRepository repository;
  final String? displayTimeZoneId;

  /// 有内容时才让出的顶部间距：没有记录时整块高度为零，首屏不预留空位。
  final double topSpacing;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<FocusClockReviewCase>>(
      stream: repository.watchClockReviewCases(),
      builder: (context, snapshot) {
        final cases = snapshot.data ?? const <FocusClockReviewCase>[];
        if (cases.isEmpty) return const SizedBox.shrink();
        final deferredCount = cases.where((item) => item.isDeferred).length;
        return Padding(
          padding: EdgeInsets.only(top: topSpacing, bottom: PactaSpacing.sm),
          child: Card(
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

/// 未回顾国策失败的提示入口：直达国策树里的失败记录页。
///
/// 标记回顾不会介入专注、预约或结算；完整回顾仍在那一页里进入冻结树
/// 二级页。键名保持稳定，既有测试按它定位。
class PactaFailureReviewPrompt extends StatelessWidget {
  const PactaFailureReviewPrompt({
    super.key,
    required this.repository,
    required this.displayTimeZoneId,
    required this.checkpointTimeZoneId,
    this.topSpacing = 0,
  });

  final NationalFocusRepository repository;
  final String displayTimeZoneId;
  final String checkpointTimeZoneId;

  /// 有内容时才让出的顶部间距：没有失败记录时整块高度为零。
  final double topSpacing;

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
          padding: EdgeInsets.only(top: topSpacing, bottom: PactaSpacing.sm),
          child: Card(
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
