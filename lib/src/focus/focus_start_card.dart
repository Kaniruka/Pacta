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
  });

  final int taskCount;
  final bool busy;
  final VoidCallback onPressed;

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
          padding: const EdgeInsets.all(PactaSpacing.lg),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: PactaSpacing.md,
            runSpacing: PactaSpacing.md,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '开始一次专注',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: foreground,
                    ),
                  ),
                  const SizedBox(height: PactaSpacing.xxs),
                  Text(
                    '可选任务 $taskCount 个',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: foreground,
                    ),
                  ),
                ],
              ),
              FilledButton.icon(
                key: const ValueKey('focus-task-picker-entry'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: busy ? null : onPressed,
                icon: const Icon(Icons.play_arrow, size: PactaIconSizes.sm),
                label: const Text('选择任务'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
