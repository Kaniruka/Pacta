import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart'
    show LoadingIndicator, LoadingIndicatorTheme, LoadingIndicatorThemeData;

/// M3 Expressive 形变加载指示的共享封装。
///
/// Flutter SDK 自带的 `material` 尚未提供 Expressive loading indicator；官方
/// 实现在 `material_ui` 包（Compose Material3 的 Dart 移植）。这里显式给出颜色、
/// 尺寸与容器形态，并用 [LoadingIndicatorTheme] 阻断该包回退到它自带的 Theme：
/// 本项目的主题来自 `flutter/material`，没有 `material_ui` 的 Theme 祖先。
class PactaExpressiveLoadingIndicator extends StatelessWidget {
  const PactaExpressiveLoadingIndicator({
    super.key,
    this.value,
    this.contained = false,
    this.size = 48,
    this.semanticsLabel,
  });

  /// 非空为确定进度（0 到 1），空值循环播放形变。
  final double? value;

  /// `true` 时在浅色圆形底座上绘制形变形状。
  final bool contained;

  final double size;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final data = LoadingIndicatorThemeData(
      color: contained ? colors.onPrimaryContainer : colors.primary,
      containerColor: contained ? colors.primaryContainer : null,
      containerShape: contained ? const StadiumBorder() : null,
      constraints: BoxConstraints.tightFor(width: size, height: size),
    );
    final indicator = contained
        ? LoadingIndicator.contained(
            value: value,
            color: data.color,
            containerColor: data.containerColor,
            containerShape: data.containerShape,
            constraints: data.constraints,
            semanticsLabel: semanticsLabel,
          )
        : LoadingIndicator(
            value: value,
            color: data.color,
            constraints: data.constraints,
            semanticsLabel: semanticsLabel,
          );
    return LoadingIndicatorTheme(data: data, child: indicator);
  }
}
