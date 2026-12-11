import 'dart:async';

import 'package:flutter/material.dart';

import '../focus/focus_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../ui/pacta_date_format.dart';

import 'cloud_auto_upload.dart';
import 'cloud_snapshot_history_page.dart';
import 'cloud_snapshot_repository.dart';
import 'cloud_sync_controller.dart';
import 'cloud_sync_operations_modal.dart';
import 'cloud_sync_transfer.dart';
import 'cloud_sync_transfer_modal.dart';
import 'cloud_version_check.dart';

class CloudSyncCard extends StatefulWidget {
  const CloudSyncCard({
    super.key,
    required this.repository,
    required this.onDownloaded,
    this.versionCheck,
    this.focusRepository,
    this.autoUpload,
    this.accountTimeZoneIdLoader,
    this.now,
  });

  final CloudVersionCheck? versionCheck;
  final FocusRepository? focusRepository;

  /// 今日确认后的自动上传协调器；为空表示当前未配置云端连接。
  final CloudAutoUploadCoordinator? autoUpload;
  final CloudSnapshotRepository? repository;
  final Future<void> Function() onDownloaded;
  final Future<String?> Function()? accountTimeZoneIdLoader;
  final DateTime Function()? now;

  @override
  State<CloudSyncCard> createState() => _CloudSyncCardState();
}

/// 操作层的自动上传开关：本机当前用户偏好，默认关闭。
class _CloudSyncCardState extends State<CloudSyncCard> {
  bool _working = false;
  ModalRoute<dynamic>? _modalRoute;
  CloudSyncController? _controller;
  String? _displayTimeZoneId;

  @override
  void initState() {
    super.initState();
    _installController();
    _loadTimeZone();
  }

  void _installController() {
    final controller = CloudSyncController(
      repository: widget.repository,
      versionCheck: widget.versionCheck,
      autoUpload: widget.autoUpload,
      focusRepository: widget.focusRepository,
      onDownloaded: widget.onDownloaded,
    );
    controller.addListener(_controllerChanged);
    _controller = controller;
  }

  void _replaceController() {
    final previous = _controller;
    previous?.removeListener(_controllerChanged);
    previous?.dispose();
    _controller = null;
    _installController();
  }

  void _controllerChanged() {
    if (!mounted) return;
    setState(() {});
    for (final message in _controller?.takeMessages() ?? const <String>[]) {
      _announce(message);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_maybeAutomatic());
    });
  }

  Future<void> _loadTimeZone() async {
    final loader = widget.accountTimeZoneIdLoader;
    if (loader == null) return;
    try {
      final zone = await loader();
      if (!mounted) return;
      setState(() => _displayTimeZoneId = zone);
    } catch (_) {
      // 时区读取失败时保持当前值或回落本机时区。
    }
  }

  @override
  void didUpdateWidget(covariant CloudSyncCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) {
      final obsoleteRoute = _modalRoute;
      _modalRoute = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (obsoleteRoute?.isActive == true) {
          obsoleteRoute!.navigator?.removeRoute(obsoleteRoute);
        }
      });
      _working = false;
    }
    if (oldWidget.repository != widget.repository) {
      _replaceController();
    } else if (oldWidget.versionCheck != widget.versionCheck ||
        oldWidget.autoUpload != widget.autoUpload ||
        oldWidget.focusRepository != widget.focusRepository ||
        oldWidget.onDownloaded != widget.onDownloaded) {
      _controller?.updateDependencies(
        versionCheck: widget.versionCheck,
        autoUpload: widget.autoUpload,
        focusRepository: widget.focusRepository,
        onDownloaded: widget.onDownloaded,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_maybeAutomatic());
      });
    }
  }

  @override
  void dispose() {
    final obsoleteRoute = _modalRoute;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (obsoleteRoute?.isActive == true) {
        obsoleteRoute!.navigator?.removeRoute(obsoleteRoute);
      }
    });
    _controller?.removeListener(_controllerChanged);
    _controller?.dispose();
    super.dispose();
  }

  /// 弹层统一入口：Android 用底部弹层，桌面用对话框。
  ///
  /// [builder] 会拿到当前是否使用底部弹层排版；弹层内容可以在自己的 [State]
  /// 里重建，加载、失败与就绪状态切换不需要外层重新 push 一次路由。
  Future<T?> _showModal<T>(
    Widget Function(BuildContext context, bool sheet) builder,
  ) {
    if (Theme.of(context).platform == TargetPlatform.android) {
      return showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (context) {
          _modalRoute = ModalRoute.of(context);
          return builder(context, true);
        },
      );
    }
    return showDialog<T>(
      context: context,
      builder: (context) {
        _modalRoute = ModalRoute.of(context);
        return builder(context, false);
      },
    );
  }

  /// 历史备份入口：列表、指定版本恢复与本机恢复点都在这里。
  Future<void> _openHistory() async {
    final controller = _controller;
    final repository = controller?.repository;
    if (controller == null || repository == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CloudSnapshotHistoryPage(
          repository: repository,
          onRestored: widget.onDownloaded,
          onCancelPendingUpload: controller.autoUpload?.cancelPending,
          accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
          displayTimeZoneId: _displayTimeZoneId,
        ),
      ),
    );
    if (!mounted || _controller != controller) return;
    await controller.refreshResult();
  }

  Future<void> _maybeAutomatic() async {
    final controller = _controller;
    if (!mounted ||
        controller == null ||
        _working ||
        controller.activeTransfer?.running == true) {
      return;
    }
    final offer = await controller.evaluateAutomatic();
    if (!mounted || offer == null || _controller != controller) return;
    if (offer.deferred) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        const SnackBar(content: Text('云端有待处理更新，流程结束后可选择同步。')),
      );
      return;
    }
    await _inspect(
      automatic: true,
      initialLocal: offer.local,
      initialCloud: offer.cloud,
    );
  }

  /// 弹出同步操作面板。
  ///
  /// 手动点击不等待任何网络或数据库查询：弹层第一帧立刻出现，云端与本机状态
  /// 由 [CloudSyncOperationsModal] 在内部并行读取。自动提示（[automatic]）
  /// 沿用调用方已经读到的 [initialLocal] / [initialCloud]，先确认本机没有未
  /// 结束的专注或预约，再让弹层首帧就是就绪态。
  Future<void> _inspect({
    bool automatic = false,
    CloudSnapshotLocalState? initialLocal,
    CloudSnapshotMetadata? initialCloud,
  }) async {
    final controller = _controller;
    final repository = controller?.repository;
    if (controller == null ||
        repository == null ||
        _working ||
        controller.activeTransfer?.running == true) {
      return;
    }
    setState(() {
      _working = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    // 面板会重新读取两端状态并自带失败提示，旧的同步反馈不叠在面板上。
    messenger.hideCurrentSnackBar();
    var handedOffToTransfer = false;
    try {
      var readyLocal = initialLocal;
      final readyCloud = automatic
          ? (initialCloud ?? controller.versionCheck?.metadata)
          : null;
      if (automatic) {
        readyLocal ??= await repository.captureLocalState();
        if (!mounted || _controller != controller) return;
        if (readyLocal.hasUnfinishedFlow ||
            controller.versionCheck?.hasPendingVersion != true ||
            controller.versionCheck?.metadata != readyCloud) {
          return;
        }
      }
      final selection = await _showModal<CloudSyncSelection>(
        (context, sheet) => CloudSyncOperationsModal(
          sheet: sheet,
          repository: repository,
          versionCheck: controller.versionCheck,
          autoUpload: controller.autoUpload,
          resultError: controller.resultError,
          onOpenHistory: _openHistory,
          initialLocal: readyLocal,
          initialCloud: readyCloud,
          initialReady: automatic,
        ),
      );
      if (selection == null || !mounted || _controller != controller) {
        return;
      }
      final direction = selection.upload;
      final local = selection.local;
      final cloud = selection.cloud;

      if (direction &&
          await repository.isSyncedWithCloud(local: local, cloud: cloud)) {
        if (!mounted || _controller != controller) return;
        _announce('本机与云端数据一致，无需重复上传');
        return;
      }
      if (!mounted || _controller != controller) return;

      final transfer = controller.beginTransfer(
        upload: direction,
        local: local,
        cloud: cloud,
      );
      if (transfer == null) return;
      handedOffToTransfer = true;
      await _presentTransferModal(transfer);
    } finally {
      if (!handedOffToTransfer && mounted && _controller == controller) {
        setState(() => _working = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_maybeAutomatic());
        });
      }
    }
  }

  Future<void> _presentTransferModal(CloudSyncTransfer transfer) async {
    final controller = _controller;
    if (controller == null || !mounted) return;
    setState(() => _working = true);
    try {
      final outcome = await _showModal<CloudSyncTransferOutcome>(
        (context, sheet) => CloudSyncTransferModal(
          sheet: sheet,
          session: transfer,
          displayTimeZoneId: _displayTimeZoneId,
          baseline: _baselineState(transfer.local),
        ),
      );
      if (!mounted || _controller != controller) return;
      if (outcome == CloudSyncTransferOutcome.backgrounded ||
          transfer.running) {
        setState(() => _working = false);
        return;
      }
      controller.clearTransfer();
      if (outcome == CloudSyncTransferOutcome.succeeded || transfer.succeeded) {
        _announce(transfer.successMessage);
      } else if (outcome == CloudSyncTransferOutcome.cancelled ||
          transfer.cancelled) {
        _announce(transfer.cancelMessage);
      }
    } finally {
      if (mounted && _controller == controller) {
        setState(() => _working = false);
        if (!transfer.running) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_maybeAutomatic());
          });
        }
      }
    }
  }

  /// 本机相对上次成功同步的基线状态：决定下载覆盖的安全结论与风险配色。
  CloudSyncBaselineState _baselineState(CloudSnapshotLocalState local) {
    final fingerprint = _controller?.result?.localFingerprint;
    if (fingerprint == null || !fingerprint.startsWith('v2:')) {
      return CloudSyncBaselineState.unknown;
    }
    return fingerprint == local.fingerprint
        ? CloudSyncBaselineState.clean
        : CloudSyncBaselineState.dirty;
  }

  /// 常驻摘要只报最近一次成功同步的相对时间；方向、检查中与失败反馈改为弹层
  /// 内容或非阻断 SnackBar，不再占用常驻摘要。转入后台的传输显示真实阶段名
  /// （与进度弹层读同一份 [CloudSyncTransfer.progress]），没有阶段名时才退回
  /// 静态方向文案。
  String get _summary {
    final transfer = _controller?.activeTransfer;
    if (transfer != null && transfer.running && !transfer.foregrounded) {
      final stageLabel = transfer.progress.stageLabel.trim();
      if (stageLabel.isNotEmpty) return stageLabel;
      return transfer.upload ? '正在上传…' : '正在下载…';
    }
    if (_controller?.repository == null) return '当前未配置云端连接。';
    final result = _controller?.result;
    if (result == null) return '尚未同步';
    return formatPactaRelativePast(
      result.succeededAt,
      now: (widget.now ?? DateTime.now)(),
      timeZoneId: _displayTimeZoneId,
    );
  }

  void _announce(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final transfer = _controller?.activeTransfer;
    final backgroundRunning =
        transfer != null && transfer.running && !transfer.foregrounded;
    final failed = _controller?.checkFailed == true;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Tooltip(
        message: backgroundRunning
            ? '查看同步进度'
            : failed
            ? '重试云端检查'
            : '查看云同步',
        child: InkWell(
          onTap: backgroundRunning
              ? () => _presentTransferModal(transfer)
              : _controller?.repository == null || _working
              ? null
              : failed
              ? () => _controller!.versionCheck!.check(force: true)
              : () => _inspect(),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // 窄屏（< 400dp）把时间放到标题下一行时，两者必须在同一个
                // 列里左对齐：状态行留在图标右侧的内容列内，就不能掉到图标
                // 正下方，也不会因尾部箭头压缩而错位。
                final compact = constraints.maxWidth < 400;
                // 时间戳始终是一行：窄屏下它跟标题同列左对齐，宽屏下右对齐。
                // 平板/桌面（≥400dp）下的错位来自「标题与状态各占一半 flex」：
                // 状态短的时候文本从 50% 分界处开始右对齐，看上去飘在卡片中间。
                // 这里让状态只按内容取宽、紧贴箭头，剩余宽度全给标题。
                final status = Text(
                  _summary,
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: compact ? TextAlign.start : TextAlign.end,
                  softWrap: false,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                );
                final heading = Text(
                  '数据同步',
                  style: Theme.of(context).textTheme.titleMedium,
                );
                return Row(
                  // 标题、状态与箭头严格同一条水平中线：任一侧换行或行高不同
                  // 都不会把另一侧顶偏。
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(Icons.cloud_sync_outlined),
                    const SizedBox(width: 12),
                    Expanded(
                      child: compact
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                heading,
                                const SizedBox(height: 4),
                                status,
                              ],
                            )
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(child: heading),
                                const SizedBox(width: 12),
                                // 非 flex 子项按内容取宽并夹紧上限：状态贴着
                                // 箭头右对齐，只有真放不下才省略。
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: constraints.maxWidth * 0.5,
                                  ),
                                  child: status,
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(width: 4),
                    if (backgroundRunning)
                      SizedBox(
                        width: PactaIconSizes.compact,
                        height: PactaIconSizes.compact,
                        child: CircularProgressIndicator(
                          value: transfer.progress.fraction.clamp(0.05, 1.0),
                          strokeWidth: 2.5,
                        ),
                      )
                    else
                      Icon(failed ? Icons.refresh : Icons.chevron_right),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
