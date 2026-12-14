import 'dart:async';

import 'package:flutter/material.dart';

import '../focus/focus_repository.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_modal_sheet.dart';
import 'cloud_auto_upload.dart';
import 'cloud_snapshot_history_page.dart';
import 'cloud_snapshot_repository.dart';
import 'cloud_sync_controller.dart';
import 'cloud_sync_operations_modal.dart';
import 'cloud_sync_transfer.dart';
import 'cloud_sync_transfer_modal.dart';
import 'cloud_version_check.dart';

/// 未接入自更新门禁的宿主默认永远允许同步。
bool _alwaysCanSync() => true;

/// 一次云同步交互的编排：状态摘要、操作面板、覆盖确认与传输弹层。
///
/// 表面组件（我的页设置行、常驻同步卡片）只负责画外观；「点开之后发生
/// 什么」全部在这里，两处入口因此共享同一条弹层与传输链路。
class CloudSyncFlow extends ChangeNotifier {
  CloudSyncFlow({
    required CloudSnapshotRepository? repository,
    CloudVersionCheck? versionCheck,
    CloudAutoUploadCoordinator? autoUpload,
    FocusRepository? focusRepository,
    required Future<void> Function() onDownloaded,
    this.accountTimeZoneIdLoader,
    DateTime Function()? now,
    this.automaticPrompts = false,
    this.canSync = _alwaysCanSync,
    this.refreshPolicyBeforeSync,
  }) : _now = now ?? DateTime.now,
       _onDownloaded = onDownloaded,
       controller = CloudSyncController(
         repository: repository,
         versionCheck: versionCheck,
         autoUpload: autoUpload,
         focusRepository: focusRepository,
         onDownloaded: onDownloaded,
       ) {
    controller.addListener(_controllerChanged);
    unawaited(_loadTimeZone());
  }

  final CloudSyncController controller;
  final Future<String?> Function()? accountTimeZoneIdLoader;
  final DateTime Function() _now;
  Future<void> Function() _onDownloaded;

  /// 发现云端新版本时是否自动弹出覆盖确认（常驻入口启用）。
  final bool automaticPrompts;

  /// 同步前检查：强制更新锁定期返回 false，云端上传与下载一并冻结。
  final bool Function() canSync;

  /// 同步前重新读取云端兼容性策略；为空时沿用调用方已有的缓存判定。
  Future<void> Function()? refreshPolicyBeforeSync;

  bool _busy = false;
  bool _opening = false;
  bool _disposed = false;
  ModalRoute<dynamic>? _modalRoute;
  BuildContext? _hostContext;
  ScaffoldMessengerState? _messenger;
  String? _displayTimeZoneId;

  CloudSnapshotRepository? get repository => controller.repository;
  bool get busy => _busy || _opening;

  bool get backgroundRunning {
    final transfer = controller.activeTransfer;
    return transfer != null && transfer.running && !transfer.foregrounded;
  }

  bool get failed => controller.checkFailed;
  bool get hasPendingVersion => controller.hasPendingVersion;
  CloudSyncTransfer? get activeTransfer => controller.activeTransfer;

  /// 常驻摘要：后台传输时给真实阶段名，否则给最近一次成功同步的相对时间。
  String get summary {
    final transfer = controller.activeTransfer;
    if (transfer != null && transfer.running && !transfer.foregrounded) {
      final stageLabel = transfer.progress.stageLabel.trim();
      if (stageLabel.isNotEmpty) return stageLabel;
      return transfer.upload ? '正在上传…' : '正在下载…';
    }
    if (controller.repository == null) return '当前未配置云端连接。';
    final result = controller.result;
    if (result == null) return '尚未同步';
    return formatPactaRelativePast(
      result.succeededAt,
      now: _now(),
      timeZoneId: _displayTimeZoneId,
    );
  }

  /// 记录宿主入口的 context：自动版本提示在用户尚未打开过任何弹层时也要
  /// 能弹出，不能只依赖 [_modalRoute]。
  void attachContext(BuildContext context) {
    _hostContext = context;
  }

  /// 记录当前页面的 messenger：后台完成提示可能在弹层关闭后到达。
  void attachMessenger(ScaffoldMessengerState? messenger) {
    _messenger = messenger;
  }

  /// 依赖变化时就地更新，不打断仍在进行的后台传输。
  void updateDependencies({
    required Future<void> Function() onDownloaded,
    Future<String?> Function()? accountTimeZoneIdLoader,
    Future<void> Function()? refreshPolicyBeforeSync,
  }) {
    _onDownloaded = onDownloaded;
    this.refreshPolicyBeforeSync = refreshPolicyBeforeSync;
    controller.updateDependencies(
      versionCheck: controller.versionCheck,
      autoUpload: controller.autoUpload,
      focusRepository: controller.focusRepository,
      onDownloaded: onDownloaded,
    );
  }

  Future<void> _loadTimeZone() async {
    final loader = accountTimeZoneIdLoader;
    if (loader == null) return;
    try {
      final zone = await loader();
      if (_disposed) return;
      _displayTimeZoneId = zone;
      notifyListeners();
    } catch (_) {
      // 时区读取失败时保持当前值或回落本机时区。
    }
  }

  void _controllerChanged() {
    if (_disposed) return;
    notifyListeners();
    for (final message in controller.takeMessages()) {
      _announce(message);
    }
    if (automaticPrompts) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) unawaited(_maybeAutomatic());
      });
    }
  }

  /// 每次同步前刷新一次云端策略，再读取门禁；刷新失败沿用已有判定。
  ///
  /// 弱网下策略 RPC 可能几十秒不返回：最多等 3 秒，之后直接按已有缓存
  /// 判定，按钮不会因此像"点了没反应"。
  Future<bool> _syncAllowed() async {
    final refresh = refreshPolicyBeforeSync;
    if (refresh != null) {
      try {
        await refresh().timeout(const Duration(seconds: 3));
      } catch (_) {
        // 云端暂时不可达时，不让旧策略挡住本机已有的同步决定。
      }
    }
    return canSync();
  }

  /// 用户点击同步入口：后台传输 → 打开进度；检查失败 → 重查后继续；否则开面板。
  Future<void> open(BuildContext context) async {
    // 重入防护必须在任何网络调用之前：策略刷新可能等上几秒，期间重复点击
    // 不得再开一份弹层。
    if (_opening || _busy) return;
    _opening = true;
    notifyListeners();
    try {
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger != null) attachMessenger(messenger);
      if (!await _syncAllowed()) {
        _announce('需要更新 Pacta 后才能继续同步。');
        return;
      }
      if (!context.mounted) return;
      final transfer = controller.activeTransfer;
      if (transfer != null && transfer.running && !transfer.foregrounded) {
        await _presentTransferModal(context, transfer);
        return;
      }
      if (controller.repository == null) return;
      if (failed) {
        // 检查失败时点按不是"只重查"：重查成功后继续打开操作面板。
        final check = controller.versionCheck;
        final completedBefore = check?.completedChecks ?? 0;
        await check?.check(force: true);
        if (_disposed || !context.mounted) return;
        if (check == null || check.completedChecks == completedBefore) {
          // 重查被挂起的访问挡下或仍然失败：保留失败/禁用提示，不打开面板。
          if (failed) _announce('云端检查未完成，请稍后重试。');
          return;
        }
        // 刚重查过，面板直接复用这份云端元数据，不再多打一次网络。
        await _inspect(
          context,
          fromOpen: true,
          initialCloud: check.metadata,
          cloudAlreadyRead: true,
        );
        return;
      }
      if (!context.mounted) return;
      await _inspect(context, fromOpen: true);
    } finally {
      _opening = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// 弹层统一入口：Android 用底部弹层，桌面用对话框。
  Future<T?> _showModal<T>(
    BuildContext context,
    Widget Function(BuildContext context, bool sheet) builder,
  ) {
    if (Theme.of(context).platform == TargetPlatform.android) {
      return showPactaModalSheet<T>(
        context: context,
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
  Future<void> _openHistory(BuildContext context) async {
    final repository = controller.repository;
    if (repository == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CloudSnapshotHistoryPage(
          repository: repository,
          onRestored: _onDownloaded,
          onCancelPendingUpload: controller.autoUpload?.cancelPending,
          accountTimeZoneIdLoader: accountTimeZoneIdLoader,
          displayTimeZoneId: _displayTimeZoneId,
        ),
      ),
    );
    if (_disposed) return;
    await controller.refreshResult();
  }

  Future<void> _maybeAutomatic() async {
    if (_busy || _opening || backgroundRunning || !await _syncAllowed()) return;
    final offer = await controller.evaluateAutomatic();
    if (_disposed || _busy || _opening || offer == null) return;
    if (offer.deferred) {
      _announce('云端有待处理更新，流程结束后可选择同步。');
      return;
    }
    final context = _hostContext;
    if (context == null || !context.mounted) return;
    await _inspect(
      context,
      automatic: true,
      initialLocal: offer.local,
      initialCloud: offer.cloud,
    );
  }

  /// 打开操作面板；自动提示路径直接使用已经读好的两端状态。
  Future<void> _inspect(
    BuildContext context, {
    bool automatic = false,
    bool fromOpen = false,
    bool cloudAlreadyRead = false,
    CloudSnapshotLocalState? initialLocal,
    CloudSnapshotMetadata? initialCloud,
  }) async {
    final repository = controller.repository;
    if (repository == null ||
        _busy ||
        backgroundRunning ||
        (_opening && !fromOpen)) {
      return;
    }
    _busy = true;
    notifyListeners();
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger != null) attachMessenger(messenger);
    messenger?.hideCurrentSnackBar();
    var handedOffToTransfer = false;
    try {
      var readyLocal = initialLocal;
      final readyCloud = automatic
          ? (initialCloud ?? controller.versionCheck?.metadata)
          : initialCloud;
      if (automatic) {
        readyLocal ??= await repository.captureLocalState();
        if (_disposed ||
            controller.repository != repository ||
            readyLocal.hasUnfinishedFlow ||
            controller.versionCheck?.hasPendingVersion != true ||
            controller.versionCheck?.metadata != readyCloud) {
          return;
        }
      }
      if (!context.mounted) return;
      final selection = await _showModal<CloudSyncSelection>(
        context,
        (modalContext, sheet) => CloudSyncOperationsModal(
          sheet: sheet,
          repository: repository,
          versionCheck: controller.versionCheck,
          autoUpload: controller.autoUpload,
          resultError: controller.resultError,
          initialLocal: readyLocal,
          initialCloud: readyCloud,
          initialReady: automatic,
          cloudAlreadyRead: cloudAlreadyRead,
        ),
      );
      if (selection == null ||
          _disposed ||
          controller.repository != repository ||
          !context.mounted) {
        return;
      }
      // 弹层已完全关闭：历史页在宿主 context 上推入，绝不使用正在退场的
      // modalContext。
      if (selection.openHistory) {
        await _openHistory(context);
        return;
      }
      final direction = selection.upload;
      final cloud = selection.cloud;
      var local = selection.local;
      if (local == null) {
        // 只有用户真正选定上传/下载才扫描全库并计算指纹；打开面板与
        // 轻量预检都不触发整库快照。
        local = await repository.captureLocalState();
        if (_disposed || controller.repository != repository) return;
        if (!direction && local.hasUnfinishedFlow) {
          if (context.mounted) {
            _announce('本机有未结束的专注或预约，请先处理后再下载。');
          }
          return;
        }
      }

      if (direction &&
          await repository.isSyncedWithCloud(local: local, cloud: cloud)) {
        if (_disposed) return;
        _announce('本机与云端数据一致，无需重复上传');
        return;
      }
      if (_disposed) return;

      final transfer = controller.beginTransfer(
        upload: direction,
        local: local,
        cloud: cloud,
      );
      if (transfer == null) return;
      // 只在真正接管弹层时标记 handedOff；否则 finally 必须把 _busy 清掉。
      if (!context.mounted) return;
      handedOffToTransfer = true;
      await _presentTransferModal(context, transfer);
    } finally {
      if (!handedOffToTransfer && !_disposed) {
        _busy = false;
        notifyListeners();
        if (automaticPrompts) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!_disposed) unawaited(_maybeAutomatic());
          });
        }
      }
    }
  }

  Future<void> _presentTransferModal(
    BuildContext context,
    CloudSyncTransfer transfer,
  ) async {
    if (!context.mounted) return;
    _busy = true;
    notifyListeners();
    try {
      final outcome = await _showModal<CloudSyncTransferOutcome>(
        context,
        (context, sheet) => CloudSyncTransferModal(
          sheet: sheet,
          session: transfer,
          displayTimeZoneId: _displayTimeZoneId,
          baseline: _baselineState(transfer.local),
        ),
      );
      if (_disposed) return;
      if (outcome == CloudSyncTransferOutcome.backgrounded ||
          transfer.running) {
        _busy = false;
        notifyListeners();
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
      if (!_disposed) {
        _busy = false;
        notifyListeners();
        if (!transfer.running && automaticPrompts) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!_disposed) unawaited(_maybeAutomatic());
          });
        }
      }
    }
  }

  /// 本机相对上次成功同步的基线状态：决定下载覆盖的安全结论与风险配色。
  CloudSyncBaselineState _baselineState(CloudSnapshotLocalState local) {
    final fingerprint = controller.result?.localFingerprint;
    if (fingerprint == null || !fingerprint.startsWith('v2:')) {
      return CloudSyncBaselineState.unknown;
    }
    return fingerprint == local.fingerprint
        ? CloudSyncBaselineState.clean
        : CloudSyncBaselineState.dirty;
  }

  void _announce(String message) {
    final host = _hostContext;
    final messenger =
        _messenger ??
        (host != null && host.mounted ? ScaffoldMessenger.maybeOf(host) : null);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _disposed = true;
    _hostContext = null;
    final obsoleteRoute = _modalRoute;
    _modalRoute = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (obsoleteRoute?.isActive == true) {
        obsoleteRoute!.navigator?.removeRoute(obsoleteRoute);
      }
    });
    controller.removeListener(_controllerChanged);
    controller.dispose();
    super.dispose();
  }
}
