import 'dart:convert';

import 'cloud_snapshot_device_metadata.dart';
import 'cloud_snapshot_history.dart';
import 'cloud_snapshot_remote.dart';
import 'cloud_snapshot_transfer_types.dart';

class UnavailableCloudSnapshotRemote implements CloudSnapshotRemote {
  const UnavailableCloudSnapshotRemote();

  StateError _error() => StateError('当前未配置云端整份同步。');

  @override
  Future<CloudSnapshotMetadata?> inspect({required String userId}) async =>
      throw _error();

  @override
  Future<CloudSnapshotMetadata> download({required String userId}) async =>
      throw _error();

  @override
  Future<CloudSnapshotMetadata> upload({
    required String userId,
    required int expectedRevision,
    required Map<String, dynamic> payload,
    required String deviceId,
    required String deviceName,
    required DateTime dataUpdatedAt,
    required int rowCount,
    String? deviceManufacturer,
    String? deviceModel,
    String? requestId,
    String? source,
  }) async => throw _error();

  @override
  Future<List<CloudSnapshotHistoryEntry>> history({
    required String userId,
  }) async => throw _error();

  @override
  Future<CloudSnapshotMetadata> downloadRevision({
    required String userId,
    required int revision,
  }) async => throw _error();
}

/// In-memory cloud implementation for application and repository tests.
class InMemoryCloudSnapshotRemote implements CloudSnapshotRemote {
  InMemoryCloudSnapshotRemote({this.now = DateTime.now});

  /// 注入时钟让自动上传折叠窗口在测试里可控。
  final DateTime Function() now;

  final Map<String, CloudSnapshotMetadata> _snapshots = {};
  final Map<String, List<CloudSnapshotMetadata>> _history = {};

  /// 每个历史槽位的来源（`manual` | `auto`），与真实服务的历史表同口径。
  final Map<String, String> _historySources = {};

  /// 请求台账：request id → (version, payload 指纹)。与真实服务一样不含业务载荷，
  /// 也不随 15 份历史淘汰，因此重试不会重复落档。
  final Map<String, Map<String, ({int revision, String fingerprint})>>
  _requestLedger = {};
  bool available = true;
  bool suspended = false;

  String _sourceKey(String userId, int revision) => '$userId|$revision';

  void _checkAccess() {
    if (!available) throw StateError('Cloud snapshot service is offline.');
    if (suspended) throw StateError('Suspended users cannot sync snapshots.');
  }

  @override
  Future<CloudSnapshotMetadata?> inspect({required String userId}) async {
    _checkAccess();
    return _snapshots[userId];
  }

  @override
  Future<CloudSnapshotMetadata> download({required String userId}) async {
    _checkAccess();
    final snapshot = _snapshots[userId];
    if (snapshot == null) throw StateError('Cloud snapshot does not exist.');
    return snapshot;
  }

  @override
  Future<CloudSnapshotMetadata> upload({
    required String userId,
    required int expectedRevision,
    required Map<String, dynamic> payload,
    required String deviceId,
    required String deviceName,
    required DateTime dataUpdatedAt,
    required int rowCount,
    String? deviceManufacturer,
    String? deviceModel,
    String? requestId,
    String? source,
  }) async {
    _checkAccess();
    final requestFingerprint = jsonEncode(payload);
    if (requestId != null) {
      final handled = _requestLedger[userId]?[requestId];
      if (handled != null) {
        if (handled.fingerprint != requestFingerprint) {
          throw CloudUploadRequestConflict();
        }
        // 只返回该请求原本写入的版本：返回当前版本会把其他设备的数据
        // 标记成本机已处理。
        for (final entry
            in _history[userId] ?? const <CloudSnapshotMetadata>[]) {
          if (entry.revision == handled.revision) return entry;
        }
        throw CloudUploadRequestEvicted();
      }
    }
    if (expectedRevision < 0) {
      throw StateError('云端快照版本无效，请重新检查后再上传。');
    }
    final currentRevision = _snapshots[userId]?.revision ?? 0;
    if (currentRevision != expectedRevision) {
      throw CloudUploadRevisionChanged();
    }
    final snapshot = CloudSnapshotMetadata(
      revision: currentRevision + 1,
      deviceId: deviceId,
      deviceName: deviceName,
      dataUpdatedAt: dataUpdatedAt.toUtc(),
      uploadedAt: now().toUtc(),
      rowCount: rowCount,
      payload: jsonDecode(jsonEncode(payload)) as Map<String, dynamic>,
      deviceManufacturer: normalizeDeviceMetadata(deviceManufacturer),
      deviceModel: normalizeDeviceMetadata(deviceModel),
    );
    _snapshots[userId] = snapshot;
    final history = _history.putIfAbsent(userId, () => []);
    final folded = _foldAutoUpload(userId, snapshot, source);
    if (!folded) {
      history.insert(0, snapshot);
      _historySources[_sourceKey(userId, snapshot.revision)] =
          source ?? 'manual';
    }
    if (history.length > cloudSnapshotHistoryLimit) {
      final evicted = history.sublist(cloudSnapshotHistoryLimit);
      history.removeRange(cloudSnapshotHistoryLimit, history.length);
      for (final entry in evicted) {
        _historySources.remove(_sourceKey(userId, entry.revision));
      }
    }
    if (requestId != null) {
      _requestLedger.putIfAbsent(userId, () => {})[requestId] = (
        revision: snapshot.revision,
        fingerprint: requestFingerprint,
      );
    }
    return snapshot;
  }

  /// 自动上传在窗口内原地折叠到最新自动槽位；手动与其它来源各占独立槽位。
  bool _foldAutoUpload(
    String userId,
    CloudSnapshotMetadata snapshot,
    String? source,
  ) {
    if (source != 'auto') return false;
    final history = _history[userId] ?? const <CloudSnapshotMetadata>[];
    for (final entry in history) {
      if (_historySources[_sourceKey(userId, entry.revision)] != 'auto') {
        continue;
      }
      final withinWindow =
          snapshot.uploadedAt.difference(entry.uploadedAt) <=
          cloudSnapshotAutoUploadFoldingWindow;
      if (!withinWindow || snapshot.uploadedAt.isBefore(entry.uploadedAt)) {
        return false;
      }
      final list = _history[userId]!;
      list.remove(entry);
      _historySources.remove(_sourceKey(userId, entry.revision));
      list.insert(0, snapshot);
      _historySources[_sourceKey(userId, snapshot.revision)] = 'auto';
      return true;
    }
    return false;
  }

  @override
  Future<List<CloudSnapshotHistoryEntry>> history({
    required String userId,
  }) async {
    _checkAccess();
    return [
      for (final snapshot
          in _history[userId] ?? const <CloudSnapshotMetadata>[])
        CloudSnapshotHistoryEntry(
          revision: snapshot.revision,
          deviceName: snapshot.deviceName,
          rowCount: snapshot.rowCount,
          dataUpdatedAt: snapshot.dataUpdatedAt,
          uploadedAt: snapshot.uploadedAt,
          deviceManufacturer: snapshot.deviceManufacturer,
          deviceModel: snapshot.deviceModel,
        ),
    ];
  }

  @override
  Future<CloudSnapshotMetadata> downloadRevision({
    required String userId,
    required int revision,
  }) async {
    _checkAccess();
    for (final snapshot
        in _history[userId] ?? const <CloudSnapshotMetadata>[]) {
      if (snapshot.revision == revision) return snapshot;
    }
    throw StateError('该云端备份已不在最近 $cloudSnapshotHistoryLimit 份之内。');
  }
}

/// 恢复替换事务内的边界，用于在确切时机观察状态变化（例如账号切换）。
///
/// 只在事务内触发，且不改变默认行为：未注入观察者时这些边界只是取消检查点。
