part of 'account_preferences_page.dart';

/// 二次强确认：把“保留什么、销毁什么、影响范围”摆在同一屏。
///
/// 这是不可撤销动作之前唯一一次确认，因此不能只写“确定要重置吗”：
/// 用户必须在点下去之前就看清楚卡片会留下、进度会消失。
Future<bool> showResetRecordsConfirmDialog(BuildContext context) async {
  final theme = Theme.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('重置所有记录？'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('保留', style: theme.textTheme.titleSmall),
            const SizedBox(height: PactaSpacing.xxs),
            const Text(
              '• 国策卡与国策树布局\n'
              '• 下必为例与专注信号\n'
              '• 目标（含置顶与排序）与任务',
            ),
            const SizedBox(height: PactaSpacing.md),
            Text('销毁', style: theme.textTheme.titleSmall),
            const SizedBox(height: PactaSpacing.xxs),
            const Text(
              '• 点亮、连击、内化与失败记录\n'
              '• 全部随手记与国策点亮记录\n'
              '• 专注与预约记录\n'
              '• 任务的完成状态与专注进度\n'
              '• 全部日程、重复规则与导入副本',
            ),
            const SizedBox(height: PactaSpacing.md),
            Text(
              '仅重置本机，不自动覆盖云端；重置前会自动保存本机恢复点。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('profile-reset-records-cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const ValueKey('profile-reset-records-confirm'),
          style: pactaDestructiveFilledButtonStyle(dialogContext),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('确认重置'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
