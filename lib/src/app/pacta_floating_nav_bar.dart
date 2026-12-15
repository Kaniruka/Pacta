import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_motion.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import 'pacta_destinations.dart';

Color _navUnselectedIconColor(ColorScheme colors) =>
    colors.onSurfaceVariant.withValues(alpha: 0.72);

/// 移动端（窄于 [PactaSpacing.navigationRailBreakpoint]）悬浮胶囊底栏。
///
/// Telegram / Google 风格的磨砂悬浮胶囊：半透明表面叠加小范围
/// `BackdropFilter`、1dp 高光描边与双层柔和阴影，选中项是一整枚**图文同包**
/// 的同心高亮胶囊。只在底栏小区域模糊，不涉及全幅画布平移。
class PactaFloatingNavBar extends StatelessWidget {
  const PactaFloatingNavBar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.profileAvatarBytes,
  });

  final PactaDestination selected;
  final ValueChanged<PactaDestination> onSelected;

  /// 「我的」目的地的账号头像；为空时回退到 person 图标。
  final Uint8List? profileAvatarBytes;

  /// 胶囊高度：`Scaffold.extendBody` 按它加安全区注入底部内边距。
  static const double height = 60;

  /// 胶囊左右边距：窄屏与页面 16dp gutter 对齐；720–839dp 跟随页面 24dp gutter。
  static const double horizontalMargin = PactaSpacing.compactGutter;

  /// 胶囊距安全区底部的间距；与 [height] 相加保持原底栏总占位 72dp。
  static const double bottomMargin = PactaSpacing.md;

  /// 内层选中胶囊与外层胶囊之间保留的呼吸缝。
  static const double contentPadding = PactaSpacing.xs;

  /// 底栏磨砂模糊半径。
  static const double blurSigma = 18;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(PactaSpacing.pillRadius);
    final fill = dark
        ? PactaSurfaces.glassBarFillDark
        : PactaSurfaces.glassBarFillLight;
    final edge = dark
        ? PactaSurfaces.glassBarEdgeDark
        : PactaSurfaces.glassBarEdgeLight;
    final horizontalMargin = PactaSpacing.gutterFor(
      MediaQuery.sizeOf(context).width,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalMargin,
        0,
        horizontalMargin,
        bottomMargin,
      ),
      child: DecoratedBox(
        key: const ValueKey('floating-nav-surface'),
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: dark
                  ? PactaSurfaces.glassShadowFarDark
                  : PactaSurfaces.glassShadowFarLight,
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: dark
                  ? PactaSurfaces.glassShadowNearDark
                  : PactaSurfaces.glassShadowNearLight,
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(
              sigmaX: blurSigma,
              sigmaY: blurSigma,
              tileMode: TileMode.clamp,
            ),
            child: DecoratedBox(
              key: const ValueKey('floating-nav-glass'),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: radius,
                border: Border.all(color: edge),
              ),
              child: SizedBox(
                height: height,
                child: Padding(
                  padding: const EdgeInsets.all(contentPadding),
                  // 底栏是固定高度的系统级控件：2.0× 字号下不跟随正文放大，否则
                  // 图标 + 标题会撑破胶囊（12dp 溢出）。与系统标签栏同一口径，
                  // 标题仍在同一行内完整可读。
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final destination in pactaDestinations)
                          Expanded(
                            child: _FloatingNavItem(
                              destination: destination,
                              selected: destination == selected,
                              avatarBytes: destination == PactaDestination.my
                                  ? profileAvatarBytes
                                  : null,
                              onTap: () => onSelected(destination),
                            ),
                          ),
                      ],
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

/// 底栏与宽屏 `NavigationRail` 共用的「我的」头像。
///
/// 有头像时在 24dp 视觉槽内渲染圆形头像，选中时以 1.5dp 主蓝圆环内收绘制，
/// 不放大外径；无头像时回退到 24dp 线性 person 图标，与其它目的地保持同一
/// 视觉重量。
class PactaNavAvatar extends StatelessWidget {
  const PactaNavAvatar({
    super.key,
    required this.bytes,
    required this.selected,
  });

  final Uint8List? bytes;
  final bool selected;

  static const double diameter = PactaIconSizes.md;
  static const double ringWidth = 1.5;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final avatarBytes = bytes;
    if (avatarBytes == null) {
      return SizedBox(
        width: diameter,
        height: diameter,
        child: Center(
          child: Icon(
            LucideIcons.user,
            size: PactaIconSizes.md,
            color: selected ? colors.primary : _navUnselectedIconColor(colors),
          ),
        ),
      );
    }
    return SizedBox(
      width: diameter,
      height: diameter,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: EdgeInsets.all(selected ? ringWidth : 0),
            child: ClipOval(
              child: Image(
                image: MemoryImage(avatarBytes),
                width: diameter,
                height: diameter,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
            ),
          ),
          if (selected)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.primary, width: ringWidth),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FloatingNavItem extends StatelessWidget {
  const _FloatingNavItem({
    required this.destination,
    required this.selected,
    required this.avatarBytes,
    required this.onTap,
  });

  final PactaDestination destination;
  final bool selected;
  final Uint8List? avatarBytes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final leading = destination == PactaDestination.my
        ? PactaNavAvatar(bytes: avatarBytes, selected: selected)
        : Icon(
            destination.icon,
            size: PactaIconSizes.md,
            color: selected ? colors.primary : _navUnselectedIconColor(colors),
          );
    final capsuleTop = dark
        ? Color.lerp(
            colors.primaryContainer,
            colors.primary,
            0.14,
          )!.withValues(alpha: 0.96)
        : Color.lerp(
            colors.primaryContainer,
            colors.surface,
            0.35,
          )!.withValues(alpha: 0.94);
    final capsuleBottom = colors.primaryContainer.withValues(alpha: 0.88);
    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PactaSpacing.sm,
        vertical: PactaSpacing.xxs,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: PactaIconSizes.md,
            height: PactaIconSizes.md,
            child: Center(child: leading),
          ),
          const SizedBox(height: PactaSpacing.xxs),
          Text(
            destination.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: selected
                  ? colors.primary
                  : colors.onSurfaceVariant.withValues(alpha: 0.88),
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
            duration: PactaMotion.selectionDuration,
            curve: PactaMotion.curve,
            decoration: BoxDecoration(
              color: selected ? null : Colors.transparent,
              gradient: selected
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [capsuleTop, capsuleBottom],
                    )
                  : null,
              border: selected
                  ? Border.all(
                      color: dark
                          ? PactaSurfaces.glassCapsuleEdgeDark
                          : PactaSurfaces.glassCapsuleEdgeLight,
                    )
                  : null,
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: dark
                            ? PactaSurfaces.glassShadowNearDark
                            : PactaSurfaces.glassShadowNearLight,
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
              borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
