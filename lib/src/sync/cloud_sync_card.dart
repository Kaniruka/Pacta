import 'dart:async';

import 'package:flutter/material.dart';

import '../focus/focus_repository.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';

import 'cloud_auto_upload.dart';
import 'cloud_snapshot_history.dart';
import 'cloud_snapshot_history_page.dart';
import 'cloud_snapshot_repository.dart';
import 'cloud_sync_result.dart';
import 'cloud_version_check.dart';

/// 三张对比卡之间的统一纵向间距。
///
/// 「本机数据」「云端数据」「覆盖风险」是同一条信息链上的三段，间距必须
/// 一致；散落成三个不同值的 `SizedBox` 会让整块看起松散不齐。
const double _comparisonCardGap = PactaSpacing.md;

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
class _AutoUploadSwitch extends StatefulWidget {
  const _AutoUploadSwitch({required this.coordinator});

  final CloudAutoUploadCoordinator coordinator;

  @override
  State<_AutoUploadSwitch> createState() => _AutoUploadSwitchState();
}

class _AutoUploadSwitchState extends State<_AutoUploadSwitch> {
  bool? _enabled;
  bool _working = false;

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
    setState(() => _enabled = widget.coordinator.enabled);
  }

  Future<void> _toggle(bool value) async {
    if (_working) return;
    setState(() {
      _working = true;
      _enabled = value;
    });
    try {
      await widget.coordinator.setEnabled(value);
    } catch (_) {
      if (mounted) setState(() => _enabled = widget.coordinator.enabled);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('今日确认后自动上传'),
      subtitle: const Text('只上传一次；关闭开关会取消待上传请求。'),
      value: _enabled ?? false,
      onChanged: _working ? null : _toggle,
    );
  }
}

class _CloudSyncCardState extends State<CloudSyncCard> {
  bool _working = false;
  bool _deferred = false;
  bool _evaluating = false;
  int _presentedCheck = 0;
  StreamSubscription<dynamic>? _focusSubscription;
  ModalRoute<dynamic>? _modalRoute;
  _CloudSyncTransferSession? _activeTransfer;

  void _watchFocus() {
    _focusSubscription?.cancel();
    _focusSubscription = widget.focusRepository?.watchSessions().listen((_) {
      if (_deferred) unawaited(_checkAfterFlow());
    });
  }

  Future<void> _checkAfterFlow() async {
    final repository = widget.repository;
    if (repository == null) return;
    try {
      final local = await repository.captureLocalState();
      if (!mounted ||
          widget.repository != repository ||
          local.hasUnfinishedFlow) {
        return;
      }
      if (!_deferred) return;
      _deferred = false;
      await widget.versionCheck?.check(force: true);
    } catch (_) {
      // A failed discovery cannot interrupt a focus flow.
    }
  }

  Future<void> _maybeAutomatic() async {
    final check = widget.versionCheck;
    final repository = widget.repository;
    if (!mounted ||
        _working ||
        _evaluating ||
        repository == null ||
        widget.focusRepository == null ||
        check == null ||
        check.checking ||
        check.failed ||
        !check.hasPendingVersion ||
        check.completedChecks == _presentedCheck) {
      return;
    }
    _evaluating = true;
    try {
      final local = await repository.captureLocalState();
      if (!mounted ||
          check != widget.versionCheck ||
          !check.hasPendingVersion) {
        return;
      }
      _deferred = local.hasUnfinishedFlow;
      if (_deferred) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          const SnackBar(content: Text('云端有待处理更新，流程结束后可选择同步。')),
        );
        return;
      }
      _presentedCheck = check.completedChecks;
      // 已经读到本机与云端状态：弹层首帧就是就绪态，不再重复查库。
      await _inspect(
        automatic: true,
        initialLocal: local,
        initialCloud: check.metadata,
      );
    } catch (_) {
      // Discovery must never block ordinary local use.
    } finally {
      _evaluating = false;
    }
  }

  String? _resultError;
  CloudSyncResult? _result;
  String? _displayTimeZoneId;
  int _resultRequest = 0;

  String? _reportedAutoUploadStop;

  @override
  void initState() {
    super.initState();
    widget.versionCheck?.addListener(_versionChanged);
    widget.autoUpload?.addListener(_autoUploadChanged);
    _loadResult();
    _loadTimeZone();
    _watchFocus();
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

  /// 自动上传被云端版本或请求冲突挡住时提示一次，避免静默不传。
  void _autoUploadChanged() {
    if (!mounted) return;
    final reason = widget.autoUpload?.blockedReason;
    if (reason == null) {
      _reportedAutoUploadStop = null;
    } else if (reason != _reportedAutoUploadStop) {
      _reportedAutoUploadStop = reason;
      _announce('自动上传已停止：$reason');
    }
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant CloudSyncCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.versionCheck != widget.versionCheck) {
      oldWidget.versionCheck?.removeListener(_versionChanged);
      widget.versionCheck?.addListener(_versionChanged);
    }
    if (oldWidget.autoUpload != widget.autoUpload) {
      oldWidget.autoUpload?.removeListener(_autoUploadChanged);
      widget.autoUpload?.addListener(_autoUploadChanged);
      _reportedAutoUploadStop = widget.autoUpload?.blockedReason;
    }
    if (oldWidget.focusRepository != widget.focusRepository) _watchFocus();
    if (oldWidget.repository != widget.repository) {
      final obsoleteRoute = _modalRoute;
      _modalRoute = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (obsoleteRoute?.isActive == true) {
          obsoleteRoute!.navigator?.removeRoute(obsoleteRoute);
        }
      });
      _activeTransfer?.removeListener(_activeTransferChanged);
      _activeTransfer?.detachAll();
      _activeTransfer = null;
      _presentedCheck = 0;
      _deferred = false;
      _working = false;
      _result = null;
      _resultError = null;
      _loadResult();
    }
  }

  void _versionChanged() {
    if (mounted) {
      if (widget.versionCheck?.hasPendingVersion != true) _deferred = false;
      setState(() {});
      _syncFailureFeedback();
      unawaited(_loadResult());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_maybeAutomatic());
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
    _activeTransfer?.removeListener(_activeTransferChanged);
    _activeTransfer?.detachAll();
    _activeTransfer = null;
    widget.versionCheck?.removeListener(_versionChanged);
    widget.autoUpload?.removeListener(_autoUploadChanged);
    _focusSubscription?.cancel();
    super.dispose();
  }

  void _activeTransferChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadResult() async {
    final request = ++_resultRequest;
    final repository = widget.repository;
    try {
      final result = await repository?.loadSyncResult();
      if (mounted &&
          widget.repository == repository &&
          request == _resultRequest) {
        setState(() {
          _result = result;
          _resultError = null;
        });
      }
    } catch (_) {
      if (mounted &&
          widget.repository == repository &&
          request == _resultRequest) {
        setState(() => _resultError = '同步记录读取失败，请重新查看云端。');
      }
    }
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
    final repository = widget.repository;
    if (repository == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CloudSnapshotHistoryPage(
          repository: repository,
          onRestored: widget.onDownloaded,
          onCancelPendingUpload: widget.autoUpload?.cancelPending,
          accountTimeZoneIdLoader: widget.accountTimeZoneIdLoader,
          displayTimeZoneId: _displayTimeZoneId,
        ),
      ),
    );
    if (!mounted || widget.repository != repository) return;
    await _loadResult();
  }

  /// 弹出同步操作面板。
  ///
  /// 手动点击不等待任何网络或数据库查询：弹层第一帧立刻出现，云端与本机状态
  /// 由 [_CloudSyncOperationsModal] 在内部并行读取。自动提示（[automatic]）
  /// 沿用调用方已经读到的 [initialLocal] / [initialCloud]，先确认本机没有未
  /// 结束的专注或预约，再让弹层首帧就是就绪态。
  Future<void> _inspect({
    bool automatic = false,
    CloudSnapshotLocalState? initialLocal,
    CloudSnapshotMetadata? initialCloud,
  }) async {
    final repository = widget.repository;
    if (repository == null || _working || _activeTransfer?.running == true) {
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
          ? (initialCloud ?? widget.versionCheck?.metadata)
          : null;
      if (automatic) {
        readyLocal ??= await repository.captureLocalState();
        if (!mounted || widget.repository != repository) return;
        if (readyLocal.hasUnfinishedFlow ||
            widget.versionCheck?.hasPendingVersion != true ||
            widget.versionCheck?.metadata != readyCloud) {
          _deferred = readyLocal.hasUnfinishedFlow;
          return;
        }
      }
      final selection = await _showModal<_CloudSyncSelection>(
        (context, sheet) => _CloudSyncOperationsModal(
          sheet: sheet,
          repository: repository,
          versionCheck: widget.versionCheck,
          autoUpload: widget.autoUpload,
          resultError: _resultError,
          onOpenHistory: _openHistory,
          initialLocal: readyLocal,
          initialCloud: readyCloud,
          initialReady: automatic,
        ),
      );
      if (selection == null || !mounted || widget.repository != repository) {
        return;
      }
      final direction = selection.upload;
      final local = selection.local;
      final cloud = selection.cloud;

      if (direction &&
          await repository.isSyncedWithCloud(local: local, cloud: cloud)) {
        if (!mounted || widget.repository != repository) return;
        _announce('本机与云端数据一致，无需重复上传');
        return;
      }
      if (!mounted || widget.repository != repository) return;

      final session = _CloudSyncTransferSession(
        repository: repository,
        upload: direction,
        local: local,
        cloud: cloud,
        onBeforeDownload: () async => widget.autoUpload?.cancelPending(),
        onAfterUpload: () async => widget.autoUpload?.cancelPending(),
        onSuccessHandled: () {
          if (mounted && widget.repository == repository) {
            widget.versionCheck?.handled();
          }
        },
        onResultRefresh: () async {
          if (mounted && widget.repository == repository) {
            await _loadResult();
          }
        },
        onDownloaded: () async {
          if (mounted && widget.repository == repository) {
            await widget.onDownloaded();
          }
        },
        onBackgroundFinished: (message, {required isFailure}) {
          if (!mounted || widget.repository != repository) return;
          _clearActiveTransfer();
          _announce(message);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            unawaited(_maybeAutomatic());
          });
        },
      );
      _setActiveTransfer(session);
      handedOffToTransfer = true;
      await _presentTransferModal(session);
    } finally {
      if (!handedOffToTransfer && mounted && widget.repository == repository) {
        setState(() => _working = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          unawaited(_maybeAutomatic());
        });
      }
    }
  }

  void _setActiveTransfer(_CloudSyncTransferSession session) {
    _activeTransfer?.removeListener(_activeTransferChanged);
    _activeTransfer = session;
    session.addListener(_activeTransferChanged);
    if (mounted) setState(() {});
  }

  void _clearActiveTransfer() {
    final current = _activeTransfer;
    if (current == null) return;
    current.removeListener(_activeTransferChanged);
    current.dispose();
    _activeTransfer = null;
    if (mounted) setState(() {});
  }

  Future<void> _presentTransferModal(_CloudSyncTransferSession session) async {
    final repository = widget.repository;
    if (repository == null || !mounted) return;
    setState(() => _working = true);
    try {
      final outcome = await _showModal<_TransferModalOutcome>(
        (context, sheet) => _CloudSyncTransferModal(
          sheet: sheet,
          session: session,
          displayTimeZoneId: _displayTimeZoneId,
          baseline: _baselineState(session.local),
        ),
      );
      if (!mounted || widget.repository != repository) return;
      if (outcome == _TransferModalOutcome.backgrounded || session.running) {
        setState(() => _working = false);
        return;
      }
      _clearActiveTransfer();
      if (outcome == _TransferModalOutcome.succeeded || session.succeeded) {
        _announce(session.upload ? '上传完成，已覆盖云端数据。' : '下载完成，已覆盖本机数据。');
      } else if (outcome == _TransferModalOutcome.cancelled ||
          session.cancelled) {
        _announce(session.upload ? '已取消上传。' : '已取消下载，本机数据保持不变。');
      }
    } finally {
      if (mounted && widget.repository == repository) {
        setState(() => _working = false);
        if (!session.running) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            unawaited(_maybeAutomatic());
          });
        }
      }
    }
  }

  /// 本机相对上次成功同步的基线状态：决定下载覆盖的安全结论与风险配色。
  _BaselineState _baselineState(CloudSnapshotLocalState local) {
    final fingerprint = _result?.localFingerprint;
    if (fingerprint == null || !fingerprint.startsWith('v2:')) {
      return _BaselineState.unknown;
    }
    return fingerprint == local.fingerprint
        ? _BaselineState.clean
        : _BaselineState.dirty;
  }

  /// 常驻摘要只报最近一次成功同步的相对时间；方向、检查中与失败反馈改为弹层
  /// 内容或非阻断 SnackBar，不再占用常驻摘要。
  String get _summary {
    final transfer = _activeTransfer;
    if (transfer != null && transfer.running && !transfer.foregrounded) {
      return transfer.upload ? '正在上传…' : '正在下载…';
    }
    if (widget.repository == null) return '当前未配置云端连接。';
    final result = _result;
    if (result == null) return '尚未同步';
    return formatPactaRelativePast(
      result.succeededAt,
      now: (widget.now ?? DateTime.now)(),
      timeZoneId: _displayTimeZoneId,
    );
  }

  bool _reportedFailure = false;

  void _announce(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  /// 云端检查失败只在状态变化时提示一次，避免每次重建重复弹消息。
  void _syncFailureFeedback() {
    final failed = widget.versionCheck?.failed == true;
    if (!failed) {
      _reportedFailure = false;
      return;
    }
    if (_reportedFailure) return;
    _reportedFailure = true;
    _announce('云端检查失败，稍后可重试。');
  }

  @override
  Widget build(BuildContext context) {
    final transfer = _activeTransfer;
    final backgroundRunning =
        transfer != null && transfer.running && !transfer.foregrounded;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Tooltip(
        message: backgroundRunning
            ? '查看同步进度'
            : widget.versionCheck?.failed == true
            ? '重试云端检查'
            : '查看云同步',
        child: InkWell(
          onTap: backgroundRunning
              ? () => _presentTransferModal(transfer)
              : widget.repository == null || _working
              ? null
              : widget.versionCheck?.failed == true
              ? () => widget.versionCheck!.check(force: true)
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
                      Icon(
                        widget.versionCheck?.failed == true
                            ? Icons.refresh
                            : Icons.chevron_right,
                      ),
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

enum _TransferModalOutcome {
  succeeded,
  cancelled,
  backgrounded,
  dismissedError,
}

/// 本机相对上次成功同步的基线状态：决定下载覆盖的安全结论与风险配色。
enum _BaselineState { clean, dirty, unknown }

class _CloudSyncTransferSession extends ChangeNotifier {
  _CloudSyncTransferSession({
    required this.repository,
    required this.upload,
    required this.local,
    required this.cloud,
    required this.onBeforeDownload,
    required this.onAfterUpload,
    required this.onSuccessHandled,
    required this.onResultRefresh,
    required this.onDownloaded,
    required this.onBackgroundFinished,
  });

  final CloudSnapshotRepository repository;
  final bool upload;
  final CloudSnapshotLocalState local;
  final CloudSnapshotMetadata? cloud;
  final Future<void> Function() onBeforeDownload;
  final Future<void> Function() onAfterUpload;
  final VoidCallback onSuccessHandled;
  final Future<void> Function() onResultRefresh;
  final Future<void> Function() onDownloaded;
  final void Function(String message, {required bool isFailure})
  onBackgroundFinished;

  bool started = false;
  bool running = false;
  bool succeeded = false;
  bool cancelled = false;
  bool persistenceFailed = false;
  bool retryable = true;
  String? errorMessage;
  CloudSyncTransferProgress progress = const CloudSyncTransferProgress(
    fraction: 0,
    stageLabel: '准备中…',
  );

  CloudSyncCancellationToken? _token;
  bool foregrounded = false;
  bool _detached = false;

  void attachModal() {
    foregrounded = true;
  }

  void detachModal() {
    foregrounded = false;
  }

  void detachAll() {
    _detached = true;
    _token?.cancel();
    dispose();
  }

  void cancel() {
    if (!running || !progress.cancellable) return;
    _token?.cancel();
  }

  void _onProgress(CloudSyncTransferProgress value) {
    if (_detached) return;
    progress = value;
    notifyListeners();
  }

  Future<void> start() async {
    if (running || _detached) return;
    started = true;
    running = true;
    succeeded = false;
    cancelled = false;
    persistenceFailed = false;
    retryable = true;
    errorMessage = null;
    progress = CloudSyncTransferProgress(
      fraction: 0.05,
      stageLabel: upload ? '正在准备本机快照…' : '正在校验本机状态…',
    );
    final token = CloudSyncCancellationToken();
    _token = token;
    notifyListeners();

    try {
      if (upload) {
        await repository.uploadLocal(
          expectedRevision: cloud?.revision ?? 0,
          expectedFingerprint: local.fingerprint,
          cancellationToken: token,
          onProgress: _onProgress,
        );
        if (_detached) return;
        if (token.isCancelled) {
          _handleCancel();
          return;
        }
        await onAfterUpload();
      } else {
        await onBeforeDownload();
        if (_detached) return;
        if (token.isCancelled) {
          _handleCancel();
          return;
        }
        await repository.downloadCloud(
          expectedRevision: cloud!.revision,
          expectedFingerprint: local.fingerprint,
          cancellationToken: token,
          onProgress: _onProgress,
        );
        if (_detached) return;
        if (token.isCancelled) {
          _handleCancel();
          return;
        }
      }
      if (_detached) return;
      onSuccessHandled();
      await onResultRefresh();
      if (_detached) return;
      if (!upload) {
        await onDownloaded();
      }
      if (_detached) return;
      running = false;
      succeeded = true;
      progress = CloudSyncTransferProgress(
        fraction: 1.0,
        stageLabel: upload ? '上传完成' : '下载完成',
        cancellable: false,
      );
      if (foregrounded) {
        notifyListeners();
      } else {
        onBackgroundFinished(
          upload ? '上传完成，已覆盖云端数据。' : '下载完成，已覆盖本机数据。',
          isFailure: false,
        );
      }
    } on CloudUploadCancelled {
      _handleCancel();
    } on CloudRestoreCancelled {
      _handleCancel();
    } on CloudSyncResultPersistenceException {
      if (_detached) return;
      onSuccessHandled();
      await onResultRefresh();
      if (_detached) return;
      if (!upload) {
        await onDownloaded();
      }
      if (_detached) return;
      running = false;
      persistenceFailed = true;
      retryable = false;
      errorMessage = upload
          ? '数据已上传，但本机同步记录未保存。请重新查看云端核对结果，勿重复上传。'
          : '数据已下载，但本机同步记录未保存。请重新查看云端核对结果，勿重复下载。';
      if (foregrounded) {
        notifyListeners();
      } else {
        onBackgroundFinished(errorMessage!, isFailure: true);
      }
    } catch (error) {
      if (_detached) return;
      running = false;
      final isStale =
          error is CloudUploadRevisionChanged ||
          (error is StateError &&
              (error.message.contains('确认期间发生变化') ||
                  error.message.contains('云端快照已变化')));
      retryable = !isStale;
      errorMessage = isStale
          ? '同步未完成：${_snapshotFailureText(error)} 请重新查看云端数据后再选择方向。'
          : '同步未完成：${_snapshotFailureText(error)}';
      if (foregrounded) {
        notifyListeners();
      } else {
        onBackgroundFinished(errorMessage!, isFailure: true);
      }
    }
  }

  void _handleCancel() {
    if (_detached) return;
    running = false;
    cancelled = true;
    if (foregrounded) {
      notifyListeners();
    } else {
      onBackgroundFinished(
        upload ? '已取消上传。' : '已取消下载，本机数据保持不变。',
        isFailure: false,
      );
    }
  }
}

class _CloudSyncTransferModal extends StatefulWidget {
  const _CloudSyncTransferModal({
    required this.sheet,
    required this.session,
    required this.displayTimeZoneId,
    required this.baseline,
  });

  final bool sheet;
  final _CloudSyncTransferSession session;
  final String? displayTimeZoneId;
  final _BaselineState baseline;

  @override
  State<_CloudSyncTransferModal> createState() =>
      _CloudSyncTransferModalState();
}

class _CloudSyncTransferModalState extends State<_CloudSyncTransferModal> {
  bool _popped = false;

  @override
  void initState() {
    super.initState();
    widget.session.attachModal();
    widget.session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSessionChanged);
    widget.session.detachModal();
    super.dispose();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    if (widget.session.succeeded) {
      _closeWith(_TransferModalOutcome.succeeded);
      return;
    }
    if (widget.session.cancelled) {
      _closeWith(_TransferModalOutcome.cancelled);
      return;
    }
    setState(() {});
  }

  void _closeWith(_TransferModalOutcome? outcome) {
    if (_popped || !mounted) return;
    _popped = true;
    Navigator.of(context).pop(outcome);
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final dialog = !session.started
        ? _buildConfirmDialog(context)
        : session.running
        ? _buildProgressDialog(context)
        : _buildErrorDialog(context);
    return widget.sheet ? _sheetSurface(context, dialog) : dialog;
  }

  AlertDialog _buildConfirmDialog(BuildContext context) {
    final session = widget.session;
    final upload = session.upload;
    final local = session.local;
    final cloud = session.cloud;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final localIsNewer =
        cloud != null && local.dataUpdatedAt.isAfter(cloud.dataUpdatedAt);
    final cloudIsNewer =
        cloud != null && cloud.dataUpdatedAt.isAfter(local.dataUpdatedAt);
    final isDestructive = upload ? cloud != null : local.rowCount > 0;
    // 风险配色随真实状态变化：可安全更新用信息/中性色；回退、未同步修改或
    // 无法确认基线用警告色；上传会覆盖较新的云端快照保持错误色。
    final Color calloutBg;
    final Color calloutFg;
    final IconData calloutIcon;
    if (upload) {
      if (cloudIsNewer) {
        calloutBg = colors.errorContainer;
        calloutFg = colors.onErrorContainer;
        calloutIcon = Icons.error_outline;
      } else if (cloud != null) {
        calloutBg = colors.tertiaryContainer;
        calloutFg = colors.onTertiaryContainer;
        calloutIcon = Icons.warning_amber_rounded;
      } else {
        calloutBg = colors.surfaceContainerLow;
        calloutFg = colors.onSurfaceVariant;
        calloutIcon = Icons.info_outline;
      }
    } else if (widget.baseline == _BaselineState.clean && !localIsNewer) {
      calloutBg = colors.surfaceContainerLow;
      calloutFg = colors.onSurfaceVariant;
      calloutIcon = Icons.info_outline;
    } else {
      calloutBg = colors.tertiaryContainer;
      calloutFg = colors.onTertiaryContainer;
      calloutIcon = Icons.warning_amber_rounded;
    }

    final tabularStyle = theme.textTheme.bodyMedium?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final secondaryTabularStyle = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final actionLabel = upload
        ? (cloud == null ? '确认上传' : '覆盖云端')
        : (local.rowCount > 0 ? '覆盖本机' : '确认下载');

    return AlertDialog(
      constraints: const BoxConstraints(maxWidth: 560),
      title: Text(upload ? '上传并覆盖云端？' : '下载并覆盖本机？'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SnapshotComparisonCard(
              key: const ValueKey('cloud-sync-compare-local'),
              icon: Icons.smartphone_outlined,
              title: '本机数据',
              isNewer: localIsNewer,
              children: [
                // 标题已经写明「本机」，正文不再重复前缀。两张卡用同一套
                // 行序（条数 / 更新时间），差异由数字本身表达。
                Text('${local.rowCount} 条记录', style: tabularStyle),
                const SizedBox(height: PactaSpacing.xs),
                Text(
                  formatPactaDateTimeSeconds(
                    local.dataUpdatedAt,
                    timeZoneId: widget.displayTimeZoneId,
                  ),
                  style: secondaryTabularStyle,
                ),
              ],
            ),
            const SizedBox(height: _comparisonCardGap),
            _SnapshotComparisonCard(
              key: const ValueKey('cloud-sync-compare-cloud'),
              icon: Icons.cloud_outlined,
              title: '云端数据',
              isNewer: cloudIsNewer,
              children: cloud == null
                  ? [Text('云端暂无备份。', style: secondaryTabularStyle)]
                  : [
                      Text('${cloud.rowCount} 条记录', style: tabularStyle),
                      const SizedBox(height: PactaSpacing.xs),
                      Text(
                        formatPactaDateTimeSeconds(
                          cloud.uploadedAt,
                          timeZoneId: widget.displayTimeZoneId,
                        ),
                        style: secondaryTabularStyle,
                      ),
                      const SizedBox(height: PactaSpacing.xs),
                      Text(
                        '来自 ${cloud.deviceName}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
            ),
            const SizedBox(height: _comparisonCardGap),
            Container(
              key: const ValueKey('cloud-sync-risk-callout'),
              padding: const EdgeInsets.all(PactaSpacing.md),
              decoration: BoxDecoration(
                color: calloutBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(calloutIcon, size: PactaIconSizes.sm, color: calloutFg),
                  const SizedBox(width: PactaSpacing.sm),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 一句「会发生什么」加一句状态感知的安全检查；设备
                        // 来源与两端条数只由上方对比卡承担，不再复述。
                        Text(
                          upload
                              ? (cloud == null
                                    ? '本机数据将作为首份云端快照。'
                                    : '将用本机数据替换云端；云端当前快照会被覆盖。')
                              : '将用云端快照完整替换本机数据；未上传到云端的修改无法恢复。',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: calloutFg,
                            fontWeight: PactaFonts.medium,
                          ),
                        ),
                        if (upload && cloudIsNewer) ...[
                          const SizedBox(height: PactaSpacing.xs),
                          Text(
                            '云端较新，上传会覆盖这些更新。',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: calloutFg,
                            ),
                          ),
                        ],
                        if (!upload) ...[
                          const SizedBox(height: PactaSpacing.xs),
                          Text(
                            _downloadSafety(localIsNewer),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: calloutFg,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: PactaSpacing.sm),
            Text(
              '设备设置和登录状态不变。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => _closeWith(null), child: const Text('取消')),
        FilledButton(
          style: isDestructive
              ? FilledButton.styleFrom(
                  backgroundColor: colors.error,
                  foregroundColor: colors.onError,
                )
              : null,
          onPressed: () => unawaited(session.start()),
          child: Text(actionLabel),
        ),
      ],
    );
  }

  /// 下载方向唯一的安全检查句：先看基线，再结合云端与本机的新旧。
  String _downloadSafety(bool localIsNewer) {
    switch (widget.baseline) {
      case _BaselineState.unknown:
        return '无法确认本机是否有未同步修改，请谨慎覆盖。';
      case _BaselineState.dirty:
        return '本机有尚未同步的修改，覆盖后无法恢复。';
      case _BaselineState.clean:
        return localIsNewer
            ? '本机自上次同步后没有修改，但云端快照比本机旧；下载会回退到较早的数据。'
            : '本机自上次成功同步后没有修改；云端快照较新，可安全更新。';
    }
  }

  AlertDialog _buildProgressDialog(BuildContext context) {
    final session = widget.session;
    final progress = session.progress;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final percent = (progress.fraction.clamp(0.0, 1.0) * 100).round();
    return AlertDialog(
      constraints: const BoxConstraints(maxWidth: 560),
      title: Text(session.upload ? '正在上传到云端' : '正在从云端更新'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(value: progress.fraction.clamp(0.0, 1.0)),
          const SizedBox(height: PactaSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  progress.stageLabel,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: PactaSpacing.sm),
              Text(
                '$percent%',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (!progress.cancellable) ...[
            const SizedBox(height: PactaSpacing.sm),
            Text(
              '正在提交数据，请稍候…',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: progress.cancellable ? session.cancel : null,
          child: const Text('取消'),
        ),
        FilledButton.tonal(
          onPressed: () {
            session.detachModal();
            _closeWith(_TransferModalOutcome.backgrounded);
          },
          child: const Text('转入后台'),
        ),
      ],
    );
  }

  AlertDialog _buildErrorDialog(BuildContext context) {
    final session = widget.session;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AlertDialog(
      constraints: const BoxConstraints(maxWidth: 560),
      title: Text(session.upload ? '上传未完成' : '下载未完成'),
      content: Container(
        padding: const EdgeInsets.all(PactaSpacing.md),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline,
              size: PactaIconSizes.sm,
              color: colors.onErrorContainer,
            ),
            const SizedBox(width: PactaSpacing.sm),
            Expanded(
              child: Text(
                session.errorMessage ?? '同步未完成，请重试。',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _closeWith(_TransferModalOutcome.dismissedError),
          child: const Text('关闭'),
        ),
        if (session.retryable)
          FilledButton(
            onPressed: () => unawaited(session.start()),
            child: const Text('重试'),
          ),
      ],
    );
  }
}

/// 用户在操作面板里选中的方向，以及当时读到的两端状态。
///
/// `upload` 为 true 表示上传（用本机覆盖云端）；外层据此沿用原有的覆盖确认、
/// 防重复与冲突检测流程，反馈与执行语义都不变。
typedef _CloudSyncSelection = ({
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
class _CloudSyncOperationsModal extends StatefulWidget {
  const _CloudSyncOperationsModal({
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
  State<_CloudSyncOperationsModal> createState() =>
      _CloudSyncOperationsModalState();
}

class _CloudSyncOperationsModalState extends State<_CloudSyncOperationsModal> {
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
    Navigator.pop<_CloudSyncSelection>(context, (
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
    return widget.sheet ? _sheetSurface(context, dialog) : dialog;
  }

  List<Widget> _actions(BuildContext context) => [
    if (_ready &&
        _cloud != null &&
        widget.versionCheck?.hasPendingVersion == true)
      TextButton(onPressed: _ignore, child: const Text('忽略此版本提醒')),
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
          Text('同步未完成：${_snapshotFailureText(failure)}', style: errorStyle),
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
          _AutoUploadSwitch(coordinator: coordinator),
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

class _SnapshotComparisonCard extends StatelessWidget {
  const _SnapshotComparisonCard({
    super.key,
    required this.icon,
    required this.title,
    required this.isNewer,
    required this.children,
  });

  final IconData icon;
  final String title;
  final bool isNewer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(PactaSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: PactaIconSizes.sm,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: PactaSpacing.sm),
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
              if (isNewer) ...[
                const SizedBox(width: PactaSpacing.sm),
                const PactaStatusBadge(
                  label: '较新',
                  tone: PactaStatusBadgeTone.primary,
                ),
              ],
            ],
          ),
          const SizedBox(height: PactaSpacing.sm),
          ...children,
        ],
      ),
    );
  }
}

/// 把 [AlertDialog] 的标题、内容与底栏动作排成 Android 底部弹层。
///
/// 内容自带滚动容器，这里只负责最大高度、安全间距与动作换行。
Widget _sheetSurface(BuildContext context, AlertDialog dialog) {
  return Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .85,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DefaultTextStyle(
              style: Theme.of(context).textTheme.titleLarge!,
              child: dialog.title!,
            ),
            const SizedBox(height: 16),
            Flexible(child: dialog.content ?? const SizedBox.shrink()),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: dialog.actions ?? const <Widget>[],
            ),
          ],
        ),
      ),
    ),
  );
}

/// 云快照失败的用户可见文案。
///
/// [CloudSnapshotRepository] 用英文 `StateError` 表达内部校验（快照不存在、
/// 表集合不合法、某列值类型异常）。这些是实现细节，不直接摊到屏上：常见
/// 几种换成可继续操作的中文；其余仍先经 [formatUserError] 脱敏（PostgREST、
/// socket 等会换成统一中文），最后仍只剩英文时给通用提示。
String _snapshotFailureText(Object error) {
  if (error is StateError) {
    final message = error.message.trim();
    final lower = message.toLowerCase();
    if (lower.contains('cloud snapshot does not exist')) {
      return '云端快照已不存在，请重新上传本机数据。';
    }
    if (lower.contains('snapshot table set is invalid')) {
      return '云端快照的数据结构不受支持，请重新上传本机数据。';
    }
    if (lower.contains('invalid value type')) {
      return '云端快照中有字段的值类型无法识别，请重新上传本机数据。';
    }
  }
  final formatted = formatUserError(error);
  return _containsChinese(formatted) ? formatted : '请检查网络与登录状态。';
}

bool _containsChinese(String text) => RegExp(r'[\u4e00-\u9fff]').hasMatch(text);
