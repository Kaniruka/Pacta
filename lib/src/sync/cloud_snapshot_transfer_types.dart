class CloudUploadRequestConflict extends StateError {
  CloudUploadRequestConflict() : super('该上传请求已用于不同的数据内容，请重新检查后再上传。');
}

/// 请求已被服务端处理，但它产生的备份不在最近 15 份内（PT425）。
class CloudUploadRequestEvicted extends StateError {
  CloudUploadRequestEvicted() : super('该上传请求已处理，但对应备份已不在最近 15 份内；请重新查看云端数据。');
}

/// 服务端不支持上传请求去重（旧 RPC 没有 p_request_id）。这是能力缺失，
/// 不是网络故障：自动上传必须停止并提示升级服务，不能反复静默重试。
class CloudUploadRequestIdUnsupported extends StateError {
  CloudUploadRequestIdUnsupported() : super('云端服务尚未支持上传请求去重，请升级服务后再重试自动上传。');
}

/// 并发版本校验失败（PT409）：云端已被推进，本次请求没有写入。
class CloudUploadRevisionChanged extends StateError {
  CloudUploadRevisionChanged() : super('云端数据在确认期间发生变化，请重新查看并选择覆盖方向。');
}

/// 服务端只接受当前载荷版本（PT426）：本次上传完全没有写入。
///
/// 冻结的旧版本请求因此可以安全丢弃并按最新本机快照重发；同一 requestId
/// 绝不能被改写内容重试。
class CloudSnapshotSchemaOutdated extends StateError {
  CloudSnapshotSchemaOutdated()
    : super('该上传请求使用旧版云端载荷格式，本次没有写入；请更新 Pacta 后重新同步。');
}

/// 服务端在语句超时内没跑完上传（57014）。大快照的上传是“未写入且可重试”
/// 的失败：服务端整体回滚，不产生新的版本，也不需要用户改方向。
class CloudUploadTimedOut extends StateError {
  CloudUploadTimedOut() : super('云端处理上传超时，本次没有写入；请稍后重试，数据较大时可能需要多次尝试。');
}

/// 上传在真正发出前被取消（关闭开关、切换账号、恢复备份或用户手动取消）。
///
/// 与“请求已发出但应答丢失”不同：这次请求没有到达服务端，因此不产生新的
/// 请求身份，也不写成功基线。
class CloudUploadCancelled implements Exception {
  const CloudUploadCancelled();

  @override
  String toString() => '上传已取消。';
}

/// 云同步传输的阶段性进度快照。
class CloudSyncTransferProgress {
  const CloudSyncTransferProgress({
    required this.fraction,
    required this.stageLabel,
    this.cancellable = true,
  });

  final double fraction;
  final String stageLabel;
  final bool cancellable;
}

/// 协作式传输取消令牌：进入原子提交阶段前可取消并唤醒网络等待。
class CloudSyncCancellationToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final listener in List<void Function()>.of(_listeners)) {
      listener();
    }
    _listeners.clear();
  }

  void addListener(void Function() listener) {
    if (_cancelled) {
      listener();
      return;
    }
    _listeners.add(listener);
  }

  void removeListener(void Function() listener) {
    _listeners.remove(listener);
  }
}

/// A whole-account business-data snapshot. Device identity, local preferences,
/// lifecycle state, and the legacy per-entity upload queue are intentionally
/// kept outside this payload.
class CloudSnapshotMetadata {
  const CloudSnapshotMetadata({
    required this.revision,
    required this.deviceId,
    required this.deviceName,
    required this.dataUpdatedAt,
    required this.uploadedAt,
    required this.rowCount,
    this.payload,
    this.deviceManufacturer,
    this.deviceModel,
  });

  final int revision;
  final String deviceId;
  final String deviceName;
  final DateTime dataUpdatedAt;
  final DateTime uploadedAt;
  final int rowCount;
  final Map<String, dynamic>? payload;
  final String? deviceManufacturer;
  final String? deviceModel;
}
