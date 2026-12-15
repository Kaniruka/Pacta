import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_modal_sheet.dart';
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
    CloudAutoUploadScope.focusAppointmentSettlement: '专注与预约结算完成',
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
    final surfaces = PactaSurfaces.of(context);
    final scopes = CloudAutoUploadScope.values;
    return PactaGroupedList(
      key: const ValueKey('cloud-sync-auto-upload-card'),
      backgroundColor: surfaces.page,
      children: [
        for (final scope in scopes)
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: PactaSpacing.lg,
            ),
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

/// 抽屉内的主题画布底色圆角卡片：白色抽屉表面上靠底色差划出功能分区。
class _SyncCard extends StatelessWidget {
  const _SyncCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PactaSurfaces.of(context).page,
      borderRadius: BorderRadius.circular(PactaSpacing.cardRadius),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

typedef CloudSyncSelection = ({
  bool upload,
  CloudSnapshotLocalState? local,
  CloudSnapshotMetadata? cloud,
  bool openHistory,
});

/// 同步操作面板：先弹出、后读取。
///
/// 手动点击「数据同步」时弹层首帧就出现；[CloudSnapshotRepository.inspectCloud]
/// 与轻量的 [CloudSnapshotRepository.hasUnfinishedFlow] 在面板内部并发执行，
/// 不生成整库快照。云端元数据一到就显示设备名；只有用户真正选定
/// 上传 / 下载后，外层才会在确认阶段扫描本机并计算指纹。读取失败时整个面板
/// 保留，可原地重试。
class CloudSyncOperationsModal extends StatefulWidget {
  const CloudSyncOperationsModal({
    super.key,
    required this.sheet,
    required this.repository,
    required this.versionCheck,
    required this.autoUpload,
    required this.resultError,
    this.initialLocal,
    this.initialCloud,
    this.initialReady = false,
    this.cloudAlreadyRead = false,
  });

  /// Android 底部弹层排版；桌面直接用 [AlertDialog]。
  final bool sheet;
  final CloudSnapshotRepository repository;
  final CloudVersionCheck? versionCheck;
  final CloudAutoUploadCoordinator? autoUpload;

  /// 同步记录读取失败时的提示：属于本地状态，随面板一起展示。
  final String? resultError;

  /// 自动提示路径已经读好的状态：首帧即就绪，不再重复读取。
  final CloudSnapshotLocalState? initialLocal;
  final CloudSnapshotMetadata? initialCloud;
  final bool initialReady;

  /// 调用方刚完成一次云端检查：即使 [initialCloud] 为空也不再重查。
  final bool cloudAlreadyRead;

  @override
  State<CloudSyncOperationsModal> createState() =>
      CloudSyncOperationsModalState();
}

class CloudSyncOperationsModalState extends State<CloudSyncOperationsModal> {
  CloudSnapshotLocalState? _local;
  CloudSnapshotMetadata? _cloud;
  bool _hasUnfinishedFlow = false;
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
      _hasUnfinishedFlow = readyLocal.hasUnfinishedFlow;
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

  bool get _ready => !_loading && _failure == null;

  /// 并发读取云端元数据与轻量未完成流程；整库扫描留到用户选定方向之后。
  Future<void> _load() async {
    final repository = widget.repository;
    final request = ++_request;
    // 同步抛错也要落进下面的 catch：远端实现可能不是 async 方法，
    // 读取失败不能被当成未捕获异常。调用方刚读过的云端元数据不再重查。
    final cloudFuture = widget.cloudAlreadyRead
        ? Future<CloudSnapshotMetadata?>.value(widget.initialCloud)
        : Future<CloudSnapshotMetadata?>.sync(repository.inspectCloud);
    final unfinishedFuture = Future<bool>.sync(repository.hasUnfinishedFlow);

    CloudSnapshotMetadata? cloud;
    Object? cloudFailure;
    try {
      cloud = await cloudFuture;
    } catch (error) {
      cloudFailure = error;
    }
    await _waitForEntrance();
    if (!mounted || request != _request || widget.repository != repository) {
      return;
    }
    if (cloudFailure == null) {
      // 云端元数据一到就显示来源，不等待任何本机扫描。
      setState(() => _cloud = cloud);
    }

    bool unfinished = false;
    try {
      unfinished = await unfinishedFuture;
    } catch (_) {
      // 预检失败不拦下载；用户点击时外层还会再执行完整安全检查。
    }
    if (!mounted || request != _request || widget.repository != repository) {
      return;
    }
    setState(() {
      _cloud = cloudFailure == null ? cloud : null;
      _hasUnfinishedFlow = unfinished;
      _failure = cloudFailure;
      _loading = false;
    });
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
    if (!_ready) return;
    Navigator.pop<CloudSyncSelection>(context, (
      upload: upload,
      local: _local,
      cloud: _cloud,
      openHistory: false,
    ));
  }

  void _openHistory() {
    Navigator.pop<CloudSyncSelection>(context, (
      upload: false,
      local: _local,
      cloud: _cloud,
      openHistory: true,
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
    return PactaSurfaces.wrapIfMissing(
      context,
      widget.sheet ? cloudSyncSheetSurface(context, dialog) : dialog,
    );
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

  Widget _directionButton({
    required IconData icon,
    required String label,
    required bool filled,
    required VoidCallback? onPressed,
  }) {
    if (filled) {
      return FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
      );
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
  }

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final cloud = _cloud;
    final errorStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colors.error,
    );
    final canDownload = cloud != null && !_hasUnfinishedFlow;
    final showDownloadNote = cloud != null && _hasUnfinishedFlow;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SyncCard(
          key: const ValueKey('cloud-sync-status-card'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_loading)
                Padding(
                  padding: const EdgeInsets.all(PactaSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(
                        height: 40,
                        child: Center(child: LinearProgressIndicator()),
                      ),
                      const SizedBox(height: PactaSpacing.sm),
                      const PactaSheetHelperText('正在读取云端与本机状态…'),
                    ],
                  ),
                ),
              if (_failure case final failure?)
                Padding(
                  padding: const EdgeInsets.all(PactaSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '同步未完成：${cloudSnapshotFailureText(failure)}',
                        style: errorStyle,
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: _retry,
                          child: const Text('重试'),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_ready) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    PactaSpacing.lg,
                    PactaSpacing.lg,
                    PactaSpacing.lg,
                    0,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.cloud_outlined,
                        size: PactaIconSizes.md,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: PactaSpacing.lg),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cloud == null
                                  ? '云端暂无数据，可首次上传。'
                                  : cloud.deviceName,
                              style: theme.textTheme.bodyLarge,
                            ),
                            if (cloud != null) ...[
                              const SizedBox(height: PactaSpacing.xxs),
                              Text(
                                formatPactaRelativePast(cloud.dataUpdatedAt),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.autoUpload?.blockedReason case final reason?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      PactaSpacing.lg,
                      PactaSpacing.sm,
                      PactaSpacing.lg,
                      0,
                    ),
                    child: Text('自动上传已停止：$reason', style: errorStyle),
                  ),
                if (widget.resultError case final error?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      PactaSpacing.lg,
                      PactaSpacing.sm,
                      PactaSpacing.lg,
                      0,
                    ),
                    child: Text(error, style: errorStyle),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    PactaSpacing.lg,
                    PactaSpacing.cardInfoActionGap,
                    PactaSpacing.lg,
                    showDownloadNote ? PactaSpacing.sm : PactaSpacing.lg,
                  ),
                  // 同一行等宽并排：有云端数据时双向同为描边按钮，避免视觉偏向覆盖本机；
                  // 空云端时上传升为主操作，下载禁用占位不跳动。
                  child: Row(
                    children: [
                      Expanded(
                        child: _directionButton(
                          icon: Icons.cloud_upload_outlined,
                          label: '上传',
                          filled: cloud == null,
                          onPressed: () => _select(true),
                        ),
                      ),
                      const SizedBox(width: PactaSpacing.sm),
                      Expanded(
                        child: _directionButton(
                          icon: Icons.cloud_download_outlined,
                          label: '下载',
                          filled: cloud == null,
                          onPressed: canDownload ? () => _select(false) : null,
                        ),
                      ),
                    ],
                  ),
                ),
                if (showDownloadNote)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      PactaSpacing.lg,
                      0,
                      PactaSpacing.lg,
                      PactaSpacing.lg,
                    ),
                    child: const PactaSheetHelperText('本机有未结束的专注或预约，请先处理后再下载。'),
                  ),
              ],
            ],
          ),
        ),
        if (widget.autoUpload case final coordinator?) ...[
          const PactaSectionHeader(
            title: '自动上传',
            padding: EdgeInsets.only(
              top: PactaSpacing.lg,
              bottom: PactaSpacing.sm,
            ),
          ),
          _AutoUploadSwitches(coordinator: coordinator),
        ],
        const SizedBox(height: PactaSpacing.standaloneCardGroupGap),
        _SyncCard(
          key: const ValueKey('cloud-sync-history-card'),
          child: PactaSettingsTile(
            tileKey: const ValueKey('cloud-sync-history-entry'),
            leadingIcon: Icons.history,
            title: '历史备份',
            onTap: _openHistory,
          ),
        ),
      ],
    );
  }
}
