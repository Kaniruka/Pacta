import 'package:flutter/material.dart';

import '../tasks/task_models.dart';
import '../theme/pacta_icon_sizes.dart';

/// 任务卡左侧的柔色圆底图标井：精锐 / 普通 / 双模式各一档图标与底色。
class TaskTypeWell extends StatelessWidget {
  const TaskTypeWell({super.key, required this.classification});

  final TaskClassification classification;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (
      IconData icon,
      Color background,
      Color foreground,
    ) = switch (classification) {
      TaskClassification.elite => (
        Icons.shield_outlined,
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      TaskClassification.regular => (
        Icons.all_inclusive,
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      TaskClassification.both => (
        Icons.swap_horiz,
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
    };
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, size: PactaIconSizes.compact, color: foreground),
    );
  }
}
