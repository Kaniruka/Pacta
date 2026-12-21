import 'package:flutter/material.dart';

import '../theme/pacta_motion.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_page_header.dart';
import '../ui/practice_canvas_chrome.dart';

class PracticePage extends StatelessWidget {
  const PracticePage({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.immersive,
    required this.nationalFocus,
    required this.focusChain,
  });

  final PracticeView selected;
  final ValueChanged<PracticeView> onSelected;

  /// 沉浸画布由外壳持有：树页与底栏、页头共用同一份显隐状态。
  final ValueNotifier<bool> immersive;
  final Widget nationalFocus;
  final Widget focusChain;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final gutter = PactaSpacing.gutterFor(media.size.width);
    return PracticeCanvasChrome(
      immersive: immersive,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IndexedStack(
            key: const ValueKey('practice-views'),
            index: selected.index,
            children: [
              TickerMode(
                enabled: selected == PracticeView.tree,
                child: nationalFocus,
              ),
              TickerMode(
                enabled: selected == PracticeView.focus,
                child: focusChain,
              ),
            ],
          ),
          Positioned(
            // 画布目的地由外壳放开顶部安全区，让画布铺到状态栏下方；
            // 浮层页头自己让出 `padding.top`，与画布取景的 `topInset` 同源。
            top: media.padding.top + PactaSpacing.lg,
            left: 0,
            right: 0,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: PactaSpacing.maxContentWidth,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: gutter),
                  child: ValueListenableBuilder<bool>(
                    valueListenable: immersive,
                    builder: (context, hidden, child) => IgnorePointer(
                      ignoring: hidden,
                      child: AnimatedSlide(
                        offset: hidden ? const Offset(0, -0.2) : Offset.zero,
                        duration: PactaMotion.selectionDuration,
                        curve: PactaMotion.curve,
                        child: AnimatedOpacity(
                          opacity: hidden ? 0 : 1,
                          duration: PactaMotion.selectionDuration,
                          curve: PactaMotion.curve,
                          child: child,
                        ),
                      ),
                    ),
                    child: PactaPageHeader(
                      title: '践行',
                      trailing: PracticeSwitcher(
                        selected: selected,
                        onSelected: onSelected,
                      ),
                    ),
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
}

/// 目的地内的分段切换：与计划页使用同一种 `SegmentedButton`。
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
    return SegmentedButton<PracticeView>(
      key: const ValueKey('practice-switcher'),
      showSelectedIcon: false,
      segments: [
        for (final view in PracticeView.values)
          ButtonSegment(
            value: view,
            icon: Icon(view.icon),
            label: KeyedSubtree(
              key: ValueKey('practice-switcher-${view.name}'),
              child: Text(view.label),
            ),
          ),
      ],
      selected: {selected},
      onSelectionChanged: (selection) => onSelected(selection.first),
    );
  }
}
