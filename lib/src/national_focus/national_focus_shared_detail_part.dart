part of 'national_focus_shared_widgets.dart';

/// 表单控件统一内缘：文本域、下拉与可点装饰框都从这里取同一份内边距，
/// 并排渲染时四个有边框的控件高度一致（差异只在字高的浮点误差内）。
const EdgeInsets pactaFormControlContentPadding = EdgeInsets.symmetric(
  horizontal: 14,
  vertical: 14,
);

/// 节点名称旁的连续点亮矢量胶囊：当前连续与历史最高连续。
///
/// 只用 [PactaIconSizes.micro] 图标 + 半粗数字，不占额外一行：放进调用方的
/// [Wrap] 后短名称与胶囊同排、长名称自动换行，窄屏也不会溢出。0 天用中性
/// 浅灰，点亮中的连续天数取点亮态容器色，历史最高取主色容器色。
///
/// [compact] 是给国策树详细卡片头部这类高密度位置的收敛档：内边距、图标与
/// 数字之间的缝隙、行高都压到最小可读尺度，历史最高不再用高饱和的主色容器
/// （暗色下它亮得像并排的第二颗按钮），改成与「已内化」同源的次色容器，只
/// 保留 55% 不透明度，读成内嵌元信息。默认 `false`，详情页、弹层等大尺寸
/// 位置的观感完全不变。
class NationalFocusStreakTags extends StatelessWidget {
  const NationalFocusStreakTags({
    super.key,
    required this.currentConsecutiveDays,
    required this.bestConsecutiveDays,
    this.compact = false,
  });

  final int currentConsecutiveDays;
  final int bestConsecutiveDays;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = PactaStatusColors.of(context);
    final currentActive = currentConsecutiveDays > 0;
    return Wrap(
      key: const ValueKey('national-focus-streak-tags'),
      spacing: compact ? 4 : 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _StreakPill(
          key: const ValueKey('national-focus-streak-current'),
          icon: Icons.lightbulb_outline,
          label: '${currentConsecutiveDays}d',
          semanticsLabel: '当前连续点亮 $currentConsecutiveDays 天',
          background: currentActive
              ? status.successContainer
              : colors.surfaceContainerHighest,
          foreground: currentActive
              ? status.onSuccessContainer
              : colors.onSurfaceVariant,
          compact: compact,
        ),
        _StreakPill(
          key: const ValueKey('national-focus-streak-best'),
          icon: Icons.track_changes,
          label: '${bestConsecutiveDays}d',
          semanticsLabel: '历史最高连续点亮 $bestConsecutiveDays 天',
          // 紧凑档把历史最高降回次色容器：与「已内化」同源，但只留 55%
          // 不透明度，和点亮态 / 当前连续的色阶拉开层次，不再抢状态色。
          background: compact
              ? colors.secondaryContainer.withValues(alpha: 0.55)
              : colors.primaryContainer,
          foreground: compact
              ? colors.onSecondaryContainer
              : colors.onPrimaryContainer,
          compact: compact,
        ),
      ],
    );
  }
}

class _StreakPill extends StatelessWidget {
  const _StreakPill({
    super.key,
    required this.icon,
    required this.label,
    required this.semanticsLabel,
    required this.background,
    required this.foreground,
    required this.compact,
  });

  final IconData icon;
  final String label;
  final String semanticsLabel;
  final Color background;
  final Color foreground;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    // 字号仍取 labelSmall（语义字阶的最小一档），紧凑档只收行高与内边距：
    // 图标与字号再往下掉，180d 这类三位数就失去可读性，也会跌破 14dp 的
    // 图标语义尺度。
    final textStyle = style?.copyWith(
      color: foreground,
      fontWeight: PactaFonts.semibold,
      height: compact ? 1.25 : style.height,
    );
    return Tooltip(
      message: semanticsLabel,
      child: Semantics(
        label: semanticsLabel,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              PactaSpacing.xs,
              1,
              compact ? PactaSpacing.xs : PactaSpacing.sm,
              1,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: PactaIconSizes.micro, color: foreground),
                SizedBox(width: compact ? PactaSpacing.xxs : PactaSpacing.xs),
                Text(label, style: textStyle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class NationalFocusTreeMessage extends StatelessWidget {
  const NationalFocusTreeMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(PactaSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: PactaIconSizes.hero,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: PactaSpacing.md),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: PactaSpacing.sm),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: PactaSpacing.lg),
            action!,
          ],
        ],
      ),
    ),
  );
}

class NationalFocusBranchConnectorPainter extends CustomPainter {
  const NationalFocusBranchConnectorPainter({
    required this.childWidths,
    required this.color,
    required this.strokeWidth,
    this.childLeftInset = 0,
  });

  final List<double> childWidths;
  final Color color;
  final double strokeWidth;

  /// 子分支整行在画布里的左偏移。
  ///
  /// 组框比它的子节点更宽时，子分支 [Row] 会被居中，连接线必须跟着一起
  /// 偏移；卡片分支的子行宽度就是画布宽度，偏移恒为 0。
  final double childLeftInset;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;
    final centers = <double>[];
    var offset = childLeftInset;
    for (final width in childWidths) {
      centers.add(offset + width / 2);
      offset += width;
    }
    final middle = size.height / 2;
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, middle),
      paint,
    );
    canvas.drawLine(
      Offset(centers.first, middle),
      Offset(centers.last, middle),
      paint,
    );
    for (final center in centers) {
      canvas.drawLine(
        Offset(center, middle),
        Offset(center, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(NationalFocusBranchConnectorPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.childLeftInset != childLeftInset ||
      !listEquals(oldDelegate.childWidths, childWidths);
}
