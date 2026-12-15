import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';

/// 计划页与践行国策树共用的「今日待确认」横幅行。
///
/// 放在 `PactaGroupedList` 内呈现为与其它提醒一致的分段白卡：沙漏图标、
/// 单行计数文案与右缘箭头。点击动作由调用方决定：计划页跳到国策树，
/// 践行国策树则直接执行「一键确认今日」。
class PactaDailyConfirmationTile extends StatelessWidget {
  const PactaDailyConfirmationTile({
    super.key,
    required this.pendingCount,
    required this.onTap,
  });

  final int pendingCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(
        Icons.hourglass_top,
        size: PactaIconSizes.md,
        color: colors.onSurfaceVariant,
      ),
      title: Text(
        '今日有 $pendingCount 个国策节点待确认',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Icon(
        Icons.chevron_right,
        size: PactaIconSizes.compact,
        color: colors.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}
