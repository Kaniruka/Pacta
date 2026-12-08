enum CloudRestoreStage {
  /// 事务已开始、异步预检完成，尚未读取本机日历映射。
  beforeReplacement,

  /// 已读取本机日历映射，尚未删除任何业务行。
  afterCalendarLookup,

  /// 所有业务行已写入，尚未提交。
  afterReplacement,
}

class CloudSnapshotLocalState {
  const CloudSnapshotLocalState({
    required this.fingerprint,
    required this.payload,
    required this.rowCount,
    required this.dataUpdatedAt,
    required this.hasUnfinishedFlow,
  });

  final String fingerprint;
  final Map<String, dynamic> payload;
  final int rowCount;
  final DateTime dataUpdatedAt;
  final bool hasUnfinishedFlow;
}

/// Replaces only the explicitly listed business tables for [userId]. The user
/// must pass the fingerprint captured before showing a destructive choice.
