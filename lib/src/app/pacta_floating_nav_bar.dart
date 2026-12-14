import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_motion.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import 'pacta_destinations.dart';

/// 移动端（窄于 [PactaSpacing.navigationRailBreakpoint]）悬浮胶囊底栏。
///
/// Telegram / Google 风格的纯色悬浮胶囊：亮色纯白表面只保留一层轻黑投影，
/// 暗色取深灰表面并带 1dp 微弱边缘。选中项是一整枚**图文同包**的内层胶囊，
/// 图标与标题一起被包住，标题绝不悬在胶囊外；「我的」在有头像时直接显示
/// 账号头像。Android 上不使用持续 `BackdropFilter`，滚动内容经过时不会触发
/// 逐帧模糊。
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
  static const double height = 58;

  /// 胶囊左右边距。
  static const double horizontalMargin = 20;

  /// 胶囊距安全区底部的间距。
  static const double bottomMargin = 14;

  /// 内层选中胶囊与外层胶囊之间保留的呼吸缝。
  static const double contentPadding = 4;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        horizontalMargin,
        0,
        horizontalMargin,
        bottomMargin,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: dark ? const Color(0xff1e222a) : Colors.white,
          borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
          border: dark
              ? Border.all(color: PactaSurfaces.glassBarEdgeDark)
              : null,
          boxShadow: [
            BoxShadow(
              color: dark
                  ? PactaSurfaces.glassShadowFarDark
                  : PactaSurfaces.glassShadowFarLight,
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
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
    );
  }
}

/// 底栏与宽屏 `NavigationRail` 共用的「我的」头像。
///
/// 有头像时渲染 22dp 圆形头像，选中时外包 1.5dp 主蓝圆环；无头像时回退到
/// 对应状态的 person 图标，与其它目的地保持同一视觉重量。
class PactaNavAvatar extends StatelessWidget {
  const PactaNavAvatar({
    super.key,
    required this.bytes,
    required this.selected,
  });

  final Uint8List? bytes;
  final bool selected;

  static const double diameter = 22;
  static const double ringWidth = 1.5;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final avatarBytes = bytes;
    if (avatarBytes == null) {
      return Icon(
        selected ? Icons.person : Icons.person_outline,
        size: PactaIconSizes.compact,
        color: selected ? colors.primary : colors.onSurfaceVariant,
      );
    }
    return SizedBox(
      width: diameter,
      height: diameter,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          ClipOval(
            child: Image(
              image: MemoryImage(avatarBytes),
              width: diameter,
              height: diameter,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
          // 圆环画在 22dp 头像框外沿，不参与列高计算：58dp 底栏内
          // 选中态也不会把「图标 + 标题」挤出胶囊。
          if (selected)
            Positioned(
              left: -ringWidth,
              top: -ringWidth,
              right: -ringWidth,
              bottom: -ringWidth,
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
    final leading = avatarBytes == null
        ? Icon(
            selected ? destination.selectedIcon : destination.icon,
            size: PactaIconSizes.compact,
            color: selected ? colors.primary : colors.onSurfaceVariant,
          )
        : PactaNavAvatar(bytes: avatarBytes, selected: selected);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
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
              color: selected
                  ? colors.primary.withValues(alpha: dark ? 0.22 : 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
