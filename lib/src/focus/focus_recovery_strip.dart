import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';

enum FocusRecoveryStripTone { primary, secondary }

/// Compact recovery strip for an unfinished session or a waiting appointment.
///
/// 圆角容器 + 左侧“标题 / 任务名”双行文本，右侧放唯一主操作；不再用
/// 左单边竖条强调，避免圆角容器上出现月牙状的边缘。纵向 padding 压到
/// 4dp，使双行文本与 3 个按钮同时存在时仍保住专注链首屏的一屏高度。
class FocusRecoveryStrip extends StatelessWidget {
  const FocusRecoveryStrip({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.actions = const [],
    this.tone = FocusRecoveryStripTone.primary,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final List<Widget> actions;
  final FocusRecoveryStripTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final primary = tone == FocusRecoveryStripTone.primary;
    final background = primary
        ? colors.primaryContainer
        : colors.secondaryContainer;
    final foreground = primary
        ? colors.onPrimaryContainer
        : colors.onSecondaryContainer;
    return Container(
      margin: const EdgeInsets.only(top: PactaSpacing.xs),
      padding: const EdgeInsets.fromLTRB(
        PactaSpacing.md,
        PactaSpacing.xs,
        PactaSpacing.xs,
        PactaSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(PactaSpacing.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: PactaSpacing.xxs),
                child: Icon(
                  icon,
                  size: PactaIconSizes.compact,
                  color: foreground,
                ),
              ),
              const SizedBox(width: PactaSpacing.sm),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      // 标题用 titleSmall，副标题用 bodySmall：层级靠字阶，
                      // 不靠加粗或字色堆叠。
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: foreground,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: foreground.withValues(alpha: .85),
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing case final action?) ...[
                const SizedBox(width: PactaSpacing.sm),
                action,
              ],
            ],
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: PactaSpacing.xxs),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: PactaSpacing.xs,
              runSpacing: PactaSpacing.xs,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}
