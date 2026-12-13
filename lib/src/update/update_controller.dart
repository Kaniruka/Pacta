import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'app_version.dart';
import 'bundled_changelog.dart';
import 'compatibility_policy.dart';
import 'forced_update_gate.dart';
import 'release_catalog.dart';
import 'release_manifest.dart';
import 'update_download_service.dart';
import 'update_http_client.dart';
import 'update_installer.dart';
import 'update_integrity.dart';
import 'update_mirror.dart';
import 'update_preferences.dart';

/// 一次版本检查在界面上的状态。
enum UpdateCheckPhase { idle, checking, upToDate, updateAvailable, failed }

/// 下载与安装交接的状态。
enum UpdateDownloadPhase {
  idle,
  downloading,
  verifying,
  ready,
  installing,
  failed,
}

/// 自更新功能的唯一编排入口：检查、提示节奏、下载、安装与强制门。
///
/// 页面只读这里的状态并调用动作；网络、磁盘、镜像与平台差异全部收在注入的
/// 边界后面，因此 widget 测试用内存替身就能走完整条状态机。
class UpdateController extends ChangeNotifier {
  UpdateController({
    required String currentVersion,
    required this.platformKey,
    required this.localSnapshotSchemaVersion,
    this.client,
    this.policySource,
    this.preferences = const UpdatePreferences(),
    this._notifier = const NoopUpdateNotifier(),
    this._installer = const UnsupportedUpdateInstaller(),
    this._downloader,
    this._now = DateTime.now,
    this._automaticInterval = const Duration(hours: 6),
    this._bundled = BundledChangelog.current,
    Uri? releasePageUri,
  }) : _releasePageUri =
           releasePageUri ??
           Uri.parse('https://github.com/Kaniruka/Pacta/releases'),
       _gate = ForcedUpdateGate(),
       _current = AppVersion.parseOrDefault(currentVersion);

  final AppVersion _current;
  final String platformKey;
  final int localSnapshotSchemaVersion;
  final GitHubReleaseClient? client;
  final CompatibilityPolicySource? policySource;
  final UpdatePreferences preferences;
  final IUpdateNotifier _notifier;
  final IUpdateInstaller _installer;
  final UpdateDownloadService? _downloader;
  final DateTime Function() _now;
  final Duration _automaticInterval;
  final BundledChangelog _bundled;
  final Uri _releasePageUri;
  final ForcedUpdateGate _gate;

  UpdateCheckPhase _checkPhase = UpdateCheckPhase.idle;
  UpdateDownloadPhase _downloadPhase = UpdateDownloadPhase.idle;
  UpdateCandidate? _candidate;
  ReleaseManifest? _manifest;
  ReleaseCatalog? _catalog;
  String? _checkError;
  DateTime? _lastAutomaticCheck;
  String? _snoozedVersion;

  CompatibilityPolicy? _cloudPolicy;
  CompatibilityPolicy? _manifestPolicy;
  String? _cachedChangelog;
  UpdateMirror? _activeMirror;

  UpdateDownloadOutcome? _downloadOutcome;
  int _received = 0;
  int? _total;
  DateTime? _lastNotificationAt;
  bool _disposed = false;
  bool _cancelRequested = false;

  bool _whatsNewVisible = false;
  bool _coldStartEvaluated = false;

  AppVersion get current => _current;
  ForcedUpdateGate get gate => _gate;
  UpdateCheckPhase get checkPhase => _checkPhase;
  UpdateDownloadPhase get downloadPhase => _downloadPhase;
  UpdateCandidate? get candidate => _candidate;
  ReleaseCatalog? get catalog => _catalog;
  ReleaseManifest? get manifest => _manifest;
  bool get updateAvailable => _candidate != null;
  String? get checkError => _checkError;
  String get currentLabel => _current.full;

  /// 强制更新已生效：同步与业务写入冻结，必须升级。
  bool get isForcedLocked => _gate.isLocked;

  /// 收到强制信号但当前专注/预约还在进行：只冻结同步，不打断会话。
  bool get isForcedDeferred => _gate.isDeferred;

  bool get allowsCloudSync => _gate.allowsCloudSync;
  bool get allowsBusinessWrites => _gate.allowsBusinessWrites;
  CompatibilityStatus get compatibility => _gate.status;

  /// 是否具备可用联网更新能力（测试宿主可传 null client）。
  bool get canCheck => client != null;

  bool get canDownload =>
      _downloader != null && (_candidate?.canInstall ?? false);

  bool get downloading =>
      _downloadPhase == UpdateDownloadPhase.downloading ||
      _downloadPhase == UpdateDownloadPhase.verifying;

  bool get readyToInstall => _downloadPhase == UpdateDownloadPhase.ready;

  double? get downloadFraction {
    final total = _total;
    if (total == null || total <= 0) return null;
    return (_received / total).clamp(0.0, 1.0);
  }

  String? get downloadError => _downloadPhase == UpdateDownloadPhase.failed
      ? _downloadOutcome?.error
      : null;

  // ---------------------------------------------------------------------------
  // 检查与提示节奏

  /// 检查更新；[manual] 为用户主动点击，忽略自动节流。
  Future<void> check({bool manual = false}) async {
    final client = this.client;
    if (_disposed ||
        client == null ||
        _checkPhase == UpdateCheckPhase.checking) {
      return;
    }
    final last = _lastAutomaticCheck;
    if (!manual &&
        last != null &&
        _now().difference(last) < _automaticInterval) {
      return;
    }
    _lastAutomaticCheck = _now();
    _checkPhase = UpdateCheckPhase.checking;
    _checkError = null;
    notifyListeners();

    final cached = CachedReleaseCatalog(
      etag: await preferences.readEtag(),
      json: await preferences.readCachedCatalog(),
    );
    CatalogFetchResult? fetched;
    try {
      fetched = await client.fetchCatalog(etag: cached.etag);
    } catch (_) {
      fetched = null;
    }
    if (_disposed) return;

    Object? catalogJson;
    if (fetched != null && !fetched.notModified) {
      catalogJson = fetched.json;
      await preferences.saveCatalog(etag: fetched.etag, json: fetched.json!);
    } else {
      // 304 或网络失败：回退本地缓存；没有任何缓存才算检查失败。
      catalogJson = cached.json;
    }
    if (catalogJson == null) {
      _checkPhase = UpdateCheckPhase.failed;
      _checkError = '暂时无法检查更新，请稍后再试。';
      notifyListeners();
      return;
    }
    final catalog = ReleaseCatalog.fromJson(catalogJson);
    _catalog = catalog;
    _candidate = catalog.updateFor(_current);
    _checkPhase = _candidate == null
        ? UpdateCheckPhase.upToDate
        : UpdateCheckPhase.updateAvailable;

    // 清单兜底：无论是否发现新版都尝试拿到最新清单的兼容性要求。
    unawaited(_refreshManifestPolicy(catalog));
    notifyListeners();
  }

  /// 读取最新 Release 的清单并合并强制门。
  Future<void> _refreshManifestPolicy(ReleaseCatalog catalog) async {
    final client = this.client;
    final visible = catalog.visible;
    if (client == null || visible.isEmpty) return;
    final release = visible.first;
    final manifestUrl = release.manifestUrl;
    if (manifestUrl == null) return;
    final mirror = await preferences.readMirror();
    final text = await client.fetchManifestText(
      Uri.parse(manifestUrl),
      primary: mirror,
      fallbacks: _fallbackMirrors(mirror),
    );
    if (_disposed || text == null) return;
    final manifest = _decodeManifest(text);
    if (manifest == null) return;
    _manifest = manifest;
    _cachedChangelog = manifest.changelog ?? _cachedChangelog;
    await const UpdateManifestCache().write(raw: text);
    _manifestPolicy = CompatibilityPolicy.fromManifest(manifest);
    _recomputeCompatibility();
  }

  /// 冷启动先恢复上次收到的清单：离线重启仍保留已经生效的强制门，
  /// 而不是等到下一次成功联网才重新发现。
  Future<void> _loadCachedManifest() async {
    final cached = await const UpdateManifestCache().read();
    if (_disposed || cached == null) return;
    _manifest = cached;
    _cachedChangelog ??= cached.changelog;
    _manifestPolicy = CompatibilityPolicy.fromManifest(cached);
    _recomputeCompatibility();
  }

  /// 从云端读取兼容性策略；登录、冷启与同步前调用。
  Future<void> refreshCloudPolicy() async {
    final source = policySource;
    if (source == null) return;
    CompatibilityPolicy? policy;
    try {
      policy = await source.fetch();
    } catch (_) {
      policy = null;
    }
    if (_disposed) return;
    _cloudPolicy = policy;
    _recomputeCompatibility();
  }

  /// 外部（例如登录响应）已经拿到策略时的直接入口。
  void applyCloudPolicy(CompatibilityPolicy? policy) {
    _cloudPolicy = policy;
    _recomputeCompatibility();
  }

  void setFocusActive(bool active) {
    if (_gate.applyFocusActive(active)) notifyListeners();
  }

  void _recomputeCompatibility() {
    final evaluator = CompatibilityEvaluator(
      currentVersion: _current,
      localSnapshotSchemaVersion: localSnapshotSchemaVersion,
    );
    final status = evaluator.evaluateDual(
      cloud: _cloudPolicy,
      manifest: _manifestPolicy,
    );
    if (_gate.applyCompatibility(status)) notifyListeners();
  }

  /// 冷启动一次：评估「本次更新内容」并触发自动检查。
  Future<void> onColdStart() async {
    if (_coldStartEvaluated) return;
    _coldStartEvaluated = true;
    await _loadCachedManifest();
    await evaluateWhatsNew();
    unawaited(refreshCloudPolicy());
    unawaited(check());
  }

  /// 升级后首次冷启：本机版本高于上次已阅版本时弹一次「本次更新内容」。
  Future<void> evaluateWhatsNew() async {
    final lastSeen = await preferences.readLastSeenVersion();
    if (_disposed) return;
    if (lastSeen == null) {
      // 首次安装不弹：没有「上次版本」就没有更新可言，只记录当前版本。
      await preferences.writeLastSeenVersion(_current.full);
      return;
    }
    final parsed = AppVersion.tryParse(lastSeen);
    if (parsed == null) {
      await preferences.writeLastSeenVersion(_current.full);
      return;
    }
    if (_current.isNewerBuildThan(parsed)) {
      _whatsNewVisible = true;
      notifyListeners();
    }
  }

  bool get whatsNewVisible => _whatsNewVisible;

  Future<void> dismissWhatsNew() async {
    _whatsNewVisible = false;
    await preferences.writeLastSeenVersion(_current.full);
    if (!_disposed) notifyListeners();
  }

  /// 非强制更新的升级前提示是否该出现。
  Future<bool> shouldPromptPreUpdate() async {
    final candidate = _candidate;
    if (candidate == null || _gate.isLocked || _gate.isDeferred) return false;
    if (_snoozedVersion == candidate.latest.full) return false;
    final ignored = await preferences.readIgnoredVersion();
    return ignored != candidate.latest.full;
  }

  /// 「稍后」：本次使用期间不再重复，下次冷启或手动检查时再提。
  void snoozePreUpdate() {
    final candidate = _candidate;
    if (candidate == null) return;
    _snoozedVersion = candidate.latest.full;
    notifyListeners();
  }

  /// 「忽略此版本」：同一版本不再提示；更高版本出现时恢复提示。
  Future<void> ignorePreUpdate() async {
    final candidate = _candidate;
    if (candidate == null) return;
    await preferences.writeIgnoredVersion(candidate.latest.full);
    _snoozedVersion = candidate.latest.full;
    if (!_disposed) notifyListeners();
  }

  /// 升级前更新说明正文：优先候选 Release 在线正文，其次缓存清单，最后随包内置。
  String get changelogText {
    final online = _candidate?.release.changelog.trim();
    if (online != null && online.isNotEmpty) return online;
    final cached = _cachedChangelog?.trim();
    if (cached != null && cached.isNotEmpty) return cached;
    return _bundled.plainText;
  }

  /// 当前已安装版本的更新说明正文：优先当前版本对应 Tag 的 GitHub Release
  /// 正文，其次匹配当前版本的缓存清单，离线或未命中回退随包内置。
  String get currentChangelogText {
    final currentRelease = _catalog?.releaseFor(_current)?.changelog.trim();
    if (currentRelease != null && currentRelease.isNotEmpty) {
      return currentRelease;
    }
    final manifest = _manifest;
    if (manifest != null &&
        manifest.version.major == _current.major &&
        manifest.version.minor == _current.minor &&
        manifest.version.patch == _current.patch) {
      final cached = manifest.changelog?.trim();
      if (cached != null && cached.isNotEmpty) return cached;
    }
    return _bundled.plainText;
  }

  /// 更新日志是否来自在线正文（否则是离线回退内容）。
  bool get changelogFromNetwork {
    final online = _candidate?.release.changelog.trim();
    return online != null && online.isNotEmpty;
  }

  /// 当前版本更新日志是否来自在线 Release 正文。
  bool get currentChangelogFromNetwork {
    final currentRelease = _catalog?.releaseFor(_current)?.changelog.trim();
    return currentRelease != null && currentRelease.isNotEmpty;
  }

  String get changelogTitle {
    final version = _candidate?.versionLabel;
    return version == null ? '更新日志' : '更新日志 $version';
  }

  String get currentChangelogTitle => '更新日志 ${_current.short}';

  /// 当前下载源；设置面板读取。
  Future<UpdateMirror> readMirror() => preferences.readMirror();

  /// 保存下载源；立即生效于下一次下载。
  Future<void> saveMirror(UpdateMirror mirror) async {
    await preferences.writeMirror(mirror);
    if (!_disposed) notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 下载与安装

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
    notifyListeners();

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
    notifyListeners();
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
        notifyListeners();
        return;
      }
      _failDownload(outcome.error ?? '下载失败，请稍后再试。');
      await _notifier.showFailure(title: '下载未完成', body: '请稍后重试。');
      return;
    }
    _downloadPhase = UpdateDownloadPhase.ready;
    _received = _total ?? _received;
    notifyListeners();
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
    notifyListeners();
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
    notifyListeners();
  }

  void cancelDownload() {
    if (!downloading) return;
    _cancelRequested = true;
    _downloadPhase = UpdateDownloadPhase.idle;
    _received = 0;
    _total = null;
    notifyListeners();
  }

  /// 安装已下载并校验的安装包；平台拒绝时回退到 Release 页面/下载目录。
  Future<bool> installDownloaded() async {
    final downloader = _downloader;
    final outcome = _downloadOutcome;
    if (downloader == null || outcome == null || !outcome.success) return false;
    _downloadPhase = UpdateDownloadPhase.installing;
    notifyListeners();
    final installed = await downloader.install(outcome);
    if (_disposed) return installed;
    if (!installed) {
      _downloadPhase = UpdateDownloadPhase.ready;
      notifyListeners();
      final mode = await _installer.detectInstallMode();
      if (mode == UpdateInstallMode.portable) {
        final openedFolder = await _installer.openDownloadFolder();
        if (openedFolder) return false;
      }
      await openReleasePage();
      return false;
    }
    _downloadPhase = UpdateDownloadPhase.ready;
    notifyListeners();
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

  List<UpdateMirror> _fallbackMirrors(UpdateMirror primary) {
    // 主源失败时依次尝试直连与内置镜像（主源已在内置列表里时跳过它）。
    final mirrors = <UpdateMirror>[
      UpdateMirror.direct,
      ...UpdateMirror.builtin,
    ];
    return mirrors.where((m) => m != primary).toList(growable: false);
  }

  ReleaseManifest? _decodeManifest(String text) {
    try {
      final decoded = const JsonDecoder().convert(text);
      if (decoded is Map<String, dynamic>) {
        return ReleaseManifest.fromJson(decoded);
      }
      if (decoded is Map) {
        return ReleaseManifest.fromJson(
          decoded.map((key, value) => MapEntry(key.toString(), value)),
        );
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
