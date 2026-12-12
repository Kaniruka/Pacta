import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';

/// The pinned start action: choosing a task never requires scrolling away.
class FocusStartBar extends StatelessWidget {
  const FocusStartBar({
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
    final surfaces = PactaSurfaces.of(context);
    final gutter = PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width);
    // 悬浮卡片：左右留 gutter、底部留一档边距，四周统一 20dp 圆角 + 投影，
    // 与页面卡片同一半径，不再贴边成一条通栏操作区。底部另加外壳注入的
    // 底栏内边距：正文铺到悬浮胶囊下方后，固定操作条仍停在胶囊上方。
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          gutter,
          PactaSpacing.xs,
          gutter,
          PactaSpacing.md + PactaSpacing.bottomBarInset(context),
        ),
        child: Material(
          key: const ValueKey('focus-start-bar'),
          color: surfaces.actionBar,
          elevation: 3,
          shadowColor: surfaces.actionBarShadow,
          borderRadius: BorderRadius.circular(PactaSpacing.cardRadius),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              PactaSpacing.lg,
              PactaSpacing.sm,
              PactaSpacing.lg,
              PactaSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: PactaSpacing.sm,
                  runSpacing: PactaSpacing.xs,
                  children: [
                    // 操作区标题保持 titleMedium；主操作由下方 48dp 按钮承担。
                    Text('开始一次专注', style: theme.textTheme.titleMedium),
                    Text(
                      '可选任务 $taskCount 个',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PactaSpacing.xs),
                FilledButton.icon(
                  key: const ValueKey('focus-task-picker-entry'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: busy ? null : onPressed,
                  icon: const Icon(
                    Icons.playlist_play,
                    size: PactaIconSizes.sm,
                  ),
                  label: const Text('选择任务'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
