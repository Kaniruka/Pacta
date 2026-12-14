import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';

/// 专注链首屏的顶部行动卡：开始专注不再依赖停靠在底部的固定操作条，
/// 因此滚动目的地不会在悬浮胶囊底栏上方再叠一层 FAB/操作栏。
class FocusStartCard extends StatelessWidget {
  const FocusStartCard({
    super.key,
    required this.taskCount,
    required this.busy,
    required this.onPressed,
    required this.onHistory,
  });

  final int taskCount;
  final bool busy;
  final VoidCallback onPressed;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = colors.onPrimaryContainer;
    return Material(
      key: const ValueKey('focus-start-card'),
      color: colors.primaryContainer,
      borderRadius: BorderRadius.circular(PactaSpacing.cardRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: busy ? null : onPressed,
        child: Padding(
          // 纵向收 4dp：360×800 首屏要同时容纳行动卡、三条链与许可入口。
          padding: const EdgeInsets.symmetric(
            horizontal: PactaSpacing.lg,
            vertical: PactaSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '开始一次专注',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: foreground,
                      ),
                    ),
                  ),
                  const SizedBox(width: PactaSpacing.sm),
                  TextButton.icon(
                    key: const ValueKey('focus-history-entry'),
                    style: TextButton.styleFrom(
                      foregroundColor: foreground,
                      backgroundColor: colors.surface.withValues(alpha: 0.28),
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: PactaSpacing.md,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.history, size: PactaIconSizes.sm),
                    label: const Text('历史'),
                    onPressed: onHistory,
                  ),
                ],
              ),
              const SizedBox(height: PactaSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '可选任务 $taskCount 个',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: foreground,
                      ),
                    ),
                  ),
                  const SizedBox(width: PactaSpacing.sm),
                  FilledButton.icon(
                    key: const ValueKey('focus-task-picker-entry'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: busy ? null : onPressed,
                    icon: const Icon(Icons.play_arrow, size: PactaIconSizes.sm),
                    label: const Text('选择任务'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
