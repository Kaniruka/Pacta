import 'package:flutter/material.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_motion.dart';
import '../theme/pacta_spacing.dart';

/// 分段胶囊的一枚标签：选中态用主色容器，未选中态保持中性表面。
///
/// 胶囊是顶槽的页签，不是主操作：高度 34dp、横向 12dp 内边距，选中不只
/// 靠颜色表达——[Semantics] 同时给出 selected 状态。
class BoardTopSlotPill extends StatelessWidget {
  const BoardTopSlotPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      // 底色随选中态 180ms 过渡；水波纹挂在透明 Material 上，
      // 仍显示在动画底色之上，不因背景变成动画组件而消失。
      child: AnimatedContainer(
        duration: PactaMotion.selectionDuration,
        curve: PactaMotion.curve,
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 34),
              child: Padding(
                // 全角右括号自带半格右侧字宽：仅收紧右内边距做光学居中，
                // 其余标签保持左右对称。
                padding: label.endsWith('）')
                    ? const EdgeInsets.fromLTRB(12, 6, 8, 6)
                    : const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: selected
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                      fontWeight: selected
                          ? PactaFonts.semibold
                          : PactaFonts.medium,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
