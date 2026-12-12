import 'dart:async';

import 'package:flutter/foundation.dart';

import '../focus/focus_repository.dart';
import 'cloud_auto_upload.dart';
import 'cloud_snapshot_repository.dart';
import 'cloud_sync_result.dart';
import 'cloud_sync_transfer.dart';
import 'cloud_version_check.dart';

/// What the automatic version prompt should do after evaluation.
///
/// [deferred] means an unfinished focus or appointment is still running; the
/// controller keeps waiting and re-checks once that flow ends. A ready offer
/// carries the already-read local and cloud state so the modal's first frame
/// needs no second database scan.
class CloudAutomaticSyncOffer {
  CloudAutomaticSyncOffer._(this.deferred, this.local, this.cloud);

  factory CloudAutomaticSyncOffer.deferred() =>
      CloudAutomaticSyncOffer._(true, null, null);

  factory CloudAutomaticSyncOffer.ready({
    required CloudSnapshotLocalState local,
    required CloudSnapshotMetadata? cloud,
  }) => CloudAutomaticSyncOffer._(false, local, cloud);

  final bool deferred;
  final CloudSnapshotLocalState? local;
  final CloudSnapshotMetadata? cloud;
}

/// Manual sync orchestration for one signed-in account.
///
/// Owns the transfer lifecycle, the automatic version-prompt decision (including
/// waiting for an unfinished focus flow), result loading, and the announcements
/// that follow version-check or auto-upload changes. The card renders this
/// state and shows modals; it does not decide when a transfer exists.
class CloudSyncController extends ChangeNotifier {
  CloudSyncController({
    required this._repository,
    required this._versionCheck,
    required this._autoUpload,
    required this._focusRepository,
    required this._onDownloaded,
  }) {
    _versionCheck?.addListener(_versionChanged);
    _autoUpload?.addListener(_autoUploadChanged);
    _watchFocus();
    unawaited(_loadResult());
  }

  final CloudSnapshotRepository? _repository;
  CloudVersionCheck? _versionCheck;
  CloudAutoUploadCoordinator? _autoUpload;
  FocusRepository? _focusRepository;
  Future<void> Function() _onDownloaded;

  CloudSyncResult? _result;
  String? _resultError;
  int _resultRequest = 0;

  bool _deferred = false;
  bool _evaluating = false;
  int _presentedChecks = 0;

  CloudSyncTransfer? _activeTransfer;
  StreamSubscription<dynamic>? _focusSubscription;
  final List<String> _pendingMessages = <String>[];
  bool _reportedFailure = false;
  String? _reportedAutoUploadStop;
  bool _disposed = false;

  CloudSnapshotRepository? get repository => _repository;
  CloudVersionCheck? get versionCheck => _versionCheck;
  CloudAutoUploadCoordinator? get autoUpload => _autoUpload;
  FocusRepository? get focusRepository => _focusRepository;
  Future<void> Function() get onDownloaded => _onDownloaded;
  CloudSyncResult? get result => _result;
  String? get resultError => _resultError;
  CloudSyncTransfer? get activeTransfer => _activeTransfer;
  bool get hasPendingVersion => _versionCheck?.hasPendingVersion == true;
  bool get checkFailed => _versionCheck?.failed == true;

  /// True while the automatic prompt waits for an unfinished focus flow. The
  /// card uses it only to explain why nothing opened; the waiter is owned here.
  bool get waitingForFlow => _deferred;

  /// Drains user-visible announcements produced by background changes.
  ///
  /// Version-check failures and auto-upload stops are announced once per state
  /// change, so a rebuild storm cannot repeat the same snackbar.
  List<String> takeMessages() {
    if (_pendingMessages.isEmpty) return const <String>[];
    final messages = List<String>.of(_pendingMessages);
    _pendingMessages.clear();
    return messages;
  }

  Future<void> refreshResult() => _loadResult();

  Future<void> _loadResult() async {
    final request = ++_resultRequest;
    final repository = _repository;
    try {
      final result = await repository?.loadSyncResult();
      if (_disposed || _repository != repository || request != _resultRequest) {
        return;
      }
      _result = result;
      _resultError = null;
      notifyListeners();
    } catch (_) {
      if (_disposed || _repository != repository || request != _resultRequest) {
        return;
      }
      _resultError = '同步记录读取失败，请重新查看云端。';
      notifyListeners();
    }
  }

  /// Evaluates whether the pending cloud version should open a prompt now.
  ///
  /// Returns null when there is nothing to present (no pending version, a check
  /// already presented, or a check in flight). A [CloudAutomaticSyncOffer.deferred]
  /// offer sets [waitingForFlow]; the controller re-checks after the flow ends.
  Future<CloudAutomaticSyncOffer?> evaluateAutomatic() async {
    final repository = _repository;
    final check = _versionCheck;
    if (_disposed ||
        _evaluating ||
        repository == null ||
        _focusRepository == null ||
        check == null ||
        check.checking ||
        check.failed ||
        !check.hasPendingVersion ||
        check.completedChecks == _presentedChecks) {
      return null;
    }
    _evaluating = true;
    try {
      final local = await repository.captureLocalState();
      if (_disposed || check != _versionCheck || !check.hasPendingVersion) {
        return null;
      }
      _deferred = local.hasUnfinishedFlow;
      if (_deferred) return CloudAutomaticSyncOffer.deferred();
      _presentedChecks = check.completedChecks;
      // The offer already read both ends: the modal's first frame is ready.
      return CloudAutomaticSyncOffer.ready(local: local, cloud: check.metadata);
    } catch (_) {
      // Discovery must never block ordinary local use.
      return null;
    } finally {
      _evaluating = false;
    }
  }

  CloudSyncTransfer? beginTransfer({
    required bool upload,
    required CloudSnapshotLocalState local,
    CloudSnapshotMetadata? cloud,
  }) {
    final repository = _repository;
    if (_disposed || repository == null) return null;
    _clearTransfer(notify: false);
    final transfer = CloudSyncTransfer(
      repository: repository,
      upload: upload,
      local: local,
      cloud: cloud,
      onBeforeDownload: () async {
        await _autoUpload?.cancelPending();
      },
      onAfterUpload: () async {
        await _autoUpload?.cancelPending();
      },
      onSuccessHandled: () => _versionCheck?.handled(),
      onResultRefresh: _loadResult,
      onDownloaded: _onDownloaded,
      onBackgroundFinished: _backgroundFinished,
    );
    _activeTransfer = transfer;
    transfer.addListener(_transferChanged);
    notifyListeners();
    return transfer;
  }

  /// Re-points the automatic-prompt collaborators without ending a transfer.
  ///
  /// Only a new [repository] means a different sync target and replaces the
  /// controller. The version check, auto-upload coordinator, focus repository
  /// and download callback can be recreated by provider invalidation while a
  /// manual transfer is still finishing; swapping them in place keeps the
  /// transfer's completion visible instead of detaching it mid-tail.
  void updateDependencies({
    required CloudVersionCheck? versionCheck,
    required CloudAutoUploadCoordinator? autoUpload,
    required FocusRepository? focusRepository,
    required Future<void> Function() onDownloaded,
  }) {
    if (_disposed) return;
    if (!identical(_versionCheck, versionCheck)) {
      _versionCheck?.removeListener(_versionChanged);
      _versionCheck = versionCheck;
      _versionCheck?.addListener(_versionChanged);
    }
    if (!identical(_autoUpload, autoUpload)) {
      _autoUpload?.removeListener(_autoUploadChanged);
      _autoUpload = autoUpload;
      _autoUpload?.addListener(_autoUploadChanged);
      _reportedAutoUploadStop = autoUpload?.blockedReason;
    }
    if (!identical(_focusRepository, focusRepository)) {
      _focusRepository = focusRepository;
      _watchFocus();
    }
    _onDownloaded = onDownloaded;
  }

  void clearTransfer() => _clearTransfer(notify: true);

  void attachTransferModal() => _activeTransfer?.attachModal();

  void detachTransferModal() => _activeTransfer?.detachModal();

  void _transferChanged() {
    if (!_disposed) notifyListeners();
  }

  void _clearTransfer({required bool notify}) {
    final current = _activeTransfer;
    if (current == null) return;
    current.removeListener(_transferChanged);
    current.dispose();
    _activeTransfer = null;
    if (notify && !_disposed) notifyListeners();
  }

  void _backgroundFinished(String message, {required bool isFailure}) {
    if (_disposed) return;
    _clearTransfer(notify: false);
    _pendingMessages.add(message);
    notifyListeners();
  }

  void _watchFocus() {
    _focusSubscription?.cancel();
    _focusSubscription = _focusRepository?.watchSessions().listen((_) {
      if (_deferred) unawaited(_checkAfterFlow());
    });
  }

  Future<void> _checkAfterFlow() async {
    final repository = _repository;
    if (repository == null) return;
    try {
      final local = await repository.captureLocalState();
      if (_disposed ||
          _repository != repository ||
          local.hasUnfinishedFlow ||
          !_deferred) {
        return;
      }
      _deferred = false;
      await _versionCheck?.check(force: true);
    } catch (_) {
      // A failed discovery cannot interrupt a focus flow.
    }
  }

  void _versionChanged() {
    if (_disposed) return;
    if (_versionCheck?.hasPendingVersion != true) _deferred = false;
    final failed = _versionCheck?.failed == true;
    if (!failed) {
      _reportedFailure = false;
    } else if (!_reportedFailure) {
      _reportedFailure = true;
      _pendingMessages.add('云端检查失败，稍后可重试。');
    }
    notifyListeners();
    unawaited(_loadResult());
  }

  void _autoUploadChanged() {
    if (_disposed) return;
    final reason = _autoUpload?.blockedReason;
    if (reason == null) {
      _reportedAutoUploadStop = null;
    } else if (reason != _reportedAutoUploadStop) {
      _reportedAutoUploadStop = reason;
      _pendingMessages.add('自动上传已停止：$reason');
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _versionCheck?.removeListener(_versionChanged);
    _autoUpload?.removeListener(_autoUploadChanged);
    unawaited(_focusSubscription?.cancel());
    _focusSubscription = null;
    _activeTransfer?.detachAll();
    _activeTransfer = null;
    super.dispose();
  }
}
