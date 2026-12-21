import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart'
    show LoadingIndicator, LoadingIndicatorTheme, LoadingIndicatorThemeData;

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';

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
    this.size = PactaIconSizes.heroLarge,
    this.color,
    this.semanticsLabel,
  });

  /// 非空为确定进度（0 到 1），空值循环播放形变。
  final double? value;

  /// `true` 时在浅色圆形底座上绘制形变形状。
  final bool contained;

  final double size;

  /// 指示器颜色；为空时按 [contained] 取主题默认色。按钮提交态应传按钮前景色。
  final Color? color;

  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final data = LoadingIndicatorThemeData(
      color: color ?? (contained ? colors.onPrimaryContainer : colors.primary),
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

/// 页面/正文级初始加载：48dp 形变指示器居中于页面背景，不显示可见文案。
class PactaPageLoadingIndicator extends StatelessWidget {
  const PactaPageLoadingIndicator({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: PactaExpressiveLoadingIndicator(
      size: PactaIconSizes.heroLarge,
      semanticsLabel: '加载中',
    ),
  );
}

/// 整页初始加载遮罩：铺满页面背景并居中显示 48dp 指示器。
///
/// 用于底层列表保持挂载（保留滚动位置与 key）时覆盖其上的加载态；
/// 作为 `Stack` 的直接子项使用。
class PactaPageLoadingOverlay extends StatelessWidget {
  const PactaPageLoadingOverlay({super.key});

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: const PactaPageLoadingIndicator(),
    ),
  );
}

/// 卡片/区块加载：卡片壳内居中 32dp 形变指示器，不显示可见文案。
///
/// 已位于 [PactaGroupedList]、Card 或抽屉卡片内时保持 [card] 为 false，
/// 由宿主提供卡片表面；需要独立卡片壳时传 true。
class PactaSectionLoadingIndicator extends StatelessWidget {
  const PactaSectionLoadingIndicator({
    super.key,
    this.card = false,
    this.padding = const EdgeInsets.all(PactaSpacing.lg),
  });

  final bool card;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding,
      child: const Center(
        child: PactaExpressiveLoadingIndicator(
          size: PactaIconSizes.lg,
          semanticsLabel: '加载中',
        ),
      ),
    );
    if (!card) return content;
    final surfaces =
        Theme.of(context).extension<PactaSurfaces>() ?? PactaSurfaces.light;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: PactaSpacing.sectionLoadingCardMinHeight,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: surfaces.card,
          borderRadius: BorderRadius.circular(PactaSpacing.cardRadius),
        ),
        child: content,
      ),
    );
  }
}

/// 行内加载前导：20dp 形变指示器，配合保留的原行文字使用。
class PactaInlineLoadingIndicator extends StatelessWidget {
  const PactaInlineLoadingIndicator({super.key});

  @override
  Widget build(BuildContext context) => const PactaExpressiveLoadingIndicator(
    size: PactaIconSizes.compact,
    semanticsLabel: '加载中',
  );
}

/// 按钮提交态指示器：20dp，跟随按钮当前前景色（含禁用态）。
class PactaButtonLoadingIndicator extends StatelessWidget {
  const PactaButtonLoadingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final foreground =
        IconTheme.of(context).color ?? DefaultTextStyle.of(context).style.color;
    return PactaExpressiveLoadingIndicator(
      size: PactaIconSizes.compact,
      color: foreground,
      semanticsLabel: '加载中',
    );
  }
}
