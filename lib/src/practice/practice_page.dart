import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_page_header.dart';
import '../ui/practice_canvas_chrome.dart';

class PracticePage extends StatefulWidget {
  const PracticePage({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.nationalFocus,
    required this.focusChain,
  });

  final PracticeView selected;
  final ValueChanged<PracticeView> onSelected;
  final Widget nationalFocus;
  final Widget focusChain;

  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  /// 国策树的「沉浸画布」也收起这枚切换器：切换器是画布浮层的一部分，
  /// 而不是独立占一行高度的页头。
  final ValueNotifier<bool> _immersive = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _immersive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final gutter = PactaSpacing.gutterFor(media.size.width);
    return PracticeCanvasChrome(
      immersive: _immersive,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IndexedStack(
            key: const ValueKey('practice-views'),
            index: widget.selected.index,
            children: [widget.nationalFocus, widget.focusChain],
          ),
          Positioned(
            top: media.padding.top + PactaSpacing.lg,
            left: gutter,
            child: ValueListenableBuilder<bool>(
              valueListenable: _immersive,
              builder: (context, immersive, child) => IgnorePointer(
                ignoring: immersive,
                child: AnimatedOpacity(
                  opacity: immersive ? 0 : 1,
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutCubic,
                  child: child,
                ),
              ),
              child: SizedBox(
                height: PactaPageHeader.resolveRowHeight(context),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: PracticeSwitcher(
                    selected: widget.selected,
                    onSelected: widget.onSelected,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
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
      color: colors.surfaceContainerHigh,
      elevation: 2,
      shadowColor: colors.shadow,
      shape: StadiumBorder(side: BorderSide(color: colors.outlineVariant)),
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
        borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(
            horizontal: PactaSpacing.md,
            vertical: 3,
          ),
          decoration: BoxDecoration(
            color: selected ? colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: PactaSurfaces.raisedShadowLight,
                      blurRadius: 3,
                      offset: Offset(0, 1),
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
