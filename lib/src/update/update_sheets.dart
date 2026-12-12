import 'package:flutter/material.dart';

import '../theme/pacta_spacing.dart';
import 'update_controller.dart';
import 'update_mirror.dart';

/// 升级前提示：发现新版本时展示该版更新内容。
///
/// 非强制更新提供「稍后」与「忽略此版本」；下载开始后同一张弹层就地变成
/// 进度视图，用户可以随时收起、让下载在后台继续。
Future<void> showUpdatePromptSheet(
  BuildContext context,
  UpdateController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _UpdatePromptSheet(controller: controller),
  );
}

/// 升级后首次冷启的「本次更新内容」，每个版本只出现一次。
Future<void> showWhatsNewSheet(
  BuildContext context,
  UpdateController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _WhatsNewSheet(controller: controller),
  );
}

/// 「关于 Pacta」里的常驻更新日志。
Future<void> showChangelogSheet(
  BuildContext context,
  UpdateController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ChangelogSheet(controller: controller),
  );
}

/// 下载源选择：直连、内置加速镜像或自定义前缀。
Future<void> showUpdateMirrorSheet(
  BuildContext context,
  UpdateController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _MirrorSheet(controller: controller),
  );
}

Widget _sheetSurface(BuildContext context, Widget child) {
  final theme = Theme.of(context);
  return ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
    ),
    child: Padding(
      padding: EdgeInsets.only(
        left: PactaSpacing.xl,
        right: PactaSpacing.xl,
        top: PactaSpacing.lg,
        bottom: PactaSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: DefaultTextStyle.merge(
          style: theme.textTheme.bodyMedium ?? const TextStyle(),
          child: child,
        ),
      ),
    ),
  );
}

Widget _changelogBody(BuildContext context, UpdateController controller) {
  final theme = Theme.of(context);
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(PactaSpacing.md),
    decoration: BoxDecoration(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(PactaSpacing.md),
    ),
    child: Text(controller.changelogText, style: theme.textTheme.bodyMedium),
  );
}

class _UpdatePromptSheet extends StatelessWidget {
  const _UpdatePromptSheet({required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final candidate = controller.candidate;
        final version = candidate?.versionLabel ?? '';
        return _sheetSurface(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('发现新版本 $version', style: theme.textTheme.titleLarge),
              const SizedBox(height: PactaSpacing.xs),
              Text(
                '当前版本 ${controller.currentLabel}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: PactaSpacing.md),
              _changelogBody(context, controller),
              const SizedBox(height: PactaSpacing.lg),
              ..._actions(context),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _actions(BuildContext context) {
    if (controller.downloadPhase == UpdateDownloadPhase.failed) {
      return _failureActions(context);
    }
    if (controller.downloading) {
      return _progressActions(context);
    }
    if (controller.readyToInstall) {
      return _readyActions(context);
    }
    return [
      Row(
        children: [
          TextButton(
            key: const ValueKey('update-later'),
            onPressed: () {
              controller.snoozePreUpdate();
              Navigator.of(context).pop();
            },
            child: const Text('稍后'),
          ),
          TextButton(
            key: const ValueKey('update-ignore-version'),
            onPressed: () async {
              await controller.ignorePreUpdate();
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('忽略此版本'),
          ),
          const Spacer(),
          FilledButton(
            key: const ValueKey('update-download'),
            onPressed: controller.canDownload
                ? () => controller.startDownload()
                : null,
            child: Text(controller.canDownload ? '下载并安装' : '前往网页下载'),
          ),
        ],
      ),
      if (!controller.canDownload)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => controller.openReleasePage(),
            child: const Text('打开下载页面'),
          ),
        ),
    ];
  }

  List<Widget> _failureActions(BuildContext context) => [
    Text(
      controller.downloadError ?? '下载失败，请稍后再试。',
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
    const SizedBox(height: PactaSpacing.md),
    Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
        const SizedBox(width: PactaSpacing.sm),
        FilledButton(
          onPressed: () => controller.startDownload(),
          child: const Text('重试'),
        ),
      ],
    ),
  ];

  List<Widget> _progressActions(BuildContext context) {
    final fraction = controller.downloadFraction;
    return [
      LinearProgressIndicator(value: fraction),
      const SizedBox(height: PactaSpacing.sm),
      Row(
        children: [
          Text(
            fraction == null ? '正在下载…' : '已下载 ${(fraction * 100).round()}%',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Spacer(),
          TextButton(
            key: const ValueKey('update-background'),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('后台下载'),
          ),
        ],
      ),
      const SizedBox(height: PactaSpacing.xs),
      Text(
        '可以收起后继续使用 Pacta，完成后会通知你。',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ];
  }

  List<Widget> _readyActions(BuildContext context) => [
    Row(
      children: [
        const Spacer(),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('稍后安装'),
        ),
        const SizedBox(width: PactaSpacing.sm),
        FilledButton(
          key: const ValueKey('update-install'),
          onPressed: () async {
            final installed = await controller.installDownloaded();
            if (!context.mounted) return;
            if (installed) Navigator.of(context).pop();
          },
          child: const Text('立即安装'),
        ),
      ],
    ),
  ];
}

class _WhatsNewSheet extends StatelessWidget {
  const _WhatsNewSheet({required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _sheetSurface(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('本次更新内容', style: theme.textTheme.titleLarge),
          const SizedBox(height: PactaSpacing.xs),
          Text(
            'Pacta ${controller.current.short}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: PactaSpacing.md),
          _changelogBody(context, controller),
          const SizedBox(height: PactaSpacing.lg),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: const ValueKey('whats-new-dismiss'),
              onPressed: () async {
                await controller.dismissWhatsNew();
                if (context.mounted) Navigator.of(context).pop();
              },
              child: const Text('知道了'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangelogSheet extends StatelessWidget {
  const _ChangelogSheet({required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _sheetSurface(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(controller.changelogTitle, style: theme.textTheme.titleLarge),
          if (!controller.changelogFromNetwork) ...[
            const SizedBox(height: PactaSpacing.xs),
            Text(
              '离线内容，联网后可查看完整更新说明。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: PactaSpacing.md),
          _changelogBody(context, controller),
          const SizedBox(height: PactaSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (controller.updateAvailable)
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    showUpdatePromptSheet(context, controller);
                  },
                  child: Text('更新到 ${controller.candidate!.versionLabel}'),
                ),
              TextButton(
                onPressed: () => controller.openReleasePage(),
                child: const Text('打开下载页面'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MirrorSheet extends StatefulWidget {
  const _MirrorSheet({required this.controller});

  final UpdateController controller;

  @override
  State<_MirrorSheet> createState() => _MirrorSheetState();
}

class _MirrorSheetState extends State<_MirrorSheet> {
  UpdateMirror? _selected;
  late final TextEditingController _customPrefix;

  @override
  void initState() {
    super.initState();
    _customPrefix = TextEditingController();
    widget.controller.readMirror().then((mirror) {
      if (!mounted) return;
      setState(() => _selected = mirror);
      _customPrefix.text = mirror.prefix;
    });
  }

  @override
  void dispose() {
    _customPrefix.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _selected;
    return _sheetSurface(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('下载源', style: theme.textTheme.titleLarge),
          const SizedBox(height: PactaSpacing.xs),
          Text(
            '网络访问 GitHub 不畅时，可以换一个下载源。',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: PactaSpacing.md),
          RadioGroup<String>(
            groupValue: selected?.storageKey,
            onChanged: (value) {
              if (value == null || selected == null) return;
              if (value == 'custom') {
                setState(
                  () => _selected = UpdateMirror(
                    kind: UpdateMirrorKind.custom,
                    label: '自定义镜像',
                    prefix: _customPrefix.text,
                  ),
                );
                return;
              }
              for (final mirror in <UpdateMirror>[
                UpdateMirror.direct,
                ...UpdateMirror.builtin,
              ]) {
                if (mirror.storageKey == value) {
                  setState(() => _selected = mirror);
                  return;
                }
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final mirror in <UpdateMirror>[
                  UpdateMirror.direct,
                  ...UpdateMirror.builtin,
                ])
                  RadioListTile<String>(
                    value: mirror.storageKey,
                    title: Text(mirror.label),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
                const RadioListTile<String>(
                  value: 'custom',
                  title: Text('自定义镜像'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ],
            ),
          ),
          if (selected?.kind == UpdateMirrorKind.custom) ...[
            TextField(
              controller: _customPrefix,
              decoration: const InputDecoration(
                labelText: '镜像前缀',
                hintText: 'https://example.com/',
              ),
              onChanged: (value) => setState(
                () => _selected = UpdateMirror(
                  kind: UpdateMirrorKind.custom,
                  label: '自定义镜像',
                  prefix: value,
                ),
              ),
            ),
            const SizedBox(height: PactaSpacing.xs),
          ],
          const SizedBox(height: PactaSpacing.lg),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: selected == null
                  ? null
                  : () async {
                      await widget.controller.saveMirror(selected);
                      if (context.mounted) Navigator.of(context).pop();
                    },
              child: const Text('保存'),
            ),
          ),
        ],
      ),
    );
  }
}
