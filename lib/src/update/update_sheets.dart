import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_form_controls.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_modal_sheet.dart';
import '../ui/pacta_sheet_option_tile.dart';
import 'update_controller.dart';
import 'update_mirror.dart';
import 'update_mirror_speed.dart';

/// 升级前提示：发现新版本时展示该版更新内容。
///
/// 非强制更新提供「稍后」与「忽略此版本」；下载开始后同一张弹层就地变成
/// 进度视图，用户可以随时收起、让下载在后台继续。
Future<void> showUpdatePromptSheet(
  BuildContext context,
  UpdateController controller,
) {
  return showPactaModalSheet<void>(
    context: context,
    builder: (_) => _UpdatePromptSheet(controller: controller),
  );
}

/// 升级后首次冷启的「本次更新内容」，每个版本只出现一次。
///
/// 关闭方式不改变「已经看过」：点按钮、滑动下滑或点遮罩关闭都会把当前
/// 版本记为已阅，下一次冷启不再重复弹出。
Future<void> showWhatsNewSheet(
  BuildContext context,
  UpdateController controller,
) async {
  await showPactaModalSheet<void>(
    context: context,
    builder: (_) => _WhatsNewSheet(controller: controller),
  );
  await controller.dismissWhatsNew();
}

/// 「关于 Pacta」里的常驻更新日志。
Future<void> showChangelogSheet(
  BuildContext context,
  UpdateController controller,
) {
  return showPactaModalSheet<void>(
    context: context,
    builder: (_) => _ChangelogSheet(controller: controller),
  );
}

/// 下载源选择：直连、内置加速镜像或自定义前缀。
Future<void> showUpdateMirrorSheet(
  BuildContext context,
  UpdateController controller,
) {
  return showPactaModalSheet<void>(
    context: context,
    builder: (_) => _MirrorSheet(controller: controller),
  );
}

Widget _changelogBody(BuildContext context, String text) {
  final theme = Theme.of(context);
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(PactaSpacing.md),
    decoration: BoxDecoration(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(PactaSpacing.md),
    ),
    child: Text(text, style: theme.textTheme.bodyMedium),
  );
}

class _UpdatePromptSheet extends StatelessWidget {
  const _UpdatePromptSheet({required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final candidate = controller.candidate;
        final version = candidate?.versionLabel ?? '';
        return PactaModalSheet(
          title: '发现新版本 $version',
          subtitle: '当前版本 ${controller.currentLabel}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _changelogBody(context, controller.changelogText),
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
      Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: PactaSpacing.sm,
        runSpacing: PactaSpacing.sm,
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
          FilledButton(
            key: const ValueKey('update-download'),
            onPressed: controller.canDownload
                ? () => controller.startDownload()
                : () => controller.openReleasePage(),
            child: Text(controller.canDownload ? '下载并安装' : '前往网页下载'),
          ),
        ],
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
    return PactaModalSheet(
      title: '本次更新内容',
      subtitle: 'Pacta ${controller.current.short}',
      closeButtonKey: const ValueKey('whats-new-dismiss'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _changelogBody(context, controller.currentChangelogText),
          const SizedBox(height: PactaSpacing.lg),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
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
    return PactaModalSheet(
      title: controller.currentChangelogTitle,
      subtitle: controller.currentChangelogFromNetwork
          ? null
          : '离线内容，联网后可查看完整更新说明。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _changelogBody(context, controller.currentChangelogText),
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
  final Map<String, UpdateMirrorProbeResult> _speedResults = {};
  final Set<String> _probingKeys = {};
  bool _probing = false;

  @override
  void initState() {
    super.initState();
    _customPrefix = TextEditingController();
    widget.controller.readMirror().then((mirror) {
      if (!mounted) return;
      setState(() {
        _selected = mirror;
        // 只有自定义源才把已保存前缀回填到输入框；切到自定义时不能误填
        // 内置镜像的地址。
        if (mirror.kind == UpdateMirrorKind.custom) {
          _customPrefix.text = mirror.prefix;
        }
      });
    });
  }

  @override
  void dispose() {
    _customPrefix.dispose();
    super.dispose();
  }

  UpdateMirror get _customMirror => UpdateMirror(
    kind: UpdateMirrorKind.custom,
    label: '自定义镜像',
    prefix: _customPrefix.text,
  );

  List<UpdateMirror> get _options => <UpdateMirror>[
    UpdateMirror.direct,
    ...UpdateMirror.builtin,
    _customMirror,
  ];

  void _select(UpdateMirror mirror) => setState(() => _selected = mirror);

  String _domainOf(UpdateMirror mirror) {
    if (mirror.kind == UpdateMirrorKind.direct) return 'github.com';
    final host = Uri.tryParse(mirror.effectivePrefix)?.host;
    return host == null || host.isEmpty ? '填写镜像前缀' : host;
  }

  Widget? _speedBadge(String storageKey) {
    if (_probingKeys.contains(storageKey)) {
      return PactaStatusBadge(
        key: ValueKey('update-mirror-speed-badge-$storageKey'),
        label: '测速中',
      );
    }
    final result = _speedResults[storageKey];
    if (result == null) return null;
    final key = ValueKey('update-mirror-speed-badge-$storageKey');
    return switch (result.status) {
      UpdateMirrorProbeStatus.timeout => PactaStatusBadge(
        key: key,
        label: '超时',
        tone: PactaStatusBadgeTone.error,
      ),
      UpdateMirrorProbeStatus.unavailable => PactaStatusBadge(
        key: key,
        label: '不可用',
      ),
      UpdateMirrorProbeStatus.success => PactaStatusBadge(
        key: key,
        label: '${result.milliseconds} ms',
        tone: switch (result.milliseconds ?? 0) {
          final ms when ms < 500 => PactaStatusBadgeTone.success,
          final ms when ms <= 1500 => PactaStatusBadgeTone.warning,
          _ => PactaStatusBadgeTone.error,
        },
      ),
    };
  }

  Future<void> _runSpeedTest() async {
    if (_probing) return;
    final targets = _options
        .where(
          (mirror) =>
              mirror.kind != UpdateMirrorKind.custom ||
              mirror.effectivePrefix.isNotEmpty,
        )
        .toList(growable: false);
    setState(() {
      _probing = true;
      _probingKeys
        ..clear()
        ..addAll(targets.map((mirror) => mirror.storageKey));
      _speedResults.removeWhere((key, _) => !_probingKeys.contains(key));
    });
    try {
      await Future.wait([
        for (final mirror in targets)
          widget.controller.probeMirror(mirror).then((result) {
            if (!mounted) return;
            setState(() {
              _speedResults[mirror.storageKey] = result;
              _probingKeys.remove(mirror.storageKey);
            });
          }),
      ]);
    } finally {
      if (mounted) {
        setState(() {
          _probing = false;
          _probingKeys.clear();
        });
      }
    }
  }

  Future<void> _save() async {
    final selected = _selected;
    if (selected == null) return;
    final mirror = selected.kind == UpdateMirrorKind.custom
        ? _customMirror
        : selected;
    await widget.controller.saveMirror(mirror);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return PactaModalSheet(
      title: '下载源',
      subtitle: '网络访问 GitHub 不畅时，可以换一个下载源。',
      footer: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const ValueKey('update-mirror-speed-test'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _probing ? null : _runSpeedTest,
              icon: const Icon(Icons.speed, size: PactaIconSizes.sm),
              label: Text(_probing ? '测速中' : '测速'),
            ),
          ),
          const SizedBox(width: PactaSpacing.sm),
          Expanded(
            child: FilledButton(
              key: const ValueKey('update-mirror-save'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: selected == null ? null : _save,
              child: const Text('保存'),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          RadioGroup<String>(
            groupValue: selected?.storageKey,
            onChanged: (value) {
              if (value == null) return;
              for (final mirror in _options) {
                if (mirror.storageKey == value) {
                  _select(mirror);
                  return;
                }
              }
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, mirror) in _options.indexed) ...[
                  if (index > 0)
                    const SizedBox(height: PactaSpacing.sheetOptionGap),
                  PactaSheetOptionTile(
                    tileKey: ValueKey(
                      'update-mirror-option-${mirror.storageKey}',
                    ),
                    selected: selected?.storageKey == mirror.storageKey,
                    leading: PactaSheetRadio<String>(value: mirror.storageKey),
                    title: mirror.label,
                    subtitle: _domainOf(mirror),
                    trailing: _speedBadge(mirror.storageKey),
                    onTap: () => _select(mirror),
                  ),
                ],
              ],
            ),
          ),
          if (selected?.kind == UpdateMirrorKind.custom) ...[
            const SizedBox(height: PactaSpacing.md),
            TextField(
              key: const ValueKey('update-mirror-custom-prefix'),
              controller: _customPrefix,
              scrollPadding: PactaSpacing.inputScrollPadding,
              decoration: pactaCardInputDecoration(
                context,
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
          ],
        ],
      ),
    );
  }
}
