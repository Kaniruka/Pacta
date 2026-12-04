import 'package:flutter/material.dart';

import '../theme/pacta_spacing.dart';

/// 卡片首行标题 + 48dp 行内操作按钮的统一头部。
///
/// 头部内层保持至少 48dp 高，各元素沿交叉轴居中排布，右侧操作仍保留
/// 完整的 48×48dp 命中区。没有 `subtitle` 时，图标井、标题与右侧操作共享
/// 同一条水平中线；`subtitle`（元数据胶囊等）紧贴标题下方、与标题组成
/// 同一个视觉块时，图标与右侧操作居中于「标题 + 副标题」整块，标题位于
/// 该块顶部，不再与图标和右侧操作同线。
///
/// 尾部图标按钮的图标尺寸取 `PactaIconSizes`（行内 `compact`、主操作 `md`），
/// 页面不在此另写像素值。
class PactaCardHeader extends StatelessWidget {
  const PactaCardHeader({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
    this.titleStyle,
    this.padding,
    this.subtitle,
  });

  final String title;

  /// 标题左侧的紧凑视觉锚点（例如卡片自定义图标井）。
  final Widget? leading;
  final Widget? trailing;
  final TextStyle? titleStyle;
  final EdgeInsetsGeometry? padding;

  /// 紧贴标题下方的紧凑内容（元数据胶囊等）。
  ///
  /// 放在标题列里而不是卡片正文顶部：这样它与标题同属一个视觉块，右侧的
  /// `trailing` 依然垂直居中；只有一枚短标签时也不会独占一整行、把卡片
  /// 无端拉高。
  final Widget? subtitle;

  @override
  Widget build(BuildContext context) {
    final style = titleStyle ?? Theme.of(context).textTheme.titleMedium;
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(16, 8, 12, 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          // 居中而不是顶部对齐：没有 subtitle 时，图标井、标题与右侧操作
          // 共享一条水平中线；有 subtitle 时，图标与右侧操作居中于「标题 +
          // 副标题」整块。此前用 start + 只给标题加 top 内边距，于是图标和
          // 右侧按钮停在这行顶部、标题却向下偏移 8dp，三者看着高低不齐。
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: PactaSpacing.sm),
            ],
            Expanded(
              child: Padding(
                // 标题多行时仍与图标垂直居中；这里不再额外下推。
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: style),
                    if (subtitle != null) ...[
                      const SizedBox(height: PactaSpacing.xs),
                      subtitle!,
                    ],
                  ],
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
