import 'package:flutter/material.dart';

import '../theme/pacta_spacing.dart';

/// 卡片首行标题 + 48dp 行内操作按钮的统一头部。
///
/// 外层若直接套 `EdgeInsets.all(16)`，48dp 高的 `TextButton` 会把单行标题
/// 垂直居中，标题距卡片顶部被撑到约 29dp，与底部 16dp 不对称。这里把
/// 标题的视觉顶距固定为 16dp（8dp 外层补偿 + 8dp 内部偏移），同时让右侧
/// 操作保留完整的 48×48dp 命中区；没有 trailing 时也保持同样的 16dp 基线。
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
          // 居中而不是顶部对齐：图标井、标题与右侧操作在同一行时应当共享
          // 一条水平中线。此前用 start + 只给标题加 top 内边距，于是图标和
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
                      const SizedBox(height: 6),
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
