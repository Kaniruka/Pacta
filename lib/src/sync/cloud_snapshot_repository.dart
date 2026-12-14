import 'dart:async';

import 'package:drift/drift.dart' as drift;
import 'package:uuid/uuid.dart';

import '../tasks/task_database.dart';
import 'cloud_recovery_point.dart';
import 'cloud_snapshot_device_metadata.dart';
import 'cloud_snapshot_history.dart';
import 'cloud_snapshot_local_state.dart';
import 'cloud_snapshot_local_store.dart';
import 'cloud_snapshot_payload_codec.dart';
import 'cloud_snapshot_remote.dart';
import 'cloud_snapshot_transfer_types.dart';
import 'cloud_sync_result.dart';

export 'cloud_snapshot_fallback_remotes.dart';
export 'cloud_snapshot_local_state.dart';
export 'cloud_snapshot_payload_codec.dart' show cloudSnapshotSchemaVersion;
export 'cloud_snapshot_remote.dart';
export 'cloud_snapshot_transfer_types.dart';
export 'supabase_cloud_snapshot_remote.dart';

class CloudSnapshotRepository {
  late final CloudSnapshotPayloadCodec _codec = CloudSnapshotPayloadCodec(
    database: database,
    userId: userId,
  );
  late final CloudSnapshotLocalStore _store = CloudSnapshotLocalStore(
    database: database,
    userId: userId,
    codec: _codec,
    deviceId: deviceId,
    deviceIdLoader: deviceIdLoader,
    onRestoreStage: onRestoreStage,
    now: now,
  );

  CloudSnapshotRepository({
    required this.database,
    required this.remote,
    required this.userId,
    this.deviceId,
    required this.deviceName,
    String? deviceManufacturer,
    String? deviceModel,
    this.syncResultStore = const CloudSyncResultStore(),
    CloudRecoveryPointStore? recoveryPointStore,
    this.onRestoreStage,
    this.deviceIdLoader,
    this.now = DateTime.now,
  }) : deviceManufacturer = normalizeDeviceMetadata(deviceManufacturer),
       deviceModel = normalizeDeviceMetadata(deviceModel),
       recoveryPointStore =
           recoveryPointStore ?? DriftCloudRecoveryPointStore(database) {
    if (userId.isEmpty ||
        (deviceId != null && deviceId!.isEmpty) ||
        deviceName.trim().isEmpty) {
      throw ArgumentError('User and device identity must be present.');
    }
  }

  final PactaDatabase database;
  final CloudSnapshotRemote remote;
  final String userId;
  final String? deviceId;
  final String deviceName;
  final String? deviceManufacturer;
  final String? deviceModel;
  final CloudSyncResultStore syncResultStore;
  final CloudRecoveryPointStore recoveryPointStore;

  /// 恢复替换事务内的边界观察者；组合层或测试可在此检查账号是否已切换。
  final Future<void> Function(CloudRestoreStage stage)? onRestoreStage;

  /// 设备标识来源。默认读取本机设备表；组合层或测试可注入，从而在“读取设备
  /// 标识”这一步控制完成时机（这一步也是上传前的异步准备之一）。
  final Future<String> Function()? deviceIdLoader;

  final DateTime Function() now;

  static const Duration defaultNetworkTimeout = Duration(seconds: 30);

  /// 上传要等整份 v6 载荷校验并落档；服务端该 RPC 放行 60 秒语句超时，
  /// 客户端必须比它等得更久，否则在 11 MB 级快照上先本地超时、看不到服务端
  /// 的真实结果。
  static const Duration defaultUploadTimeout = Duration(seconds: 90);

  Future<CloudSyncResult?> loadSyncResult() => syncResultStore.load(userId);

  /// 本地数据指纹与指定云端版本上一次成功同步的基线完全一致时返回 true。
  Future<bool> isSyncedWithCloud({
    required CloudSnapshotLocalState local,
    required CloudSnapshotMetadata? cloud,
  }) async {
    if (cloud == null) return false;
    final result = await loadSyncResult();
    if (result == null) return false;
    return result.cloudRevision == cloud.revision &&
        result.localFingerprint != null &&
        result.localFingerprint == local.fingerprint;
  }

  /// 基线写入串行化：恢复、手动同步与自动上传的应答彼此有序；取消后的
  /// 晚到应答即使在恢复之后到达，也不会覆盖恢复写入的基线。
  ///
  /// 用惰性链而不是预先创建的 Future.value()：它可能在本组件构造的 Zone 里
  /// 完成，之后的 then 回调就跑在测试的 fake-async 之外。
  Future<void>? _baselineChain;

  Future<T> _serializeBaseline<T>(Future<T> Function() action) {
    final previous = _baselineChain;
    final run = previous == null ? action() : previous.then((_) => action());
    _baselineChain = run.then((_) {}, onError: (Object _) {});
    return run;
  }

  Future<void> _commitSyncResult(
    CloudSnapshotMetadata cloud,
    String fingerprint,
  ) => _serializeBaseline(() => _writeSyncResult(cloud, fingerprint));

  /// 清除基线同样串行化，避免与在途应答交错。
  Future<void> _clearSyncResult() =>
      _serializeBaseline(() => syncResultStore.clear(userId));

  Future<void> _saveSyncResult(
    CloudSnapshotMetadata cloud,
    String fingerprint,
  ) => _commitSyncResult(cloud, fingerprint);

  Future<void> _writeSyncResult(
    CloudSnapshotMetadata cloud,
    String fingerprint,
  ) async {
    final result = CloudSyncResult(
      succeededAt: now().toUtc(),
      localFingerprint: fingerprint,
      cloudRevision: cloud.revision,
    );
    try {
      await syncResultStore.save(userId, result);
    } catch (error) {
      throw CloudSyncResultPersistenceException(result: result, cause: error);
    }
  }

  Future<CloudSnapshotMetadata?> inspectCloud() =>
      remote.inspect(userId: userId);

  Future<CloudSnapshotLocalState> captureLocalState() =>
      _store.captureLocalState();

  /// 轻量预检：只查未结束的预约与专注，不生成整库快照。
  Future<bool> hasUnfinishedFlow() => _store.hasUnfinishedFlow();

  /// [requestId] 让同一次上传请求可以安全重试：服务端对同一用户同一
  /// requestId 只写入一份历史备份。未提供时至多上传一次，不重试。
  ///
  /// [captured] 是发起该请求时捕获并持久化的快照。响应丢失后重试必须重发
  /// 完全相同的载荷，否则服务端会把它当作“同一请求换了内容”（PT422）。
  /// 传入快照仍要满足 [expectedFingerprint]，不跳过任何校验。
  Future<CloudSnapshotMetadata> uploadLocal({
    required int expectedRevision,
    required String expectedFingerprint,
    String? requestId,
    String? source,
    CloudSnapshotLocalState? captured,
    bool Function()? isCancelled,
    CloudSyncCancellationToken? cancellationToken,
    void Function(CloudSyncTransferProgress progress)? onProgress,
    Duration networkTimeout = defaultUploadTimeout,
  }) async {
    bool cancelled() =>
        (isCancelled?.call() ?? false) ||
        (cancellationToken?.isCancelled ?? false);

    void report(double fraction, String stageLabel, {bool cancellable = true}) {
      onProgress?.call(
        CloudSyncTransferProgress(
          fraction: fraction,
          stageLabel: stageLabel,
          cancellable: cancellable,
        ),
      );
    }

    _throwIfUploadCancelled(cancelled);
    report(0.15, '正在准备本机快照…');
    final state = captured ?? await captureLocalState();
    _throwIfUploadCancelled(cancelled);
    if (state.fingerprint != expectedFingerprint) {
      throw StateError('本机数据在确认期间发生变化，请重新检查后再同步。');
    }
    // 设备标识读取本身也要等一次异步；取消（关闭开关、切换账号、恢复备份）
    // 可能正好发生在这段等待里。发送前必须再查一次，否则会带着取消前的
    // 旧快照继续覆盖云端。
    final deviceId = await _store.resolveDeviceId();
    _throwIfUploadCancelled(cancelled);
    report(0.50, '正在上传到云端…');
    final cloud = await _runWithTimeoutAndCancel(
      () => remote.upload(
        userId: userId,
        expectedRevision: expectedRevision,
        payload: state.payload,
        deviceId: deviceId,
        deviceName: deviceName,
        dataUpdatedAt: state.dataUpdatedAt,
        rowCount: state.rowCount,
        deviceManufacturer: deviceManufacturer,
        deviceModel: deviceModel,
        requestId: requestId,
        source: source,
      ),
      timeout: networkTimeout,
      timeoutMessage: '上传超时，请检查网络后重试。',
      token: cancellationToken,
      isCancelled: cancelled,
      onCancelError: () => const CloudUploadCancelled(),
    );
    // 取消（恢复、关闭开关、切换账号）之后到达的应答不得写基线：
    // 否则恢复后的“已处理版本”会被改回这次上传的 revision。
    report(0.85, '正在保存同步记录…', cancellable: false);
    await _commitSyncResultGuarded(cloud, state.fingerprint, cancelled);
    report(1.0, '上传完成', cancellable: false);
    return cloud;
  }

  Future<void> _commitSyncResultGuarded(
    CloudSnapshotMetadata cloud,
    String fingerprint,
    bool Function()? isCancelled,
  ) => _serializeBaseline(() async {
    if (isCancelled?.call() == true) return;
    await _writeSyncResult(cloud, fingerprint);
  });

  /// 载荷的变更指纹，与 [CloudSnapshotLocalState.fingerprint] 同口径。
  /// 用于校验持久化请求中的冻结载荷没有与指纹脱节。
  String fingerprintOfPayload(Map<String, dynamic> payload) =>
      _codec.fingerprint(payload);

  Future<void> downloadCloud({
    required int expectedRevision,
    required String expectedFingerprint,
    bool Function()? isCancelled,
    CloudSyncCancellationToken? cancellationToken,
    void Function(CloudSyncTransferProgress progress)? onProgress,
    Duration networkTimeout = defaultNetworkTimeout,
  }) async {
    bool cancelled() =>
        (isCancelled?.call() ?? false) ||
        (cancellationToken?.isCancelled ?? false);

    void report(double fraction, String stageLabel, {bool cancellable = true}) {
      onProgress?.call(
        CloudSyncTransferProgress(
          fraction: fraction,
          stageLabel: stageLabel,
          cancellable: cancellable,
        ),
      );
    }

    _throwIfCancelled(cancelled);
    report(0.15, '正在校验本机状态…');
    final localBefore = await captureLocalState();
    _throwIfCancelled(cancelled);
    if (localBefore.hasUnfinishedFlow) {
      throw StateError('预约或专注尚未结束，暂不能覆盖本机数据。');
    }
    if (localBefore.fingerprint != expectedFingerprint) {
      throw StateError('本机数据在确认期间发生变化，请重新检查后再同步。');
    }
    report(0.45, '正在下载云端快照…');
    final cloud = await _runWithTimeoutAndCancel(
      () => remote.download(userId: userId),
      timeout: networkTimeout,
      timeoutMessage: '下载超时，请检查网络后重试。',
      token: cancellationToken,
      isCancelled: cancelled,
      onCancelError: () => const CloudRestoreCancelled(),
    );
    _throwIfCancelled(cancelled);
    if (cloud.revision != expectedRevision) {
      throw StateError('云端快照已变化，请重新检查后再同步。');
    }
    final payload = cloud.payload;
    if (payload == null) throw StateError('Cloud snapshot has no payload.');
    report(0.65, '正在校验快照数据…');
    final validatedRows = await _codec.validatePayload(payload);
    _throwIfCancelled(cancelled);
    final latestCloud = await _runWithTimeoutAndCancel(
      () => remote.inspect(userId: userId),
      timeout: networkTimeout,
      timeoutMessage: '下载校验超时，请检查网络后重试。',
      token: cancellationToken,
      isCancelled: cancelled,
      onCancelError: () => const CloudRestoreCancelled(),
    );
    _throwIfCancelled(cancelled);
    if (latestCloud?.revision != expectedRevision) {
      throw StateError('云端快照已变化，请重新检查后再同步。');
    }

    report(0.85, '正在写入本机数据库…', cancellable: false);
    final restoredFingerprint = await _store.replaceLocalTables(
      validatedRows: validatedRows,
      expectedFingerprint: expectedFingerprint,
    );
    await _saveSyncResult(cloud, restoredFingerprint);
    report(1.0, '下载完成', cancellable: false);
  }

  Future<T> _runWithTimeoutAndCancel<T>(
    Future<T> Function() action, {
    required Duration timeout,
    required String timeoutMessage,
    required CloudSyncCancellationToken? token,
    required bool Function() isCancelled,
    required Object Function() onCancelError,
  }) {
    if (isCancelled()) return Future<T>.error(onCancelError());
    final completer = Completer<T>();
    Timer? timer;
    void Function()? cancelListener;

    void cleanup() {
      timer?.cancel();
      timer = null;
      if (cancelListener != null) {
        token?.removeListener(cancelListener);
      }
    }

    void failOnce(Object error, [StackTrace? stackTrace]) {
      if (completer.isCompleted) return;
      cleanup();
      completer.completeError(error, stackTrace);
    }

    if (token != null) {
      cancelListener = () => failOnce(onCancelError());
      token.addListener(cancelListener);
      if (completer.isCompleted) return completer.future;
    }

    if (timeout > Duration.zero) {
      timer = Timer(timeout, () {
        failOnce(TimeoutException(timeoutMessage, timeout));
      });
    }

    final future = Future<T>.sync(action);
    future.then(
      (value) {
        if (completer.isCompleted) return;
        cleanup();
        if (isCancelled()) {
          completer.completeError(onCancelError());
          return;
        }
        completer.complete(value);
      },
      onError: (Object error, StackTrace stackTrace) {
        failOnce(error, stackTrace);
      },
    );
    return completer.future;
  }

  /// 已成功写入的云端备份，最新在前。
  Future<List<CloudSnapshotHistoryEntry>> listCloudHistory() =>
      remote.history(userId: userId);

  /// 本机恢复点，最新在前；与云端备份分开保存。
  Future<List<CloudRecoveryPointSummary>> listLocalRecoveryPoints() =>
      recoveryPointStore.list(userId);

  /// 恢复指定云端备份到本机：先持久保存本机恢复点，再整体替换。
  /// 全程不上传，因此不会自动覆盖云端。
  Future<void> restoreCloudVersion({
    required int revision,
    required String expectedFingerprint,
    bool Function()? isCancelled,
  }) async {
    _throwIfCancelled(isCancelled);
    final cloud = await remote.downloadRevision(
      userId: userId,
      revision: revision,
    );
    final payload = cloud.payload;
    if (payload == null) throw StateError('该云端备份缺少内容，无法恢复。');
    final validatedRows = await _codec.validatePayload(payload);
    _throwIfCancelled(isCancelled);
    await _replaceWithRecoveryPoint(
      validatedRows: validatedRows,
      expectedFingerprint: expectedFingerprint,
      reason: CloudRecoveryReason.beforeCloudRestore,
      isCancelled: isCancelled,
    );
    await _saveSyncResult(
      cloud,
      (await _store.captureLocalState()).fingerprint,
    );
  }

  /// 从本机恢复点找回数据；同样先保存当前状态，避免找回本身不可撤销。
  ///
  /// 找回的是更早的本机内容，原来的“已处理云版本 + 指纹”基线不再能证明
  /// 当前本机数据与云端一致，因此在替换前清除；否则下一次今日确认会把旧
  /// 内容当成“与云端一致”的改动自动覆盖最新云版本。清除失败则不替换。
  Future<void> restoreLocalRecoveryPoint({
    required String pointId,
    required String expectedFingerprint,
    bool Function()? isCancelled,
  }) async {
    _throwIfCancelled(isCancelled);
    final point = await recoveryPointStore.load(userId, pointId);
    if (point == null) throw StateError('本机恢复点不存在，可能已被清理。');
    final validatedRows = await _codec.validatePayload(point.payload);
    _throwIfCancelled(isCancelled);
    await _clearSyncResult();
    await _replaceWithRecoveryPoint(
      validatedRows: validatedRows,
      expectedFingerprint: expectedFingerprint,
      reason: CloudRecoveryReason.beforeRecoveryRestore,
      isCancelled: isCancelled,
    );
  }

  /// 重置本机全部记录，但不销毁卡片，也不改动卡片、规则与任务的结构。
  ///
  /// 只清空“记录与进度”：点亮/连击/内化/失败记录、专注与预约记录、任务的
  /// 完成状态与专注进度、全部日程；国策卡的名称、规则、树布局与强化等级，
  /// 国策组（名称、图标、父节点与容错项数），下必为例与信号，目标（含置顶
  /// 与排序）与任务本身全部保留。
  ///
  /// [expectedFingerprint] 是确认对话框弹出前捕获的本机指纹：确认期间任何
  /// 变化都让本次重置整体放弃，绝不按旧范围清空。重置前先持久保存本机恢复
  /// 点并读回校验，因此这次清空可以从「重置记录前备份」完整找回。
  Future<void> resetAllRecords({
    required String expectedFingerprint,
    bool Function()? isCancelled,
  }) async {
    final localBefore = await captureLocalState();
    if (localBefore.hasUnfinishedFlow) {
      throw StateError('预约或专注尚未结束，暂不能重置数据。');
    }
    if (localBefore.fingerprint != expectedFingerprint) {
      throw StateError('本机数据在确认期间发生变化，请重新检查后再重置。');
    }
    final point = CloudRecoveryPoint(
      id: const Uuid().v4(),
      userId: userId,
      createdAt: now().toUtc(),
      reason: CloudRecoveryReason.beforeRecordReset,
      dataUpdatedAt: localBefore.dataUpdatedAt,
      rowCount: localBefore.rowCount,
      payload: localBefore.payload,
      sourceDeviceName: deviceName,
    );
    await recoveryPointStore.save(point);
    // 与恢复路径同一条读回校验：落盘内容必须证明就是本次恢复点（同一用户、
    // 同一标识、与清空前本机状态同一指纹），否则一行都不改。
    final persisted = await recoveryPointStore.load(userId, point.id);
    if (persisted == null ||
        persisted.userId != userId ||
        persisted.id != point.id ||
        _codec.fingerprint(persisted.payload) != localBefore.fingerprint) {
      throw StateError('本机恢复点未正确保存，已取消重置。');
    }
    _throwIfCancelled(isCancelled);
    await _store.resetRecords(
      expectedFingerprint: expectedFingerprint,
      isCancelled: isCancelled,
    );
    // 清空后的本机既不再与云端一致，也不该继续声称"已处理某个云版本"。
    // 基线必须在事务提交之后才失效：事务内的预检可能中途放弃，先清基线会让
    // 一次被中止的重置白白洗掉上一条同步基线。
    await _clearSyncResult();
    database.notifyUpdates({
      for (final table in database.allTables)
        if (CloudSnapshotPayloadCodec.businessTables.contains(
          table.actualTableName,
        ))
          drift.TableUpdate.onTable(table),
    });
  }

  /// 恢复点必须先真正落盘并可读回，才允许替换本机数据。
  Future<void> _replaceWithRecoveryPoint({
    required Map<String, List<Map<String, Object?>>> validatedRows,
    required String expectedFingerprint,
    required CloudRecoveryReason reason,
    bool Function()? isCancelled,
  }) async {
    final localBefore = await captureLocalState();
    if (localBefore.hasUnfinishedFlow) {
      throw StateError('预约或专注尚未结束，暂不能覆盖本机数据。');
    }
    if (localBefore.fingerprint != expectedFingerprint) {
      throw StateError('本机数据在确认期间发生变化，请重新检查后再同步。');
    }
    final point = CloudRecoveryPoint(
      id: const Uuid().v4(),
      userId: userId,
      createdAt: now().toUtc(),
      reason: reason,
      dataUpdatedAt: localBefore.dataUpdatedAt,
      rowCount: localBefore.rowCount,
      payload: localBefore.payload,
      sourceDeviceName: deviceName,
    );
    await recoveryPointStore.save(point);
    // 读回必须证明落盘的就是本次恢复点：同一用户、同一标识，且内容指纹与
    // 替换前的本机状态一致；任何不一致都说明保存不可信，不能继续替换。
    final persisted = await recoveryPointStore.load(userId, point.id);
    if (persisted == null ||
        persisted.userId != userId ||
        persisted.id != point.id ||
        _codec.fingerprint(persisted.payload) != localBefore.fingerprint) {
      throw StateError('本机恢复点未正确保存，已取消恢复。');
    }
    _throwIfCancelled(isCancelled);
    await _store.replaceLocalTables(
      validatedRows: validatedRows,
      expectedFingerprint: expectedFingerprint,
      isCancelled: isCancelled,
    );
  }

  void _throwIfCancelled(bool Function()? isCancelled) {
    if (isCancelled?.call() == true) throw const CloudRestoreCancelled();
  }

  void _throwIfUploadCancelled(bool Function()? isCancelled) {
    if (isCancelled?.call() == true) throw const CloudUploadCancelled();
  }
}
