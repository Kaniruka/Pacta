part of 'open_capabilities_page.dart';

class _BuiltInSkillItem extends StatelessWidget {
  const _BuiltInSkillItem({
    required this.name,
    required this.tag,
    required this.tone,
    required this.description,
  });

  final String name;
  final String tag;
  final PactaStatusBadgeTone tone;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(PactaSpacing.menuItemRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(PactaSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: PactaSpacing.sm,
              runSpacing: PactaSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: PactaFonts.semibold,
                  ),
                ),
                PactaStatusBadge(label: tag, tone: tone),
              ],
            ),
            const SizedBox(height: PactaSpacing.xs),
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuditLogPresentation {
  const _AuditLogPresentation({
    required this.title,
    this.countLabel,
    this.detailItems = const [],
  });

  final String title;
  final String? countLabel;
  final List<String> detailItems;
}

class _AuditKindIcon extends StatelessWidget {
  const _AuditKindIcon({required this.isWrite});

  final bool isWrite;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: PactaSpacing.xxl + PactaSpacing.xs,
      height: PactaSpacing.xxl + PactaSpacing.xs,
      decoration: BoxDecoration(
        color: isWrite ? colors.primaryContainer : colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(PactaSpacing.menuItemRadius),
      ),
      alignment: Alignment.center,
      child: Icon(
        isWrite ? Icons.edit_outlined : Icons.visibility_outlined,
        size: PactaIconSizes.sm,
        color: isWrite ? colors.onPrimaryContainer : colors.onSurfaceVariant,
      ),
    );
  }
}

class _AuditCountChip extends StatelessWidget {
  const _AuditCountChip({
    super.key,
    required this.label,
    required this.expanded,
  });

  final String label;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          PactaSpacing.sm,
          PactaSpacing.xxs,
          PactaSpacing.xs,
          PactaSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: PactaFonts.medium,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: PactaSpacing.xxs),
            AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: PactaMotion.expandDuration,
              curve: PactaMotion.curve,
              child: Icon(
                Icons.expand_more,
                size: PactaIconSizes.micro,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
