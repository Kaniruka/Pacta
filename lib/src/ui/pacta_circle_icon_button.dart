import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_surfaces.dart';

/// 全站统一的圆形浮钮：48dp 命中区居中包裹 40dp 圆形表面。
///
/// 亮色取纯白表面与单层柔和近影、无硬边框；暗色取 `surfaceContainerHigh`
/// 表面与 1dp `outlineVariant` 极细边框。二级页 AppBar 返回键与全幅画布上
/// 的悬浮图标操作都从这里取同一套外观。
class PactaCircleIconButton extends StatelessWidget {
  const PactaCircleIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;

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
          dark ? colors.surfaceContainerHigh : Colors.white,
        ),
        foregroundColor: WidgetStatePropertyAll(colors.onSurface),
        elevation: WidgetStatePropertyAll(dark ? 0.0 : 2),
        shadowColor: const WidgetStatePropertyAll(
          PactaSurfaces.glassShadowFarLight,
        ),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: const WidgetStatePropertyAll(CircleBorder()),
        side: WidgetStatePropertyAll(
          dark ? BorderSide(color: colors.outlineVariant) : BorderSide.none,
        ),
      ),
    );
  }
}

/// 二级页 AppBar 的统一返回键：与 [PactaCircleIconButton] 同一外观。
///
/// 不能返回时（页面本身是栈底）不渲染，避免出现点了没反应的返回按钮。
class PactaBackButton extends StatelessWidget {
  const PactaBackButton({super.key, this.onPressed});

  /// 自定义退出路径（如未保存拦截）；为空时等价系统返回。
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    if (!Navigator.of(context).canPop()) return const SizedBox.shrink();
    return PactaCircleIconButton(
      icon: Icons.arrow_back,
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    );
  }
}
