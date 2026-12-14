part of 'national_focus_tree_page.dart';

/// 画布内节点卡片的圆角。
///
/// 比页面级 20dp 卡片（[PactaSpacing.cardRadius]）更紧凑：画布节点是密集的
/// 信息单元而不是独立卡片，16dp 让相邻节点的边界更利落。
const double _nodeCardRadius = 16;

/// 详细视图卡片宽度。
const double _detailedNodeWidth = 228;

/// 按当前文字缩放计算详细视图卡片高度：1x 为 128dp，2x 为 192dp（全树严格等高）。
double _detailedNodeHeightFor(double scale) => 64 + 64 * scale;

/// 详细视图状态图标井的直径（井内图标取 [PactaIconSizes.sm]）。
const double _statusWellSize = PactaIconSizes.lg;

/// 详细视图的节点卡片：左对齐的 M3 状态卡。
///
/// 结构固定为「图标井 + 右列（两行名称 → 紧凑胶囊行：按需连击胶囊（0/0 时
/// 不渲染）+ 常显 `LV0`–`LV5` 强化档位胶囊 + 按需「已内化」→ 1dp 柔化分隔
/// 线 → 最多三行国策规则」。抬头行按垂直居中排版：图标井对齐整列重心，短
/// 名称不会把卡片上缘顶出额外留白。顶层节点不再有「根」胶囊，根只用更粗
/// 的外框区分。没有顶部状态条，也没有右上角
/// 状态文字胶囊：状态只由左侧图标井、卡片填色与四周边框颜色区分。底色以
/// [PactaSurfaces.card] 为基底混入状态色，亮暗两种主题下都比画布
/// surfaceContainerLow 更亮，再配合等宽的 1.2–2dp 四边描边，每张卡都明显浮在
/// 画布之上，而不是陷进去。
class _NationalFocusNodeCard extends StatelessWidget {
  const _NationalFocusNodeCard({
    required this.card,
    required this.selecting,
    required this.blocked,
    required this.onTap,
  });

  final NationalFocusCard card;
  final bool selecting;
  final bool blocked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = _NationalFocusNodePalette.resolve(
      context,
      card,
      selecting: selecting,
      blocked: blocked,
    );
    // 胶囊行常显：强化档位（LV0–LV5）是每张详细卡都有的信息，连击胶囊
    // 仍只在真有记录时出现（0/0 不渲染「连续 0 天」噪声）。顶层节点不再
    // 渲染「根」胶囊：根的层次只由更粗的外圈（2dp vs 1.2dp）与外层
    // Semantics 语义标签承担。
    final showStreakTags =
        card.currentConsecutiveDays > 0 || card.bestConsecutiveDays > 0;
    return Card(
      key: ValueKey('national-focus-card-${card.id}'),
      // 画布内卡片用零外边距：节点盒子的高度是布局契约，不能被 Card 的
      // 默认 4dp 边距悄悄吃掉。
      margin: EdgeInsets.zero,
      elevation: 2,
      shadowColor: colors.shadow.withValues(alpha: palette.shadowAlpha),
      surfaceTintColor: Colors.transparent,
      color: palette.fill,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_nodeCardRadius),
        side: BorderSide(color: palette.border, width: palette.borderWidth),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  // 抬头行按中线对齐：短名称时图标井不再把文字顶到卡片上缘，
                  // 图标井与「标题 + 胶囊」列的重心一致。
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _NationalFocusNodeIconWell(palette: palette),
                    const SizedBox(width: PactaSpacing.sm),
                    // 名称与胶囊共用图标井右侧这一列：胶囊紧接标题正下方，
                    // 短标题不会再在图标井右侧留下一整条横向空缺。
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            card.name,
                            textAlign: TextAlign.start,
                            style: theme.textTheme.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: PactaSpacing.xxs),
                          // 胶囊固定单行：右列 164dp 内放下时原样展示，最坏
                          // 组合或大字号由 FittedBox 等比缩进单行，不再把卡高撑爆。
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (showStreakTags) ...[
                                  NationalFocusStreakTags(
                                    currentConsecutiveDays:
                                        card.currentConsecutiveDays,
                                    bestConsecutiveDays:
                                        card.bestConsecutiveDays,
                                    compact: true,
                                  ),
                                  const SizedBox(width: PactaSpacing.xs),
                                ],
                                _NationalFocusLevelBadge(
                                  level: card.activeStrengtheningLevel,
                                ),
                                if (card.isInternalized) ...[
                                  const SizedBox(width: PactaSpacing.xs),
                                  _NationalFocusNodeBadge(
                                    icon: Icons.verified_outlined,
                                    label: '已内化',
                                    background: colors.secondaryContainer,
                                    foreground: colors.onSecondaryContainer,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // 头部与正文之间的柔化分隔：1dp outlineVariant 降到 28% 不
                // 透明度，只交代「状态摘要 / 规则正文」的结构分层。
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: DecoratedBox(
                    key: const ValueKey('national-focus-node-rule-divider'),
                    decoration: BoxDecoration(
                      color: colors.outlineVariant.withValues(alpha: 0.28),
                    ),
                    child: const SizedBox(height: 1, width: double.infinity),
                  ),
                ),
                // 最多三行规则：占满卡片内部整宽，不被右列标题宽度挤压。
                // 规则用次级前景色，名称与规则之间才有清楚的层次。
                Text(
                  card.effectiveAction,
                  textAlign: TextAlign.start,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 状态图标井：圆底 + 状态色图标，是每张详细卡片的第一眼锚点。
class _NationalFocusNodeIconWell extends StatelessWidget {
  const _NationalFocusNodeIconWell({required this.palette});

  final _NationalFocusNodePalette palette;

  @override
  Widget build(BuildContext context) => Container(
    width: _statusWellSize,
    height: _statusWellSize,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: palette.iconBackground,
    ),
    child: Icon(
      palette.statusIcon,
      size: PactaIconSizes.sm,
      color: palette.iconForeground,
    ),
  );
}

/// 详细视图的强化档位胶囊：每张详细卡常显的 `LV0`–`LV5` 紧凑文字微标。
///
/// 只放纯文字，不塞图标：右列只有约 164dp，`180d + 180d + 已内化` 同时
/// 在场时再多一枚图标就会把三枚胶囊挤成四行。未强化显示 `LV0`（中性底），
/// 强化 1–5 级显示 `LV1`–`LV5`（主色底），与连击胶囊同一套内边距、行高和
/// 字重，并排时高度与字重天然对齐。
class _NationalFocusLevelBadge extends StatelessWidget {
  const _NationalFocusLevelBadge({required this.level});

  /// 当前生效的强化等级；`null` 表示只用基础要求。
  final int? level;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strengthened = level != null;
    final foreground = strengthened
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    return Tooltip(
      message: strengthened ? '强化等级 $level' : '基础要求',
      child: DecoratedBox(
        key: const ValueKey('national-focus-node-level-badge'),
        decoration: BoxDecoration(
          color: strengthened
              ? colors.primaryContainer
              : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          // 与连击胶囊、已内化胶囊同一套内边距与行高。
          padding: const EdgeInsets.fromLTRB(5, 1, 6, 1),
          child: Text(
            strengthened ? 'LV$level' : 'LV0',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: theme.textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: PactaFonts.semibold,
              height: 1.25,
            ),
          ),
        ),
      ),
    );
  }
}

/// 详细视图的紧凑微标：节点名称正下方的「已内化」胶囊。
///
/// 状态不用文字微标表达，只由左侧图标井、卡片填色与四周边框承担；这里只
/// 保留内化达标这一条不在状态语义里的信息。
class _NationalFocusNodeBadge extends StatelessWidget {
  const _NationalFocusNodeBadge({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        // 与头部紧凑连续天数胶囊同一套内边距、图标缝隙与行高：三枚胶囊
        // 并排时高度、起点和字重都对齐，不会一枚像按钮、一枚像脚注。
        padding: const EdgeInsets.fromLTRB(5, 1, 6, 1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: PactaIconSizes.micro, color: foreground),
            const SizedBox(width: 2),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.fade,
              style: theme.textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: PactaFonts.semibold,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 详细视图卡片的配色语义：底、四边等宽的边、图标井用色与阴影强度。
///
/// 没有状态条与状态微标字段：状态色只经 [fill]、[border] 与图标井表达。
@immutable
class _NationalFocusNodePalette {
  const _NationalFocusNodePalette({
    required this.fill,
    required this.border,
    required this.borderWidth,
    required this.iconBackground,
    required this.iconForeground,
    required this.statusIcon,
    required this.shadowAlpha,
  });

  final Color fill;
  final Color border;
  final double borderWidth;
  final Color iconBackground;
  final Color iconForeground;
  final IconData statusIcon;
  final double shadowAlpha;

  /// 底色规则：状态容器色按比例混进 [PactaSurfaces.card]。
  ///
  /// 不再混进 ColorScheme.surfaceContainerLowest：暗色下它比画布
  /// surfaceContainerLow（#1B1D23）更暗，卡片会「陷进」画布；亮色下它又与
  /// 画布几乎同色。以卡片提升基底（亮 #FFFFFF / 暗 #1C2129）为底混状态色，
  /// 暗色卡片亮度约为画布的 1.35–1.5 倍，亮色卡片亮度不低于画布，正文对
  /// 卡片底色始终保持在 8:1 以上。
  static _NationalFocusNodePalette resolve(
    BuildContext context,
    NationalFocusCard card, {
    required bool selecting,
    required bool blocked,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    // 卡片提升基底取 PactaSurfaces.card；裸 ThemeData（部分隔离用例）没有该
    // 扩展时按亮度回落到同一套语义表面，绝不回落到 surfaceContainerLowest。
    final surfaces =
        theme.extension<PactaSurfaces>() ??
        (dark ? PactaSurfaces.dark : PactaSurfaces.light);
    final status = PactaStatusColors.of(context);
    Color lift(Color tint, double amount) =>
        Color.alphaBlend(tint.withValues(alpha: amount), surfaces.card);
    _NationalFocusNodePalette build({
      required Color fill,
      required Color border,
      required Color well,
      required Color wellForeground,
      double width = 1.2,
    }) => _NationalFocusNodePalette(
      fill: fill,
      border: border,
      // 根节点用更粗的外框：在画布上一眼就能认出树根，而不是普通子节点。
      // 四条边同宽，卡片不再有顶部状态条那种单边强调。
      borderWidth: card.isTopLevel ? math.max(width, 2) : width,
      iconBackground: well,
      iconForeground: wellForeground,
      statusIcon: switch (card.state) {
        NationalFocusCardState.pendingTodayConfirmation => Icons.hourglass_top,
        _ => nationalFocusIconData(card.iconKey),
      },
      shadowAlpha: dark ? 0.34 : 0.18,
    );
    if (selecting && !blocked) {
      // 放置中且可选：主色底 + 主色描边，1.5dp 等宽四边。
      return build(
        fill: lift(colors.primaryContainer, dark ? 0.7 : 0.3),
        border: colors.primary,
        well: colors.primaryContainer,
        wellForeground: colors.onPrimaryContainer,
        width: 1.5,
      );
    }
    if (selecting) {
      // 放置中但当前不可选：中性表面 + 灰边，跟可选的蓝卡一眼分开。
      return build(
        fill: lift(colors.surfaceContainerHighest, dark ? 0.7 : 0.5),
        border: colors.outlineVariant,
        well: colors.surfaceContainerHighest,
        wellForeground: colors.onSurfaceVariant,
      );
    }
    return switch (card.state) {
      // 点亮：翠绿容器色混进提亮基底，绿色描边圈住四条等宽的边。
      // 浅色画布（surfaceContainerLow #f4f6f8）已经很亮，绿底只留四分之一，
      // 卡片必须保持浮于画布之上而不是比画布更暗。
      NationalFocusCardState.lit => build(
        fill: lift(status.successContainer, dark ? 0.7 : 0.25),
        border: Color.lerp(
          status.successContainer,
          status.onSuccessContainer,
          dark ? 0.45 : 0.4,
        )!,
        well: status.successContainer,
        wellForeground: status.onSuccessContainer,
      ),
      // 待确认：暖琥珀容器色 + tertiary 描边，和点亮态完全不同色相。
      NationalFocusCardState.pendingTodayConfirmation => build(
        fill: lift(colors.tertiaryContainer, dark ? 0.7 : 0.4),
        border: colors.tertiary,
        well: colors.tertiaryContainer,
        wellForeground: colors.onTertiaryContainer,
      ),
      // 熄灭：清晰高于画布的中性表面 + 鲜明中性描边，绝不回到更暗的
      // surfaceContainerLowest。
      NationalFocusCardState.extinguished => build(
        fill: dark ? lift(colors.surfaceContainerHighest, 0.85) : surfaces.card,
        border: colors.outline,
        well: colors.surfaceContainerHighest,
        wellForeground: colors.onSurfaceVariant,
      ),
    };
  }
}
