import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import 'pacta_destinations.dart';

/// 移动端（窄于 [PactaSpacing.navigationRailBreakpoint]）悬浮胶囊底栏。
///
/// Apple Liquid Glass 风格的本地化实现：外层是一枚半透明、带发丝描边与
/// 柔和投影的胶囊；选中项是一整枚**图文同包**的内层胶囊，图标与标题一起
/// 被包住，标题绝不悬在胶囊外。Android 上不使用持续 `BackdropFilter`：
/// 表面保持高不透明度并带亮色内缘，滚动内容经过时也不会触发逐帧模糊。
class PactaFloatingNavBar extends StatelessWidget {
  const PactaFloatingNavBar({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final PactaDestination selected;
  final ValueChanged<PactaDestination> onSelected;

  /// 胶囊高度：`Scaffold.extendBody` 按它加安全区注入底部内边距。
  static const double height = 62;

  /// 胶囊左右边距。
  static const double horizontalMargin = 20;

  /// 胶囊距安全区底部的间距。
  static const double bottomMargin = 14;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = PactaSurfaces.of(context);
    final dark = theme.brightness == Brightness.dark;
    // 高不透明度抬升表面：与页面底色混合后仍能看清胶囊轮廓，同时让滚动的
    // 正文在边缘只轻微透出，不依赖实时模糊。
    final fill = Color.alphaBlend(
      (dark ? colors.surfaceContainerHigh : colors.surface).withValues(
        alpha: dark ? 0.94 : 0.90,
      ),
      surfaces.page,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        horizontalMargin,
        0,
        horizontalMargin,
        bottomMargin,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
          border: Border.all(
            color: dark
                ? PactaSurfaces.glassBarEdgeDark
                : PactaSurfaces.glassBarEdgeLight,
          ),
          boxShadow: [
            BoxShadow(
              color: dark
                  ? PactaSurfaces.glassShadowFarDark
                  : PactaSurfaces.glassShadowFarLight,
              blurRadius: dark ? 34 : 30,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: dark
                  ? PactaSurfaces.glassShadowNearDark
                  : PactaSurfaces.glassShadowNearLight,
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.all(5),
            // 底栏是固定高度的系统级控件：2.0× 字号下不跟随正文放大，否则
            // 图标 + 标题会撑破胶囊（12dp 溢出）。与系统标签栏同一口径，
            // 标题仍在同一行内完整可读。
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Row(
                children: [
                  for (final destination in pactaDestinations)
                    Expanded(
                      child: _FloatingNavItem(
                        destination: destination,
                        selected: destination == selected,
                        onTap: () => onSelected(destination),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingNavItem extends StatelessWidget {
  const _FloatingNavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final PactaDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            selected ? destination.selectedIcon : destination.icon,
            size: PactaIconSizes.compact,
            color: selected ? colors.primary : colors.onSurfaceVariant,
          ),
          const SizedBox(height: PactaSpacing.xxs),
          Text(
            destination.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: selected ? colors.primary : colors.onSurfaceVariant,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Tooltip(
        message: destination.label,
        excludeFromSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('floating-nav-${destination.name}'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
            child: AnimatedContainer(
              key: selected
                  ? const ValueKey('floating-nav-active-capsule')
                  : null,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: selected
                    ? colors.primary.withValues(alpha: dark ? 0.20 : 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
                border: selected
                    ? Border.all(
                        color: dark
                            ? PactaSurfaces.glassCapsuleEdgeDark
                            : PactaSurfaces.glassCapsuleEdgeLight,
                      )
                    : null,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
