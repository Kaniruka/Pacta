import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';

/// 中性提示卡片：一行说明配信息图标，不抢主内容层级。
class PactaInfoCallout extends StatelessWidget {
  const PactaInfoCallout({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(PactaSpacing.menuItemRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(PactaSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: PactaIconSizes.sm,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: PactaSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 内联错误条：与表单/列表同宽的浅红底提示。
class PactaInlineError extends StatelessWidget {
  const PactaInlineError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(PactaSpacing.menuItemRadius),
    ),
    child: Padding(
      padding: const EdgeInsets.all(PactaSpacing.md),
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
      ),
    ),
  );
}
