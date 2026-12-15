import 'package:flutter/material.dart';

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import 'update_controller.dart';

/// 强制更新锁屏：覆盖整个应用，只保留升级相关动作。
///
/// 收到强制信号但当前专注/预约还在进行时，由外壳改显示
/// [DeferredUpdateBanner]，不打断正在进行的会话。
class ForcedUpdateOverlay extends StatelessWidget {
  const ForcedUpdateOverlay({
    super.key,
    required this.controller,
    required this.onOpenReleasePage,
    this.onOpenDownloadFolder,
  });

  final UpdateController controller;
  final Future<void> Function() onOpenReleasePage;
  final Future<void> Function()? onOpenDownloadFolder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reason =
        controller.compatibility.reasonText ?? '云端数据格式已升级，请更新 Pacta 后继续同步。';
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => PopScope(
        canPop: false,
        child: Material(
          color: theme.colorScheme.surface,
          child: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width),
                    PactaSpacing.xl,
                    PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width),
                    PactaSpacing.xl,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.system_update_outlined,
                        size: PactaIconSizes.lg,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(height: PactaSpacing.lg),
                      Text('需要更新后继续使用', style: theme.textTheme.headlineSmall),
                      const SizedBox(height: PactaSpacing.sm),
                      Text(reason, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: PactaSpacing.md),
                      Text(
                        '当前版本 ${controller.currentLabel}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (controller.updateAvailable) ...[
                        const SizedBox(height: PactaSpacing.sm),
                        Text(
                          '最新版本 ${controller.candidate!.versionLabel}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: PactaSpacing.lg),
                      Text(
                        '云端同步与新的记录已暂停。已保存的本机内容不会丢失。',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: PactaSpacing.lg),
                      _forcedActions(context),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _forcedActions(BuildContext context) {
    if (controller.downloadPhase == UpdateDownloadPhase.failed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            controller.downloadError ?? '下载失败，请稍后再试。',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: PactaSpacing.md),
          FilledButton(
            onPressed: () => controller.startDownload(),
            child: const Text('重试'),
          ),
          const SizedBox(height: PactaSpacing.sm),
          OutlinedButton(
            onPressed: () => onOpenReleasePage(),
            child: const Text('前往网页下载'),
          ),
        ],
      );
    }
    if (controller.downloading) {
      final fraction = controller.downloadFraction;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(value: fraction),
          const SizedBox(height: PactaSpacing.sm),
          Text(
            fraction == null ? '正在下载…' : '已下载 ${(fraction * 100).round()}%',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: PactaSpacing.xs),
          Text(
            '可以切到系统后台查看进度，更新完成前应用内操作保持锁定。',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      );
    }
    if (controller.readyToInstall) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            key: const ValueKey('forced-install'),
            onPressed: () => controller.installDownloaded(),
            child: const Text('立即安装'),
          ),
          if (onOpenDownloadFolder != null) ...[
            const SizedBox(height: PactaSpacing.sm),
            OutlinedButton(
              onPressed: () => onOpenDownloadFolder!.call(),
              child: const Text('打开下载文件夹'),
            ),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.canDownload)
          FilledButton(
            key: const ValueKey('forced-download'),
            onPressed: () => controller.startDownload(),
            child: const Text('下载并安装'),
          ),
        if (!controller.canDownload) ...[
          FilledButton(
            key: const ValueKey('forced-release-page'),
            onPressed: () => onOpenReleasePage(),
            child: const Text('前往网页下载'),
          ),
          const SizedBox(height: PactaSpacing.xs),
          Text(
            '这一版还没有提供应用内安装包，请从下载页面手动更新。',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// 强制信号已到、但当前专注/预约仍在进行时的非打断提示。
class DeferredUpdateBanner extends StatelessWidget {
  const DeferredUpdateBanner({super.key, required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      key: const ValueKey('deferred-update-banner'),
      color: theme.colorScheme.tertiaryContainer,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width),
          vertical: PactaSpacing.md,
        ),
        child: Row(
          children: [
            Icon(
              Icons.cloud_off_outlined,
              color: theme.colorScheme.onTertiaryContainer,
            ),
            const SizedBox(width: PactaSpacing.md),
            Expanded(
              child: Text(
                '云端同步已暂停；当前专注或预约结束后，需要更新 Pacta 才能继续同步。',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onTertiaryContainer,
                  fontWeight: PactaFonts.medium,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
