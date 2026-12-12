import 'package:flutter/material.dart';

import '../board/board_review_prompts.dart';
import '../focus/focus_repository.dart';
import '../national_focus/national_focus_models.dart';
import '../national_focus/national_focus_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';

/// 启动目的地顶部的条件提醒：时钟核对、未回顾的国策失败、待今日确认。
///
/// 这些入口原先只挂在看板上；看板让位给数据后，它们跟随用户设置的启动
/// 目的地出现在首屏顶部，任何操作入口都不会因此丢失。前两类复用看板的
/// [PactaFocusClockReviewPrompt] / [PactaFailureReviewPrompt]，只在这里补
/// 首屏的顶部间距；没有内容时整块高度为零，首屏不预留空位。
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
    // 间距挂在有内容的提醒上：没有提醒时整块高度为零，首屏不多出一档
    // 空顶（页头与其它目的地保持同一 y 坐标）。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 间距挂在各自「有内容」的分支里，而不是外面套一层 Padding：没有
        // 提醒时整块高度为零，页头与其它目的地保持同一 y 坐标。
        PactaFocusClockReviewPrompt(
          repository: focusRepository,
          displayTimeZoneId: displayTimeZoneId,
          topSpacing: PactaSpacing.md,
        ),
        PactaFailureReviewPrompt(
          repository: nationalFocusRepository,
          displayTimeZoneId: displayTimeZoneId,
          checkpointTimeZoneId: checkpointTimeZoneId,
          topSpacing: PactaSpacing.md,
        ),
        _DailyConfirmationAlert(
          repository: nationalFocusRepository,
          onOpen: onOpenNationalFocus,
        ),
      ],
    );
  }
}

/// 今日确认提醒：只在确实有待确认节点时出现。
///
/// 国策树自己顶部的「确认（N）」胶囊仍是执行入口；这里只负责把用户带到
/// 那里，不重复确认动作，也不解释结算规则。顶部间距挂在卡片本身：没有
/// 待确认节点时整块高度为零。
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
