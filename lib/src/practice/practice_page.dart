import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';

/// 践行目的地：在 `国策树 ⇄ 专注链` 两个视图之间就地切换。
///
/// 切换器是目的地内部的一枚分段胶囊，不再各占一枚底栏入口；两页用
/// [IndexedStack] 常驻，来回切换保留各自滚动位置与展开状态。选中视图由
/// 外壳持有，启动告警因此也能直接把用户送到国策树。
class PracticePage extends StatelessWidget {
  const PracticePage({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.nationalFocus,
    required this.focusChain,
    this.showSwitcher = true,
  });

  final PracticeView selected;
  final ValueChanged<PracticeView> onSelected;
  final Widget nationalFocus;
  final Widget focusChain;

  /// 全幅画布（沉浸态、二级冻结树）会自己隐藏切换器；默认显示。
  final bool showSwitcher;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showSwitcher)
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: PactaSpacing.maxContentWidth,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width),
                  0,
                  PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width),
                  0,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: PracticeSwitcher(
                    selected: selected,
                    onSelected: onSelected,
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: IndexedStack(
            key: const ValueKey('practice-views'),
            index: selected.index,
            children: [nationalFocus, focusChain],
          ),
        ),
      ],
    );
  }
}

/// 践行内部视图。
enum PracticeView {
  tree,
  focus;

  String get label => switch (this) {
    PracticeView.tree => '国策树',
    PracticeView.focus => '专注链',
  };

  IconData get icon => switch (this) {
    PracticeView.tree => Icons.account_tree_outlined,
    PracticeView.focus => Icons.bolt_outlined,
  };

  IconData get selectedIcon => switch (this) {
    PracticeView.tree => Icons.account_tree,
    PracticeView.focus => Icons.bolt,
  };
}

/// 目的地内的分段胶囊：图标 + 标签，选中项整枚胶囊包住内容。
class PracticeSwitcher extends StatelessWidget {
  const PracticeSwitcher({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final PracticeView selected;
  final ValueChanged<PracticeView> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final view in PracticeView.values)
              _SwitcherSegment(
                view: view,
                selected: view == selected,
                onTap: () => onSelected(view),
              ),
          ],
        ),
      ),
    );
  }
}

class _SwitcherSegment extends StatelessWidget {
  const _SwitcherSegment({
    required this.view,
    required this.selected,
    required this.onTap,
  });

  final PracticeView view;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = selected ? colors.onSurface : colors.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: view.label,
      child: InkWell(
        key: ValueKey('practice-switcher-${view.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(
            horizontal: PactaSpacing.md,
            vertical: 3,
          ),
          decoration: BoxDecoration(
            color: selected ? colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? view.selectedIcon : view.icon,
                size: PactaIconSizes.micro,
                color: foreground,
              ),
              const SizedBox(width: 6),
              Text(
                view.label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: foreground,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
