import 'cloud_snapshot_history.dart';
import 'cloud_snapshot_transfer_types.dart';

abstract interface class CloudSnapshotRemote {
  Future<CloudSnapshotMetadata?> inspect({required String userId});

  /// [requestId] 是上传请求的身份：服务端对同一用户同一 requestId 只写入
  /// 一次历史版本，重试返回已写入的结果而不产生新版本。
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
  });

  Future<CloudSnapshotMetadata> download({required String userId});

  /// 已成功写入的云端备份，最新在前，最多 [cloudSnapshotHistoryLimit] 份。
  Future<List<CloudSnapshotHistoryEntry>> history({required String userId});

  /// 读取指定版本整份载荷；不存在的版本必须以 StateError 失败。
  Future<CloudSnapshotMetadata> downloadRevision({
    required String userId,
    required int revision,
  });
}
