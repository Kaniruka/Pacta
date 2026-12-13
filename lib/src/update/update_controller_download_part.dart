part of 'update_controller.dart';

/// [UpdateController] 的下载、校验与安装交接流程。
extension UpdateControllerDownload on UpdateController {
  Future<void> startDownload() async {
    final candidate = _candidate;
    final downloader = _downloader;
    final client = this.client;
    if (candidate == null ||
        downloader == null ||
        client == null ||
        downloading) {
      return;
    }
    final manifestUrl = candidate.manifestUrl;
    if (manifestUrl == null) {
      _failDownload('这一版没有提供安装包信息，请前往下载页面手动更新。');
      return;
    }
    _downloadPhase = UpdateDownloadPhase.downloading;
    _downloadOutcome = null;
    _received = 0;
    _total = null;
    _cancelRequested = false;
    _notify();

    final mirror = await preferences.readMirror();
    _activeMirror = mirror;
    final fallbacks = _fallbackMirrors(mirror);
    final text = await client.fetchManifestText(
      Uri.parse(manifestUrl),
      primary: mirror,
      fallbacks: fallbacks,
    );
    if (_disposed) return;
    final manifest = text == null ? null : _decodeManifest(text);
    if (manifest == null) {
      _failDownload('下载信息读取失败，请检查网络后重试，或前往下载页面手动更新。');
      return;
    }
    // 清单版本不得低于已发现的版本：缓存或镜像滞后时宁可让用户重试，
    // 也不能把旧安装包当成新版本装上去。
    if (manifest.version < candidate.latest) {
      _failDownload('这一版的安装信息还不完整，请稍后重试，或前往下载页面手动更新。');
      return;
    }
    _manifest = manifest;
    if (text != null) {
      await const UpdateManifestCache().write(raw: text);
    }
    final asset = manifest.assetFor(platformKey);
    if (asset == null) {
      _failDownload('这一版没有适合本设备的安装包，请前往下载页面查看。');
      return;
    }

    _downloadPhase = UpdateDownloadPhase.downloading;
    _notify();
    unawaited(
      _notifier.showProgress(
        title: '正在下载 Pacta ${candidate.versionLabel}',
        body: '正在通过 ${mirror.label} 下载，可以继续使用 Pacta。',
        fraction: null,
        payload: 'update-ready',
      ),
    );

    final outcome = await downloader.download(
      asset,
      primary: mirror,
      fallbacks: fallbacks,
      onProgress: _onProgress,
      isCancelled: () => _disposed || _cancelRequested,
    );
    if (_disposed) return;
    _downloadOutcome = outcome;
    if (!outcome.success) {
      if (_cancelRequested) {
        // 用户主动取消：回到可重新下载的未开始状态，不报错。
        _downloadPhase = UpdateDownloadPhase.idle;
        _cancelRequested = false;
        unawaited(_notifier.clear());
        _notify();
        return;
      }
      _failDownload(outcome.error ?? '下载失败，请稍后再试。');
      await _notifier.showFailure(title: '下载未完成', body: '请稍后重试。');
      return;
    }
    _downloadPhase = UpdateDownloadPhase.ready;
    _received = _total ?? _received;
    _notify();
    unawaited(
      _notifier.showReadyToInstall(
        title: '下载完成，点击安装 Pacta ${candidate.versionLabel}',
        body: '安装包已通过核对，可以安装了。',
        payload: 'update-ready',
        installPath: outcome.file?.path,
        sha256: outcome.sha256,
      ),
    );
  }

  /// 用户从完成通知点回应用时，安装通知携带的已校验安装包。
  Future<bool> consumePendingInstall() async {
    final pending = await _installer.takePendingInstall();
    if (_disposed || pending == null) return false;
    final file = File(pending.path);
    if (!await file.exists()) return false;
    final check = await const UpdateIntegrityVerifier().verifyStream(
      file.openRead(),
      pending.sha256,
    );
    if (_disposed || !check.isAcceptable) return false;
    return _installer.installVerified(
      file: file,
      expectedSha256: pending.sha256,
    );
  }

  void _onProgress(int received, int? total) {
    _received = received;
    if (total != null && total > 0) _total = total;
    _notify();
    final last = _lastNotificationAt;
    final now = _now();
    if (last == null || now.difference(last) >= const Duration(seconds: 1)) {
      _lastNotificationAt = now;
      final sourceLabel = _activeMirror?.label;
      final sourceSuffix = sourceLabel == null ? '' : '（$sourceLabel）';
      unawaited(
        _notifier.showProgress(
          title: '正在下载 Pacta ${_candidate?.versionLabel ?? ''}',
          body: downloadFraction == null
              ? '下载中…$sourceSuffix'
              : '已下载 ${(downloadFraction! * 100).round()}%$sourceSuffix',
          fraction: downloadFraction,
          payload: 'update-ready',
        ),
      );
    }
  }

  void _failDownload(String message) {
    _downloadPhase = UpdateDownloadPhase.failed;
    _downloadOutcome = UpdateDownloadOutcome.failed(message);
    _notify();
  }

  void cancelDownload() {
    if (!downloading) return;
    _cancelRequested = true;
    _downloadPhase = UpdateDownloadPhase.idle;
    _received = 0;
    _total = null;
    _notify();
  }

  /// 安装已下载并校验的安装包；平台拒绝时回退到下载页面/下载目录。
  Future<bool> installDownloaded() async {
    final downloader = _downloader;
    final outcome = _downloadOutcome;
    if (downloader == null || outcome == null || !outcome.success) return false;
    _downloadPhase = UpdateDownloadPhase.installing;
    _notify();
    final installed = await downloader.install(outcome);
    if (_disposed) return installed;
    if (!installed) {
      _downloadPhase = UpdateDownloadPhase.ready;
      _notify();
      final mode = await _installer.detectInstallMode();
      if (mode == UpdateInstallMode.portable) {
        final openedFolder = await _installer.openDownloadFolder();
        if (openedFolder) return false;
      }
      await openReleasePage();
      return false;
    }
    _downloadPhase = UpdateDownloadPhase.ready;
    _notify();
    return true;
  }

  Future<bool> openReleasePage() async {
    final url = _candidate?.release.htmlUrl;
    final target = url == null
        ? _releasePageUri
        : Uri.tryParse(url) ?? _releasePageUri;
    try {
      return await _installer.openReleasePage(target);
    } catch (_) {
      return false;
    }
  }

  /// 便携运行的安全回退：打开安装包所在的下载文件夹。
  Future<bool> openDownloadFolder() async {
    try {
      return await _installer.openDownloadFolder();
    } catch (_) {
      return false;
    }
  }
}
