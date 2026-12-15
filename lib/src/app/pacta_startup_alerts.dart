import 'package:flutter/material.dart';

import '../focus/focus_clock_review_page.dart';
import '../focus/focus_models.dart';
import '../focus/focus_repository.dart';
import '../national_focus/national_focus_failure_pages.dart';
import '../national_focus/national_focus_models.dart';
import '../national_focus/national_focus_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_daily_confirmation_tile.dart';
import '../ui/pacta_grouped_list.dart';

/// 启动目的地的条件提醒：时钟核对、未回顾的国策失败、待今日确认。
///
/// 挂在目的地页头下方（而非页头之上），用中性分段白卡单行呈现：没有提醒时
/// 高度严格为零，有提醒时与下方内容一起滚动，不压低页头基线，也不堆砌
/// 潜规则副标题。
class PactaStartupAlerts extends StatelessWidget {
  const PactaStartupAlerts({
    super.key,
    required this.focusRepository,
    required this.nationalFocusRepository,
    required this.displayTimeZoneId,
    required this.checkpointTimeZoneId,
    required this.onOpenNationalFocus,
    this.bottomSpacing = PactaSpacing.md,
    this.showDailyConfirmation = true,
  });

  final FocusRepository focusRepository;
  final NationalFocusRepository nationalFocusRepository;
  final String displayTimeZoneId;
  final String checkpointTimeZoneId;

  /// 待确认提醒的去向：切到践行 → 国策树。
  final VoidCallback onOpenNationalFocus;

  /// 有提醒时与下方第一张卡片之间的间距；无提醒时不占任何高度。
  final double bottomSpacing;

  /// 国策树页自身已用同款横幅承载「点击即确认」，因此树页不再重复展示
  /// 仅用于跳转的待确认提醒。
  final bool showDailyConfirmation;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return StreamBuilder<List<FocusClockReviewCase>>(
      stream: focusRepository.watchClockReviewCases(),
      builder: (context, clockSnapshot) {
        final clockCases = clockSnapshot.data ?? const <FocusClockReviewCase>[];
        return StreamBuilder<List<NationalFocusFailure>>(
          stream: nationalFocusRepository.watchFailures(),
          builder: (context, failureSnapshot) {
            final pendingBatches = <String>{
              for (final failure
                  in failureSnapshot.data ?? const <NationalFocusFailure>[])
                if (failure.needsReflection) failure.batchId,
            };
            return StreamBuilder<List<NationalFocusCard>>(
              stream: nationalFocusRepository.watchTreeCards(),
              builder: (context, cardsSnapshot) {
                final pendingDaily =
                    (cardsSnapshot.data ?? const <NationalFocusCard>[])
                        .where(
                          (card) =>
                              card.state ==
                              NationalFocusCardState.pendingTodayConfirmation,
                        )
                        .length;
                final items = <Widget>[
                  if (clockCases.isNotEmpty)
                    ListTile(
                      leading: Icon(
                        Icons.schedule_outlined,
                        size: PactaIconSizes.md,
                        color: colors.onSurfaceVariant,
                      ),
                      title: Text(
                        '${clockCases.length} 段专注时间待核对',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Icon(
                        Icons.chevron_right,
                        size: PactaIconSizes.compact,
                        color: colors.onSurfaceVariant,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => FocusClockReviewPage(
                            repository: focusRepository,
                            displayTimeZoneId: displayTimeZoneId,
                          ),
                        ),
                      ),
                    ),
                  if (pendingBatches.isNotEmpty)
                    ListTile(
                      key: const ValueKey('board-failure-review-hint'),
                      leading: Icon(
                        Icons.history_toggle_off,
                        size: PactaIconSizes.md,
                        color: colors.onSurfaceVariant,
                      ),
                      title: Text(
                        '${pendingBatches.length} 组国策失败待回顾',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Icon(
                        Icons.chevron_right,
                        size: PactaIconSizes.compact,
                        color: colors.onSurfaceVariant,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NationalFocusFailureHistoryPage(
                            repository: nationalFocusRepository,
                            displayTimeZoneId: displayTimeZoneId,
                            accountCheckpointTimeZoneId: checkpointTimeZoneId,
                          ),
                        ),
                      ),
                    ),
                  if (showDailyConfirmation && pendingDaily > 0)
                    PactaDailyConfirmationTile(
                      key: const ValueKey(
                        'pacta-startup-alert-daily-confirmation',
                      ),
                      pendingCount: pendingDaily,
                      onTap: onOpenNationalFocus,
                    ),
                ];
                if (items.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: EdgeInsets.only(bottom: bottomSpacing),
                  child: PactaGroupedList(children: items),
                );
              },
            );
          },
        );
      },
    );
  }
}
