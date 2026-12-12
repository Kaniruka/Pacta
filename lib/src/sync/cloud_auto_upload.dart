import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'cloud_auto_upload_preference.dart';
import 'cloud_auto_upload_queue.dart';
import 'cloud_auto_upload_signal.dart';
import 'cloud_snapshot_repository.dart';
import 'cloud_sync_result.dart';
import 'cloud_version_check.dart';

/// 云端有本机尚未处理的版本时停止自动覆盖的原因文案。
const String cloudAutoUploadUnhandledCloudReason =
    '云端有本机尚未处理的版本，已停止自动覆盖；请在云同步中核对后再继续。';

/// 分支自动上传的整份云上传协调器（ADR 0013 / R3）。
///
/// 职责边界：
/// - 三个通道各有独立开关；只在对应开关开启、用户仍登录且可访问、云端没有
///   未处理版本时上传；
/// - 排队只保存按通道合并的轻量待传标记；执行时才采集最新本机快照并在
///   内容与上次成功同步一致时跳过（指纹去重）；
/// - 已发出但结果未知的请求只保留请求身份与指纹；本机内容未变时用同一身份
///   重试，变化后不再冒用旧请求；
/// - 关闭开关、切换账号或恢复备份会取消旧请求；不做自动下载。
///
/// 并发约定：每次异步等待之后都比较取消代次 [_generation]；所有队列写入都带
/// 代次校验，取消之后到达的应答（含冲突/淘汰错误）不能再改写状态。
class CloudAutoUploadCoordinator extends ChangeNotifier {
  static const Duration defaultDebounceDuration = Duration(seconds: 25);

  /// 服务端据此区分自动上传与手动上传的历史槽位。
  static const String autoUploadSource = 'auto';

  CloudAutoUploadCoordinator({
    required this.userId,
    required this.repository,
    required this.preference,
    required this.queueStore,
    required this.canAccess,
    required this.isAccessible,
    this.versionCheck,
    this.now = DateTime.now,
    this.debounceDuration = defaultDebounceDuration,
    String Function()? requestIdFactory,
  }) : _requestIdFactory = requestIdFactory ?? (() => const Uuid().v4());

  final String userId;
  final CloudSnapshotRepository repository;
  final CloudAutoUploadPreference preference;
  final CloudAutoUploadQueueStore queueStore;

  /// 认证与生命周期可写检查：切换账号或停用后不得传输。
  final Future<bool> Function() canAccess;

  /// 已缓存的访问状态；离线时不会误判为可上传。
  final Future<bool> Function() isAccessible;
  final CloudVersionCheck? versionCheck;
  final DateTime Function() now;

  /// 单次用户变动后的合并去抖窗口；窗口内的连续编辑只触发一次上传。
  final Duration debounceDuration;
  final String Function() _requestIdFactory;

  Set<CloudAutoUploadScope> _enabledScopes = CloudAutoUploadScope.values
      .toSet();
  bool _loaded = false;
  bool _busy = false;
  bool _disposed = false;
  bool _rerun = false;
  int _generation = 0;
  Timer? _debounceTimer;
  CloudAutoUploadQueue _queue = CloudAutoUploadQueue.empty;
  String? _blockedReason;

  /// 惰性串行链：预先创建的 Future.value() 若在构造 Zone 里完成，
  /// 后续 then 回调会跑在 fake-async 之外。
  Future<void>? _mutationChain;

  bool get busy => _busy;
  bool get hasPendingWork => _queue.hasWork;
  DateTime? get pendingSince => _queue.pending ? _queue.requestedAt : null;
  String? get blockedReason => _blockedReason ?? _queue.blockedReason;
  Set<CloudAutoUploadScope> get enabledScopes =>
      Set.unmodifiable(_enabledScopes);

  /// 至少一个通道开启；用于卡片摘要，不代替逐通道判断。
  bool get enabled => _enabledScopes.isNotEmpty;

  bool isEnabled(CloudAutoUploadScope scope) => _enabledScopes.contains(scope);

  /// 读取本机开关与队列；可重复调用，用于界面刷新。
  Future<void> load() async {
    _enabledScopes = await preference.load(userId);
    _queue = await queueStore.load(userId);
    _blockedReason = _queue.blockedReason;
    _loaded = true;
    _notify();
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    await load();
  }

  /// 单个通道按本机用户保存；关闭即取消该通道的待传标记。
  ///
  /// 全部通道关闭时同步失效代次并取消待上传请求（含已发出的请求身份）。
  Future<void> setScopeEnabled(CloudAutoUploadScope scope, bool value) async {
    await _ensureLoaded();
    if (_disposed) return;
    final previous = _enabledScopes;
    final next = {...previous};
    value ? next.add(scope) : next.remove(scope);
    _enabledScopes = next;
    if (!value) {
      // 不等偏好落盘：在途请求的晚到应答与去抖定时器必须立刻作废。
      _cancelDebounce();
      if (next.isEmpty) {
        _generation++;
        _rerun = false;
        _blockedReason = null;
        await _mutateQueue((queue) => queue.reset());
      } else {
        await _mutateQueue((queue) => queue.withoutScope(scope));
      }
      _notify();
    }
    try {
      await preference.save(userId, scope, value);
    } catch (error) {
      _enabledScopes = previous;
      _notify();
      rethrow;
    }
    if (!value || _disposed) return;
    _notify();
    await trigger();
  }

  /// 业务变动后调用；多次调用在同一去抖窗口内只合并成一条待传意图。
  Future<void> enqueue(CloudAutoUploadScope scope) async {
    await _ensureLoaded();
    if (_disposed || !isEnabled(scope)) return;
    final generation = _generation;
    final queued = await _mutateQueue(
      (queue) =>
          isEnabled(scope) ? queue.recordIntent(scope, now().toUtc()) : queue,
      generation,
    );
    if (!queued || _disposed || !isEnabled(scope)) return;
    if (generation != _generation) return;
    if (debounceDuration <= Duration.zero) {
      await trigger();
      return;
    }
    _cancelDebounce();
    _debounceTimer = Timer(debounceDuration, () {
      _debounceTimer = null;
      if (_disposed || generation != _generation) return;
      unawaited(trigger());
    });
  }

  /// App 退到后台时的补传尝试：跳过剩余去抖等待，立刻尝试一次。
  Future<void> flushOnBackground() async {
    _cancelDebounce();
    if (_disposed) return;
    await _ensureLoaded();
    if (_disposed || _enabledScopes.isEmpty) return;
    await trigger();
  }

  /// 取消旧请求：关闭全部开关、恢复备份、手动同步或账号切换时调用。
  Future<void> cancelPending() async {
    _cancelDebounce();
    _generation++;
    _rerun = false;
    _blockedReason = null;
    await _mutateQueue((queue) => queue.reset());
    _notify();
  }

  /// 网络恢复、回到前台、登录或生命周期恢复后安全重试。
  Future<void> trigger() async {
    _cancelDebounce();
    if (_disposed) return;
    await _ensureLoaded();
    if (_disposed || _enabledScopes.isEmpty) return;
    if (_busy) {
      _rerun = true;
      return;
    }
    _busy = true;
    final generation = _generation;
    _notify();
    try {
      var passes = 0;
      do {
        _rerun = false;
        await _drain(generation);
      } while (_rerun && _active(generation) && ++passes < 8);
    } catch (_) {
      // 意外错误不打断本机使用；下次触发继续。
    } finally {
      if (!_disposed) {
        _busy = false;
        _notify();
      }
    }
  }

  Future<void> _drain(int generation) async {
    var queue = await _readQueue();
    if (!_active(generation)) return;
    if (!queue.hasWork) return;
    if (queue.blockedReason != null) return;
    if (!await _accessAllowed(generation)) return;
    if (queue.request case final attempt?) {
      if (!await _resolveAttempt(attempt, generation)) return;
      if (!_active(generation)) return;
      queue = await _readQueue();
      if (!_active(generation)) return;
    }
    if (!queue.pending) return;
    if (queue.blockedReason != null) return;
    await _uploadLatest(generation, queue.pendingSequence);
  }

  /// 先确认已发出请求的原始结果，再考虑新的待传意图。
  ///
  /// 返回 true 表示可以继续本轮的新上传；false 表示本轮停止（冲突、离线或
  /// 取消），保留待传标记等待下次触发。
  Future<bool> _resolveAttempt(
    CloudAutoUploadAttempt attempt,
    int generation,
  ) async {
    // 从未发出的请求没有服务端身份，直接按最新本机快照重新生成。
    if (!attempt.attempted) {
      return _mutateQueue((queue) => queue.clearRequest(), generation);
    }
    final CloudSnapshotLocalState state;
    try {
      state = await repository.captureLocalState();
    } catch (_) {
      return false;
    }
    if (!_active(generation)) return false;
    if (state.fingerprint != attempt.fingerprint) {
      // 本机内容已变化：旧请求的身份不能再冒充新内容重发。先丢弃身份，
      // 再按「云端是否仍停在基线」决定是继续新上传还是暂停等用户核对。
      if (!await _mutateQueue((queue) => queue.clearRequest(), generation)) {
        return false;
      }
      if (await _stopIfCloudDiverged(generation)) return false;
      // 旧请求开始时就消费了待传标记；丢弃身份后必须重新标记，否则新的
      // 本机内容不会上传。
      return _mutateQueue((queue) {
        var next = queue;
        for (final scope in _enabledScopes) {
          next = next.recordIntent(scope, now().toUtc());
        }
        return next;
      }, generation);
    }
    try {
      final saved = await repository.uploadLocal(
        expectedRevision: attempt.expectedRevision,
        expectedFingerprint: attempt.fingerprint,
        requestId: attempt.requestId,
        source: autoUploadSource,
        captured: state,
        isCancelled: () => !_active(generation),
      );
      if (!_active(generation)) return false;
      await _finish(saved, generation);
      return false;
    } on CloudUploadRequestConflict catch (error) {
      await _block(error.message, generation);
    } on CloudUploadRequestEvicted catch (error) {
      await _block(error.message, generation);
    } on CloudUploadRequestIdUnsupported catch (error) {
      await _block(error.message, generation);
    } on CloudUploadRevisionChanged {
      // 服务端台账没有该请求且云端已被推进：先核对云端再继续。
      if (!await _mutateQueue((queue) => queue.clearRequest(), generation)) {
        return false;
      }
      await _stopForUnhandledCloud(generation);
    } on CloudSnapshotSchemaOutdated {
      // 旧请求按当前版本重新生成；本机按当前版本上传本就能通过。
      return _mutateQueue((queue) => queue.clearRequest(), generation);
    } catch (_) {
      // 离线、超时或登录状态变化：保留身份，下次继续。
      return false;
    }
    return false;
  }

  Future<void> _uploadLatest(int generation, int servedThrough) async {
    final cloud = await repository.inspectCloud();
    if (!_active(generation)) return;
    final result = await repository.loadSyncResult();
    if (!_active(generation)) return;
    final cloudRevision = cloud?.revision ?? 0;
    if (_cloudDiverged(result, cloud)) {
      await _stopForUnhandledCloud(generation);
      return;
    }
    final snapshot = await repository.captureLocalState();
    if (!_active(generation)) return;
    if (result != null &&
        result.cloudRevision == cloudRevision &&
        result.localFingerprint == snapshot.fingerprint) {
      // 本机内容已经是上次成功同步的那一份，重复上传只会多出一份相同备份。
      await _mutateQueue(
        (queue) => queue.clearPending(through: servedThrough),
        generation,
      );
      return;
    }
    final attempt = CloudAutoUploadAttempt(
      requestId: _requestIdFactory(),
      fingerprint: snapshot.fingerprint,
      expectedRevision: cloudRevision,
      startedAt: now().toUtc(),
      attempted: true,
    );
    // 先落盘请求身份，再发送：响应丢失后仍能用同一身份重发。
    if (!await _mutateQueue(
      (queue) => queue.startRequest(attempt, servedThrough: servedThrough),
      generation,
    )) {
      return;
    }
    try {
      final saved = await repository.uploadLocal(
        expectedRevision: attempt.expectedRevision,
        expectedFingerprint: attempt.fingerprint,
        requestId: attempt.requestId,
        source: autoUploadSource,
        captured: snapshot,
        isCancelled: () => !_active(generation),
      );
      if (!_active(generation)) return;
      await _finish(saved, generation);
    } on CloudUploadRequestConflict catch (error) {
      await _block(error.message, generation);
    } on CloudUploadRequestEvicted catch (error) {
      await _block(error.message, generation);
    } on CloudUploadRequestIdUnsupported catch (error) {
      await _block(error.message, generation);
    } on CloudUploadRevisionChanged {
      if (!await _mutateQueue((queue) => queue.clearRequest(), generation)) {
        return;
      }
      await _stopForUnhandledCloud(generation);
    } on CloudSnapshotSchemaOutdated catch (error) {
      // 本机已按当前版本生成载荷，服务端仍要求更高的载荷版本：这是能力缺失，
      // 反复重试不会成功。停止并提示更新，保留待传标记。
      await _block(error.message, generation);
    } catch (_) {
      // 失败保留请求与意图，联网或恢复访问后重试。
    }
  }

  /// 云端版本与上次成功同步的基线不一致（含本机从未同步过任何版本）即暂停。
  bool _cloudDiverged(CloudSyncResult? result, CloudSnapshotMetadata? cloud) {
    if (cloud == null) return result != null && result.cloudRevision > 0;
    return result == null || result.cloudRevision != cloud.revision;
  }

  /// 云端偏离基线时暂停并返回 true；否则返回 false 允许继续。
  Future<bool> _stopIfCloudDiverged(int generation) async {
    final cloud = await repository.inspectCloud();
    if (!_active(generation)) return true;
    final result = await repository.loadSyncResult();
    if (!_active(generation)) return true;
    if (!_cloudDiverged(result, cloud)) return false;
    await _stopForUnhandledCloud(generation);
    return true;
  }

  Future<void> _finish(CloudSnapshotMetadata saved, int generation) async {
    if (!await _mutateQueue((queue) => queue.clearRequest(), generation)) {
      return;
    }
    _blockedReason = null;
    _notify();
    _reconcileVersionCheck(saved);
  }

  /// 只在“已发现的版本就是本次写入的版本”时清掉提示；
  /// 已知版本不同（去重返回旧 revision、另一设备已写入新版本）时强制只读
  /// 重新检查，避免吞掉更新。
  void _reconcileVersionCheck(CloudSnapshotMetadata saved) {
    final check = versionCheck;
    if (check == null) return;
    final known = check.metadata;
    if (known == null) return;
    if (_sameVersion(known, saved)) {
      check.handled();
      return;
    }
    unawaited(check.check(force: true));
  }

  bool _sameVersion(CloudSnapshotMetadata left, CloudSnapshotMetadata right) =>
      left.revision == right.revision;

  Future<void> _stopForUnhandledCloud(int generation) async {
    if (!await _block(cloudAutoUploadUnhandledCloudReason, generation)) return;
    final check = versionCheck;
    if (check != null && !check.checking) {
      unawaited(check.check(force: true));
    }
  }

  Future<bool> _block(String reason, int generation) async {
    final written = await _mutateQueue(
      (queue) => queue.block(reason),
      generation,
    );
    if (!written) return false;
    _blockedReason = reason;
    _notify();
    return true;
  }

  Future<bool> _accessAllowed(int generation) async {
    if (!_active(generation)) return false;
    try {
      if (!await canAccess()) return false;
      if (!_active(generation)) return false;
      if (!await isAccessible()) return false;
      return _active(generation);
    } catch (_) {
      return false;
    }
  }

  bool _active(int generation) => !_disposed && generation == _generation;

  Future<CloudAutoUploadQueue> _readQueue() async {
    _queue = await queueStore.load(userId);
    _blockedReason = _queue.blockedReason;
    return _queue;
  }

  /// 队列的读改写串行化；带 [generation] 时在锁内先校验取消代次，
  /// 取消之后到达的写入不会落盘，返回 false。
  Future<bool> _mutateQueue(
    CloudAutoUploadQueue Function(CloudAutoUploadQueue) transform, [
    int? generation,
  ]) {
    Future<bool> mutate() async {
      if (generation != null && !_active(generation)) return false;
      final current = await queueStore.load(userId);
      final next = transform(current);
      if (generation != null && !_active(generation)) return false;
      await queueStore.save(userId, next);
      _queue = next;
      _blockedReason = next.blockedReason;
      return true;
    }

    final previous = _mutationChain;
    final run = previous == null ? mutate() : previous.then((_) => mutate());
    _mutationChain = run.then((_) {}, onError: (Object _) {});
    return run;
  }

  void _cancelDebounce() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelDebounce();
    _generation++;
    super.dispose();
  }
}
