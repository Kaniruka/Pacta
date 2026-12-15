import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pacta_theme.dart';

/// 宽屏底部抽屉的居中限宽。
const double pactaModalSheetMaxWidth = 480;

/// 达到该逻辑宽度后，底部抽屉居中限宽；窄屏保持整屏宽。
const double pactaModalSheetWideBreakpoint = 600;

/// 宽屏居中限宽、窄屏整屏宽的底部抽屉约束。
BoxConstraints? pactaModalSheetConstraints(BuildContext context) {
  if (MediaQuery.sizeOf(context).width < pactaModalSheetWideBreakpoint) {
    return null;
  }
  return const BoxConstraints(maxWidth: pactaModalSheetMaxWidth);
}

/// 破坏性确认弹窗/抽屉主按钮的统一错误色样式。
ButtonStyle pactaDestructiveFilledButtonStyle(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: colors.error,
    foregroundColor: colors.onError,
  );
}

/// 全站统一的模态底部抽屉入口。
///
/// 强制 `showDragHandle: true`、`isScrollControlled: true`、`useSafeArea: true`
/// 与宽屏 480dp 限宽，避免各模块重复手写底栏框架。
Future<T?> showPactaModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
  bool showDragHandle = true,
  BoxConstraints? constraints,
}) {
  return showModalBottomSheet<T>(
    context: context,
    showDragHandle: showDragHandle,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    constraints: constraints ?? pactaModalSheetConstraints(context),
    builder: builder,
  );
}

/// 全站统一的底部抽屉内容骨架：
/// - 标题固定 `titleLarge` semibold（与 AppBar / Dialog 同阶）；
/// - 可选 `bodySmall` + `onSurfaceVariant` 简短副标题（紧随标题 4dp）；
/// - 右上角默认带 48×48dp 收回图标（`Icons.keyboard_arrow_down`），取消底部裸「关闭」；
/// - 自带安全区、软键盘 `viewInsets` 避让与最大 85% 高度防溢出。
class PactaModalSheet extends StatelessWidget {
  const PactaModalSheet({
    super.key,
    this.sheetKey,
    this.title,
    this.titleWidget,
    this.subtitle,
    this.showCloseButton = true,
    this.closeButtonKey,
    this.onClose,
    this.headerActions = const <Widget>[],
    this.footer,
    this.scrollController,
    this.scrollable = true,
    this.scrollableHeader = false,
    this.maxHeightFactor = 0.85,
    this.fixedHeightFactor,
    this.contentPadding = PactaSpacing.modalSheetContentInsets,
    this.footerPadding = PactaSpacing.modalSheetFooterInsets,
    required this.child,
  }) : assert(title != null || titleWidget != null);

  final Key? sheetKey;
  final String? title;
  final Widget? titleWidget;
  final String? subtitle;
  final bool showCloseButton;
  final Key? closeButtonKey;
  final VoidCallback? onClose;
  final List<Widget> headerActions;
  final Widget? footer;
  final ScrollController? scrollController;
  final bool scrollable;
  final bool scrollableHeader;
  final double maxHeightFactor;
  final double? fixedHeightFactor;
  final EdgeInsets contentPadding;
  final EdgeInsets footerPadding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final media = MediaQuery.of(context);
    final safeHeight =
        media.size.height - media.padding.top - media.padding.bottom;
    final maxHeight = math.max(
      0.0,
      safeHeight * maxHeightFactor - kMinInteractiveDimension,
    );
    final fixedHeight = fixedHeightFactor == null
        ? null
        : math.max(
            0.0,
            safeHeight * fixedHeightFactor! - kMinInteractiveDimension,
          );
    final hasHeaderActions = showCloseButton || headerActions.isNotEmpty;
    final headerEndPadding = hasHeaderActions
        ? PactaSpacing.modalSheetHeaderEndPadding
        : PactaSpacing.modalSheetHorizontalPadding;
    final resolvedTitle =
        titleWidget ?? Text(title!, style: pactaPageTitleStyle(context));
    final titleContent = DefaultTextStyle.merge(
      style: pactaPageTitleStyle(context),
      child: resolvedTitle,
    );
    final subtitleWidget = subtitle == null || subtitle!.trim().isEmpty
        ? null
        : Text(
            subtitle!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );

    return SafeArea(
      key: sheetKey,
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: maxHeight,
            minHeight: fixedHeight ?? 0.0,
          ),
          child: SizedBox(
            height: fixedHeight,
            child: Column(
              mainAxisSize: fixedHeight == null
                  ? MainAxisSize.min
                  : MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    PactaSpacing.modalSheetHorizontalPadding,
                    0,
                    hasHeaderActions
                        ? headerEndPadding
                        : PactaSpacing.modalSheetHorizontalPadding,
                    PactaSpacing.modalHeaderContentGap,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: PactaSpacing.modalSheetHeaderMinHeight,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: scrollableHeader
                                  ? ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxHeight: math.max(
                                          0.0,
                                          math.min(
                                            maxHeight - 12,
                                            math.max(
                                              kMinInteractiveDimension,
                                              maxHeight * 0.42,
                                            ),
                                          ),
                                        ),
                                      ),
                                      child: SingleChildScrollView(
                                        child: titleContent,
                                      ),
                                    )
                                  : titleContent,
                            ),
                            ...headerActions,
                            if (showCloseButton)
                              IconButton(
                                key: closeButtonKey,
                                tooltip: '收起',
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                onPressed:
                                    onClose ??
                                    () => Navigator.of(context).maybePop(),
                                icon: Icon(
                                  Icons.keyboard_arrow_down,
                                  size: PactaIconSizes.md,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (subtitleWidget != null)
                        Padding(
                          padding: EdgeInsets.only(
                            top: PactaSpacing.modalSubtitleGap,
                            right: hasHeaderActions
                                ? PactaSpacing.sheetHeaderActionVisualInset
                                : 0,
                          ),
                          child: subtitleWidget,
                        ),
                    ],
                  ),
                ),
                if (scrollable)
                  Flexible(
                    child: SingleChildScrollView(
                      controller: scrollController,
                      padding: footer == null
                          ? contentPadding
                          : EdgeInsets.fromLTRB(
                              contentPadding.left,
                              contentPadding.top,
                              contentPadding.right,
                              PactaSpacing.modalSheetFooterContentGap,
                            ),
                      child: child,
                    ),
                  )
                else
                  Flexible(
                    child: Padding(
                      padding: footer == null
                          ? contentPadding
                          : EdgeInsets.fromLTRB(
                              contentPadding.left,
                              contentPadding.top,
                              contentPadding.right,
                              PactaSpacing.modalSheetFooterContentGap,
                            ),
                      child: child,
                    ),
                  ),
                if (footer != null)
                  Padding(padding: footerPadding, child: footer!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 抽屉与表单中非输入框控件组上方的统一分区标题。
///
/// 默认上 16dp / 下 4dp；首个标签传 [isFirst] 把顶部归零。调用方不再在前后
/// 额外塞 `SizedBox`。
class PactaSheetSectionLabel extends StatelessWidget {
  const PactaSheetSectionLabel(
    this.text, {
    super.key,
    this.isFirst = false,
    EdgeInsetsGeometry? padding,
  }) : padding =
           padding ??
           (isFirst
               ? PactaSpacing.firstSheetSectionLabelInsets
               : PactaSpacing.sheetSectionLabelInsets);

  final String text;
  final bool isFirst;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: padding,
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// 抽屉与弹窗中的次要辅助/风险说明文字。
class PactaSheetHelperText extends StatelessWidget {
  const PactaSheetHelperText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
