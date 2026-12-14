import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_surfaces.dart';

/// 全站统一的圆形浮钮：48dp 命中区居中包裹 40dp 圆形表面。
///
/// 默认外观供全幅画布上的悬浮工具使用：亮色纯白表面与单层柔和近影、
/// 无硬边框；暗色 `surfaceContainerHigh` 配 1dp 极细边框。返回键传
/// [tonal]：亮暗都取比页面深一档的 `surfaceContainer` 纯色填充，零投影
/// 零描边，顶栏只留一个安静的圆形底。
class PactaCircleIconButton extends StatelessWidget {
  const PactaCircleIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.tonal = false,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;

  /// 扁平 Tonal 填充：用于返回键，去除纯白浮层与投影。
  final bool tonal;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: PactaIconSizes.compact),
      style: ButtonStyle(
        fixedSize: const WidgetStatePropertyAll(Size(40, 40)),
        minimumSize: const WidgetStatePropertyAll(Size(40, 40)),
        maximumSize: const WidgetStatePropertyAll(Size(40, 40)),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        tapTargetSize: MaterialTapTargetSize.padded,
        backgroundColor: WidgetStatePropertyAll(
          tonal
              ? colors.surfaceContainer
              : (dark ? colors.surfaceContainerHigh : Colors.white),
        ),
        foregroundColor: WidgetStatePropertyAll(colors.onSurface),
        elevation: WidgetStatePropertyAll(tonal || dark ? 0.0 : 2),
        shadowColor: const WidgetStatePropertyAll(
          PactaSurfaces.glassShadowFarLight,
        ),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: const WidgetStatePropertyAll(CircleBorder()),
        side: WidgetStatePropertyAll(
          tonal || !dark
              ? BorderSide.none
              : BorderSide(color: colors.outlineVariant),
        ),
      ),
    );
  }
}

/// 二级页 AppBar 的统一返回键：40dp 扁平 Tonal 圆钮。
///
/// `Center` 是必需的：AppBar 会给 leading 一整个槽位的紧约束，直接交给
/// `IconButton` 会把 40dp 的 Material 拉满槽宽，圆形因此贴边并挤压标题。
/// 松开约束后圆钮保持 40dp，48dp 命中区在槽位内居中。
///
/// 不能返回时（页面本身是栈底）不渲染，避免出现点了没反应的返回按钮。
class PactaBackButton extends StatelessWidget {
  const PactaBackButton({super.key, this.onPressed});

  /// 自定义退出路径（如未保存拦截）；为空时等价系统返回。
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    if (!Navigator.of(context).canPop()) return const SizedBox.shrink();
    return Center(
      child: PactaCircleIconButton(
        icon: Icons.arrow_back,
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        tonal: true,
        onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      ),
    );
  }
}
