import 'dart:async';

import 'package:flutter/material.dart';

import 'cloud_auto_upload.dart';
import 'cloud_auto_upload_signal.dart';
import 'cloud_snapshot_failure_text.dart';
import 'cloud_snapshot_repository.dart';
import 'cloud_sync_sheet_surface.dart';
import 'cloud_version_check.dart';

class _AutoUploadSwitches extends StatefulWidget {
  const _AutoUploadSwitches({required this.coordinator});

  final CloudAutoUploadCoordinator coordinator;

  @override
  State<_AutoUploadSwitches> createState() => _AutoUploadSwitchesState();
}

class _AutoUploadSwitchesState extends State<_AutoUploadSwitches> {
  bool _loaded = false;
  bool _working = false;

  static const _labels = {
    CloudAutoUploadScope.planScheduleNotes: '计划、日程与随手记变动',
    CloudAutoUploadScope.focusAppointmentSettlement: '专注 / 预约结算完成',
    CloudAutoUploadScope.nationalFocus: '国策变动',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await widget.coordinator.load();
    } catch (_) {
      // 读取失败保持未知，交给用户重开面板。
    }
    if (!mounted) return;
    setState(() => _loaded = true);
  }

  Future<void> _toggle(CloudAutoUploadScope scope, bool value) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await widget.coordinator.setScopeEnabled(scope, value);
    } catch (_) {
      // 保存失败时协调器已回滚开关；界面随监听重建。
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text('自动上传', style: theme.textTheme.titleSmall),
        for (final scope in CloudAutoUploadScope.values)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_labels[scope]!),
            value: widget.coordinator.isEnabled(scope),
            onChanged: _loaded && !_working
                ? (value) => _toggle(scope, value)
                : null,
          ),
      ],
    );
  }
}

typedef CloudSyncSelection = ({
  bool upload,
  CloudSnapshotLocalState local,
  CloudSnapshotMetadata? cloud,
});

/// 同步操作面板：先弹出、后读取。
///
/// 手动点击「数据同步」时弹层首帧就出现；[CloudSnapshotRepository.inspectCloud]
/// 与 [CloudSnapshotRepository.captureLocalState] 在面板内部并行执行。读取完成
/// 前只呈现本地即可用的自动上传开关、历史备份与关闭，绝不把上一次读到的结果
/// 当成当前状态；读取失败时整个面板保留，可原地重试。选定方向时把
/// (direction, local, cloud) 交回外层继续确认与执行。
class CloudSyncOperationsModal extends StatefulWidget {
  const CloudSyncOperationsModal({
    super.key,
    required this.sheet,
    required this.repository,
    required this.versionCheck,
    required this.autoUpload,
    required this.resultError,
    required this.onOpenHistory,
    this.initialLocal,
    this.initialCloud,
    this.initialReady = false,
  });

  /// Android 底部弹层排版；桌面直接用 [AlertDialog]。
  final bool sheet;
  final CloudSnapshotRepository repository;
  final CloudVersionCheck? versionCheck;
  final CloudAutoUploadCoordinator? autoUpload;

  /// 同步记录读取失败时的提示：属于本地状态，随面板一起展示。
  final String? resultError;
  final Future<void> Function() onOpenHistory;

  /// 自动提示路径已经读好的状态：首帧即就绪，不再重复读取。
  final CloudSnapshotLocalState? initialLocal;
  final CloudSnapshotMetadata? initialCloud;
  final bool initialReady;

  @override
  State<CloudSyncOperationsModal> createState() =>
      CloudSyncOperationsModalState();
}

class CloudSyncOperationsModalState extends State<CloudSyncOperationsModal> {
  CloudSnapshotLocalState? _local;
  CloudSnapshotMetadata? _cloud;
  Object? _failure;
  bool _loading = false;
  int _request = 0;

  /// 弹层卸载信号：任何入场等待都与它竞速，避免挂起。
  final Completer<void> _disposed = Completer<void>();

  @override
  void initState() {
    super.initState();
    widget.autoUpload?.addListener(_autoUploadChanged);
    final readyLocal = widget.initialLocal;
    if (widget.initialReady && readyLocal != null) {
      _local = readyLocal;
      _cloud = widget.initialCloud;
    } else {
      _loading = true;
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    widget.autoUpload?.removeListener(_autoUploadChanged);
    if (!_disposed.isCompleted) _disposed.complete();
    super.dispose();
  }

  void _autoUploadChanged() {
    if (mounted) setState(() {});
  }

  bool get _ready => !_loading && _failure == null && _local != null;

  /// 并行读取云端与本机状态；任何一路失败都留在面板内，可原地重试。
  /// 先云端、后本机：弹层首帧立即探测云端，本机全表快照等入场动画结束。
  ///
  /// 手动点「数据同步」时弹层在 0ms 就出现；若同一帧再跑一次整库扫描与
  /// 指纹计算，转场动画会被主线程上的 SQLite 读取拖住，看起来像"点一下
  /// 卡住"。云端探测是网络调用，不占主线程，可以马上发；本机扫描留到
  /// 路由动画完成后。任何一路失败都留在面板内，可原地重试。
  Future<void> _load() async {
    final repository = widget.repository;
    final request = ++_request;
    // 云端探测在首帧立即发出；它的失败也要在这个 async 调用里被吞掉，
    // 否则会变成未捕获异常，并在入场等待期间挂起整个弹层。
    CloudSnapshotMetadata? cloud;
    Object? cloudFailure;
    try {
      cloud = await repository.inspectCloud();
    } catch (error) {
      cloudFailure = error;
    }
    await _waitForEntrance();
    if (!mounted || request != _request || widget.repository != repository) {
      return;
    }
    if (cloudFailure != null) {
      setState(() {
        _failure = cloudFailure;
        _loading = false;
      });
      return;
    }
    try {
      final local = await repository.captureLocalState();
      if (!mounted || request != _request || widget.repository != repository) {
        return;
      }
      setState(() {
        _cloud = cloud;
        _local = local;
        _failure = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _request || widget.repository != repository) {
        return;
      }
      setState(() {
        _failure = error;
        _loading = false;
      });
    }
  }

  /// 等这一帧画完，再按路由动画状态决定何时读本机库。
  ///
  /// 无动画路由（测试里的 home、已完成的弹层）在首帧后立刻开始；有入场
  /// 动画的路由等 animation 完成后才开始，转场期间不再插入整库读取。
  /// 所有等待都与 [_disposed] 竞速：弹层被提前关掉时立即醒来，不会留下
  /// 一个永远不完成的 Completer。
  Future<void> _waitForEntrance() async {
    final firstFrame = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!firstFrame.isCompleted) firstFrame.complete();
    });
    await Future.any<void>([firstFrame.future, _disposed.future]);
    if (!mounted) return;
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || animation.status == AnimationStatus.completed) {
      return;
    }
    final settled = Completer<void>();
    void listener(AnimationStatus status) {
      if (status != AnimationStatus.completed &&
          status != AnimationStatus.dismissed) {
        return;
      }
      animation.removeStatusListener(listener);
      if (!settled.isCompleted) settled.complete();
    }

    animation.addStatusListener(listener);
    // 动画可能在注册监听之前就已经完成。
    listener(animation.status);
    await Future.any<void>([settled.future, _disposed.future]);
    animation.removeStatusListener(listener);
  }

  void _retry() {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failure = null;
    });
    unawaited(_load());
  }

  void _select(bool upload) {
    final local = _local;
    if (local == null) return;
    Navigator.pop<CloudSyncSelection>(context, (
      upload: upload,
      local: local,
      cloud: _cloud,
    ));
  }

  Future<void> _ignore() async {
    final versionCheck = widget.versionCheck;
    final cloud = _cloud;
    if (versionCheck == null || cloud == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await versionCheck.ignore(cloud);
      if (!mounted || !context.mounted) return;
      Navigator.pop(context);
    } catch (_) {
      if (messenger.mounted) {
        messenger.showSnackBar(const SnackBar(content: Text('忽略未保存，请重试。')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dialog = AlertDialog(
      constraints: const BoxConstraints(maxWidth: 560),
      title: const Text('云端与本机'),
      content: SingleChildScrollView(child: _content(context)),
      actions: _actions(context),
    );
    return widget.sheet ? cloudSyncSheetSurface(context, dialog) : dialog;
  }

  List<Widget> _actions(BuildContext context) => [
    if (_ready &&
        _cloud != null &&
        widget.versionCheck?.hasPendingVersion == true)
      TextButton(onPressed: _ignore, child: const Text('忽略此版本提醒')),
    if (!widget.sheet)
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('关闭'),
      ),
  ];

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    final local = _local;
    final cloud = _cloud;
    final errorStyle = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.error,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_loading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
          const Text('正在读取云端与本机状态…'),
        ],
        if (_failure case final failure?) ...[
          Text('同步未完成：${cloudSnapshotFailureText(failure)}', style: errorStyle),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(onPressed: _retry, child: const Text('重试')),
          ),
        ],
        if (_ready && local != null) ...[
          Text(cloud == null ? '云端暂无数据，可首次上传。' : '云端来源：${cloud.deviceName}'),
          if (widget.autoUpload?.blockedReason case final reason?) ...[
            const SizedBox(height: 8),
            Text('自动上传已停止：$reason', style: errorStyle),
          ],
          if (widget.resultError case final error?) ...[
            const SizedBox(height: 8),
            Text(error, style: errorStyle),
          ],
          if (cloud != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: local.hasUnfinishedFlow
                    ? null
                    : () => _select(false),
                icon: const Icon(Icons.cloud_download_outlined),
                label: const Text('下载'),
              ),
            ),
            if (local.hasUnfinishedFlow) ...[
              const SizedBox(height: 8),
              const Text('本机有未结束的专注或预约，请先处理后再下载。'),
            ],
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _select(true),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('上传'),
            ),
          ),
        ],
        if (widget.autoUpload case final coordinator?) ...[
          const SizedBox(height: 4),
          _AutoUploadSwitches(coordinator: coordinator),
        ],
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.history),
          title: const Text('历史备份'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            Navigator.pop(context);
            unawaited(widget.onOpenHistory());
          },
        ),
      ],
    );
  }
}
