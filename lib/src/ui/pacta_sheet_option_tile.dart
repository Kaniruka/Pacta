import 'package:flutter/material.dart';

import '../theme/pacta_motion.dart';
import '../theme/pacta_spacing.dart';

/// 底部抽屉中的单选/复选/图标列表行。
///
/// 抽屉正文已经提供 20dp 水平基准线；高亮底块外缘与这条基准线同线，内部
/// 再留 [PactaSpacing.sheetOptionHorizontalPadding] 的对称水平内边距。选中与
/// 未选中行复用同一内边距，切换选项时单选框、文案与右侧状态胶囊不会横移。
/// 标题与副标题使用 `Expanded` + 行数上限，右侧胶囊不会把文案挤成孤字。
class PactaSheetOptionTile extends StatelessWidget {
  const PactaSheetOptionTile({
    super.key,
    this.tileKey,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.enabled = true,
    this.destructive = false,
    this.titleMaxLines = 2,
    this.subtitleMaxLines = 2,
  });

  final Key? tileKey;
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  final bool enabled;
  final bool destructive;
  final int titleMaxLines;
  final int subtitleMaxLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = destructive && enabled
        ? colors.error
        : (enabled
              ? colors.onSurface
              : colors.onSurface.withValues(alpha: 0.38));
    final secondary = destructive && enabled
        ? colors.error.withValues(alpha: 0.85)
        : colors.onSurfaceVariant;
    final radius = BorderRadius.circular(PactaSpacing.menuItemRadius);
    final trailingWidget = trailing;

    Widget buildRow({double? trailingMaxWidth}) => Row(
      children: [
        if (leading != null) ...[
          leading!,
          const SizedBox(width: PactaSpacing.sheetOptionLeadingGap),
        ],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: titleMaxLines,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: foreground,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: PactaSpacing.xxs),
                Text(
                  subtitle!,
                  maxLines: subtitleMaxLines,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: secondary),
                ),
              ],
            ],
          ),
        ),
        if (trailingWidget != null) ...[
          const SizedBox(width: PactaSpacing.sm),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: trailingMaxWidth ?? double.infinity,
            ),
            child: trailingWidget,
          ),
        ],
      ],
    );

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: tileKey,
        onTap: enabled ? onTap : null,
        borderRadius: radius,
        child: AnimatedContainer(
          duration: PactaMotion.selectionDuration,
          curve: PactaMotion.curve,
          decoration: BoxDecoration(
            color: selected
                ? colors.primary.withValues(
                    alpha: theme.brightness == Brightness.dark ? 0.22 : 0.08,
                  )
                : Colors.transparent,
            borderRadius: radius,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: PactaSpacing.sheetOptionMinHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PactaSpacing.sheetOptionHorizontalPadding,
                vertical: PactaSpacing.sheetOptionVerticalPadding,
              ),
              child: trailingWidget == null
                  ? buildRow()
                  : LayoutBuilder(
                      builder: (context, constraints) => buildRow(
                        trailingMaxWidth: constraints.maxWidth * 0.45,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 与抽屉 20dp 基准线对齐的单选圆点：视觉圆左缘贴齐行首。
class PactaSheetRadio<T> extends StatelessWidget {
  const PactaSheetRadio({super.key, required this.value});

  final T value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 20,
    height: 20,
    child: OverflowBox(
      maxWidth: 40,
      maxHeight: 40,
      child: Radio<T>(
        value: value,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
  );
}

/// 与抽屉 20dp 基准线对齐的复选方框：视觉方框左缘贴齐行首。
class PactaSheetCheckbox extends StatelessWidget {
  const PactaSheetCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.tristate = false,
  });

  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final bool tristate;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 20,
    height: 20,
    child: OverflowBox(
      maxWidth: 40,
      maxHeight: 40,
      child: Checkbox(
        value: value,
        tristate: tristate,
        onChanged: onChanged,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
  );
}
