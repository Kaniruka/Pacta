import 'package:flutter/foundation.dart';

import 'cloud_snapshot_failure_text.dart';
import 'cloud_snapshot_history.dart';
import 'cloud_snapshot_repository.dart';
import 'cloud_sync_result.dart';

/// One manual upload or download, driven by [CloudSyncController].
///
/// The transfer owns its run state and cancellation token, so the modal and the
/// card both read the same progress whether the modal is open or the transfer
/// continues in the background. All user-visible completion messages are
/// produced here; the presentation layer only displays them.
class CloudSyncTransfer extends ChangeNotifier {
  CloudSyncTransfer({
    required this.repository,
    required this.upload,
    required this.local,
    this.cloud,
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

  bool _started = false;
  bool _running = false;
  bool _succeeded = false;
  bool _cancelled = false;
  bool _persistenceFailed = false;
  bool _retryable = true;
  bool _foregrounded = false;
  bool _detached = false;
  String? _errorMessage;
  CloudSyncTransferProgress _progress = const CloudSyncTransferProgress(
    fraction: 0,
    stageLabel: '准备中…',
  );
  CloudSyncCancellationToken? _token;

  bool get started => _started;
  bool get running => _running;
  bool get succeeded => _succeeded;
  bool get cancelled => _cancelled;
  bool get persistenceFailed => _persistenceFailed;
  bool get retryable => _retryable;
  bool get foregrounded => _foregrounded;
  String? get errorMessage => _errorMessage;
  CloudSyncTransferProgress get progress => _progress;

  String get successMessage => upload ? '上传完成，已覆盖云端数据。' : '下载完成，已覆盖本机数据。';

  String get cancelMessage => upload ? '已取消上传。' : '已取消下载，本机数据保持不变。';

  /// The modal is visible: completion stays in the modal instead of becoming a
  /// background announcement.
  void attachModal() => _foregrounded = true;

  void detachModal() => _foregrounded = false;

  /// Releases the transfer without waiting: the card is going away or the
  /// account/repository changed. A late progress callback becomes a no-op.
  void detachAll() {
    _detached = true;
    _token?.cancel();
    dispose();
  }

  void cancel() {
    if (!_running || !_progress.cancellable) return;
    _token?.cancel();
  }

  void _onProgress(CloudSyncTransferProgress value) {
    if (_detached) return;
    _progress = value;
    notifyListeners();
  }

  Future<void> start() async {
    if (_running || _detached) return;
    _started = true;
    _running = true;
    _succeeded = false;
    _cancelled = false;
    _persistenceFailed = false;
    _retryable = true;
    _errorMessage = null;
    _progress = CloudSyncTransferProgress(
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
          source: 'manual',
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
      _running = false;
      _succeeded = true;
      _progress = CloudSyncTransferProgress(
        fraction: 1.0,
        stageLabel: upload ? '上传完成' : '下载完成',
        cancellable: false,
      );
      if (_foregrounded) {
        notifyListeners();
      } else {
        onBackgroundFinished(successMessage, isFailure: false);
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
      _running = false;
      _persistenceFailed = true;
      _retryable = false;
      _errorMessage = upload
          ? '数据已上传，但本机同步记录未保存。请重新查看云端核对结果，勿重复上传。'
          : '数据已下载，但本机同步记录未保存。请重新查看云端核对结果，勿重复下载。';
      if (_foregrounded) {
        notifyListeners();
      } else {
        onBackgroundFinished(_errorMessage!, isFailure: true);
      }
    } catch (error) {
      if (_detached) return;
      _running = false;
      final isStale =
          error is CloudUploadRevisionChanged ||
          (error is StateError &&
              (error.message.contains('确认期间发生变化') ||
                  error.message.contains('云端快照已变化')));
      _retryable = !isStale;
      _errorMessage = isStale
          ? '同步未完成：${cloudSnapshotFailureText(error)} 请重新查看云端数据后再选择方向。'
          : '同步未完成：${cloudSnapshotFailureText(error)}';
      if (_foregrounded) {
        notifyListeners();
      } else {
        onBackgroundFinished(_errorMessage!, isFailure: true);
      }
    }
  }

  void _handleCancel() {
    if (_detached) return;
    _running = false;
    _cancelled = true;
    if (_foregrounded) {
      notifyListeners();
    } else {
      onBackgroundFinished(cancelMessage, isFailure: false);
    }
  }
}
