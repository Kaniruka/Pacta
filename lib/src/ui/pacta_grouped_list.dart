import 'package:flutter/material.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';

/// Google 服务式分组标题：主蓝色、左对齐、titleSmall 字号。
///
/// 默认上 16dp / 下 8dp，水平 0 与下方卡片外缘共用页面基准线；首个分区标题
/// 传 [isFirst] 把顶部归零，避免与页头留白叠加成双倍顶距。尾部可放“管理”
/// “全部”等次级入口；带按钮的尾部请用 [PactaSectionAction] 保证文字视觉右缘
/// 与卡片外缘同线。
class PactaSectionHeader extends StatelessWidget {
  const PactaSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    EdgeInsetsGeometry? padding,
    this.titleColor,
    this.isFirst = false,
  }) : padding =
           padding ??
           (isFirst
               ? PactaSpacing.firstSectionHeaderInsets
               : PactaSpacing.sectionHeaderInsets);

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  /// 是否为页面首个分区标题：为 true 时顶部内边距归零。
  final bool isFirst;

  /// 标题颜色；为空时取 [ColorScheme.primary]。
  ///
  /// 只有语义需要与主色区分时才传：危险分区块用 [ColorScheme.error]，
  /// 让标题与它左侧的错误色图标在同一语义层，而不是「红色图标配蓝色标题」。
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleSmall?.copyWith(
      color: titleColor ?? theme.colorScheme.primary,
      fontWeight: PactaFonts.medium,
    );
    // 没有尾部组件时不要套 Row：Row 会强迫标题占满整行并让调用方把 trailing
    // 包成 Flexible，形成 50%/50% 均分（窄屏把长摘要腰斩、短摘要也不贴右缘）。
    // 有 trailing 时：标题用 Expanded 吃满左余宽度（长标题自然换行，不被
    // 挤压），trailing 最多占 72% 宽并天然贴右缘。
    final trailingWidget = trailing;
    return Semantics(
      header: true,
      child: Padding(
        padding: padding,
        child: trailingWidget == null
            ? Text(title, style: style)
            : LayoutBuilder(
                builder: (context, constraints) => Row(
                  children: [
                    Expanded(child: Text(title, style: style)),
                    const SizedBox(width: PactaSpacing.sm),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * 0.72,
                      ),
                      child: trailingWidget,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// 分区标题右侧的文字动作：视觉右缘对齐卡片外缘，同时保留 40dp 命中区。
///
/// `TextButton` 自带水平内边距；这里用 8dp 内边距与同值右移抵消，使文字右缘
/// 与下方卡片外缘共用同一条基准线，而不是再向页面内缩一档。
class PactaSectionAction extends StatelessWidget {
  const PactaSectionAction({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.buttonKey,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      minimumSize: const Size(0, 40),
      padding: const EdgeInsets.symmetric(horizontal: PactaSpacing.sm),
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    final icon = this.icon;
    return Transform.translate(
      offset: const Offset(PactaSpacing.sm, 0),
      child: icon == null
          ? TextButton(
              key: buttonKey,
              style: style,
              onPressed: onPressed,
              child: Text(label),
            )
          : TextButton.icon(
              key: buttonKey,
              style: style,
              onPressed: onPressed,
              icon: Icon(icon, size: PactaIconSizes.sm),
              label: Text(label),
            ),
    );
  }
}

/// Google M3 Expressive 分段卡片容器：一组同质内容切成彼此独立的圆角段。
///
/// 直接传入 [ListTile]、[SwitchListTile] 等整行组件即可混排：
/// - 单行时就是一张完整的圆角白卡（[borderRadius]）；
/// - 多行时每行各自成段，段间不再插 1dp 分隔线，而是留出 [itemGap] 的
///   透明间隙，让页底色从缝里透出来，形成 M3 Expressive 的分段节奏；
/// - 首段顶角、末段底角取 [borderRadius]（默认 20dp 卡片圆角），相邻段
///   交界处取 [innerBorderRadius]（默认 4dp），圆角沿分组外轮廓连续收敛。
///
/// 与 [Card] 的区别是：这里表达“同一组设置项”，而不是互不相干的独立卡片。
class PactaGroupedList extends StatelessWidget {
  const PactaGroupedList({
    super.key,
    required this.children,
    this.backgroundColor,
    this.borderRadius = PactaSpacing.cardRadius,
    this.innerBorderRadius = PactaSpacing.groupedInnerRadius,
    this.itemGap = PactaSpacing.groupedItemGap,
    this.highlightedIndex,
  });

  final List<Widget> children;
  final Color? backgroundColor;

  /// 分组两端（首段顶角、末段底角）的圆角。
  final double borderRadius;

  /// 相邻段交界处的内圆角：分段之间靠小圆角收口，而不是靠分隔线切割。
  final double innerBorderRadius;

  /// 相邻段之间的透明间隙；页底色从这里透出，卡片表面不互相粘连。
  final double itemGap;

  /// 需要主色描边强调的段下标；描边跟随该段自身的圆角轮廓，不会被裁成直角。
  final int? highlightedIndex;

  @override
  Widget build(BuildContext context) {
    // 空分组不占位，也不读取主题扩展：没有 PactaSurfaces 的隔离测试同样安全。
    if (children.isEmpty) return const SizedBox.shrink();
    final surfaces = PactaSurfaces.of(context);
    final fill = backgroundColor ?? surfaces.card;
    if (children.length == 1) {
      return _segment(
        context,
        radius: BorderRadius.circular(borderRadius),
        color: fill,
        highlighted: highlightedIndex == 0,
        child: children.single,
      );
    }
    final segments = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) segments.add(SizedBox(height: itemGap));
      segments.add(
        _segment(
          context,
          radius: _segmentRadius(index),
          color: fill,
          highlighted: highlightedIndex == index,
          child: children[index],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: segments,
    );
  }

  /// 首段只圆顶、末段只圆底；中间段四角统一收敛到 [innerBorderRadius]。
  BorderRadius _segmentRadius(int index) => BorderRadius.vertical(
    top: Radius.circular(index == 0 ? borderRadius : innerBorderRadius),
    bottom: Radius.circular(
      index == children.length - 1 ? borderRadius : innerBorderRadius,
    ),
  );

  Widget _segment(
    BuildContext context, {
    required BorderRadius radius,
    required Color color,
    required bool highlighted,
    required Widget child,
  }) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: radius,
      side: highlighted
          ? BorderSide(color: Theme.of(context).colorScheme.primary, width: 2)
          : BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

/// 状态胶囊的语气；颜色全部取主题语义色，亮暗主题自动切换。
enum PactaStatusBadgeTone { neutral, primary, success, warning, error }

/// 紧凑圆角状态胶囊：中性/主色/成功/提醒/错误五种语义。
///
/// 背景与前景成对取自 [ColorScheme]、[PactaStatusColors]，对比度 ≥ 4.5:1；
/// 图标固定取 [PactaIconSizes.micro]（14dp）：胶囊是行内辅助信息，图标不得
/// 撑高行距，也不与正文抢视觉权重。图标只是冗余提示，文字始终保留，
/// 状态不只靠颜色表达。
class PactaStatusBadge extends StatelessWidget {
  const PactaStatusBadge({
    super.key,
    required this.label,
    this.icon,
    this.tone = PactaStatusBadgeTone.neutral,
    this.textStyle,
  });

  final String label;
  final IconData? icon;
  final PactaStatusBadgeTone tone;

  /// 胶囊文字的字阶；为空时取 [TextTheme.labelSmall]。
  ///
  /// 与同一行里的分段按钮文字对齐时要显式传入同一字阶：胶囊默认的
  /// `labelSmall` 比 `labelLarge` 小一档，混排在「精锐／普通」这类分段里会
  /// 显得像降级的附加标签，而不是同一组信息。
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PactaStatusColors.of(context);
    final (Color background, Color foreground) = switch (tone) {
      PactaStatusBadgeTone.neutral => (
        colors.surfaceContainerHighest,
        colors.onSurfaceVariant,
      ),
      PactaStatusBadgeTone.primary => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      PactaStatusBadgeTone.success => (
        status.successContainer,
        status.onSuccessContainer,
      ),
      PactaStatusBadgeTone.warning => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      PactaStatusBadgeTone.error => (
        colors.errorContainer,
        colors.onErrorContainer,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PactaSpacing.sm,
        vertical: PactaSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(PactaSpacing.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: PactaIconSizes.micro, color: foreground),
            const SizedBox(width: PactaSpacing.xs),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (textStyle ?? theme.textTheme.labelSmall)?.copyWith(
                color: foreground,
                fontWeight: PactaFonts.medium,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 设置分组里的一整行：图标 + 标题 + 副标题 + 状态胶囊/值文本 + 箭头。
///
/// 图标尺度固定：左侧 [leadingIcon] 取 [PactaIconSizes.md]（24dp，与列表
/// 图标位一致），右侧 [Icons.chevron_right] 取 [PactaIconSizes.compact]
/// （20dp）；两者都不在调用方另写像素值。
///
/// 行高至少 48dp，整行可点；[tileKey] 只挂在内部的 [ListTile] 上，避免同一个
/// Key 同时出现在 [PactaSettingsTile] 与 [ListTile] 两个节点。
class PactaSettingsTile extends StatelessWidget {
  const PactaSettingsTile({
    super.key,
    this.tileKey,
    this.leadingIcon,
    this.leading,
    required this.title,
    this.subtitle,
    this.subtitleMaxLines = 2,
    this.statusBadge,
    this.trailing,
    this.showChevron = true,
    this.onTap,
    this.enabled = true,
  });

  /// 内部 [ListTile] 的 Key；与 [PactaSettingsTile] 自身的 Key 分开。
  final Key? tileKey;

  /// 左侧标准图标；[leading] 非空时优先使用 [leading]。
  final IconData? leadingIcon;

  /// 自定义左侧组件，例如头像或圆形色块。
  final Widget? leading;

  final String title;

  final String? subtitle;

  /// 副标题最多几行；默认两行，超出省略，避免长中文把整行撑高。
  ///
  /// 需要严格单行时传 1（例如「显示时区」那行摘要，折行会让它看起来像
  /// 两段不同的信息）。
  final int subtitleMaxLines;

  /// 右侧紧凑状态胶囊；与 [trailing] 互斥，[trailing] 优先。
  final PactaStatusBadge? statusBadge;

  /// 右侧自定义组件；传入后不再自动拼接状态胶囊与箭头。
  final Widget? trailing;

  final bool showChevron;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: ListTile(
        key: tileKey,
        enabled: enabled,
        onTap: enabled ? onTap : null,
        leading:
            leading ??
            (leadingIcon == null
                ? null
                : Icon(
                    leadingIcon,
                    size: PactaIconSizes.md,
                    color: enabled ? colors.onSurfaceVariant : null,
                  )),
        title: Text(title),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle!,
                maxLines: subtitleMaxLines,
                overflow: TextOverflow.ellipsis,
              ),
        trailing: trailing ?? _buildTrailing(colors),
      ),
    );
  }

  Widget? _buildTrailing(ColorScheme colors) {
    final children = <Widget>[
      if (statusBadge != null) ...[
        statusBadge!,
        if (showChevron) const SizedBox(width: PactaSpacing.xs),
      ],
      if (showChevron)
        Icon(
          Icons.chevron_right,
          size: PactaIconSizes.compact,
          color: colors.onSurfaceVariant,
        ),
    ];
    if (children.isEmpty) return null;
    return Row(mainAxisSize: MainAxisSize.min, children: children);
  }
}
