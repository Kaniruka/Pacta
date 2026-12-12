import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_auto_upload_signal.dart';

/// 已发出、结果尚未确认的上传请求身份。
///
/// 只保存请求身份与捕获时的指纹：重试时重新采集本机快照，指纹仍一致才用
/// 同一 [requestId] 重发（服务端按请求身份去重）；任何业务载荷都不落在
/// `SharedPreferences`，避免高频编辑时反复序列化多兆字节 JSON。
class CloudAutoUploadAttempt {
  const CloudAutoUploadAttempt({
    required this.requestId,
    required this.fingerprint,
    required this.expectedRevision,
    required this.startedAt,
    required this.attempted,
  });

  final String requestId;

  /// 发起请求时本机快照的变更指纹，与 `CloudSnapshotLocalState.fingerprint` 同口径。
  final String fingerprint;
  final int expectedRevision;
  final DateTime startedAt;

  /// true 表示请求可能已到达服务端，必须用同一身份重试以取得原始结果。
  final bool attempted;

  Map<String, dynamic> toJson() => {
    'requestId': requestId,
    'fingerprint': fingerprint,
    'expectedRevision': expectedRevision,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'attempted': attempted,
  };

  static CloudAutoUploadAttempt? fromJson(Object? value) {
    if (value is! Map) return null;
    final requestId = value['requestId'];
    final fingerprint = value['fingerprint'];
    final expectedRevision = value['expectedRevision'];
    final startedAt = value['startedAt'];
    final attempted = value['attempted'];
    if (requestId is! String ||
        requestId.isEmpty ||
        fingerprint is! String ||
        fingerprint.isEmpty ||
        expectedRevision is! int ||
        startedAt is! String ||
        attempted is! bool) {
      return null;
    }
    final parsedStartedAt = DateTime.tryParse(startedAt);
    if (parsedStartedAt == null) return null;
    return CloudAutoUploadAttempt(
      requestId: requestId,
      fingerprint: fingerprint,
      expectedRevision: expectedRevision,
      startedAt: parsedStartedAt.toUtc(),
      attempted: attempted,
    );
  }
}

/// 跨重启保留的自动上传队列：按通道合并的待传标记，和至多一条已发出但
/// 未确认结果的请求身份。队列不保存任何业务载荷。
class CloudAutoUploadQueue {
  const CloudAutoUploadQueue({
    this.dirtyScopes = const <CloudAutoUploadScope>{},
    this.requestedAt,
    this.pendingSequence = 0,
    this.request,
    this.blockedReason,
  });

  /// 当前待上传的通道集合；关闭某个开关只移除它自己的标记。
  final Set<CloudAutoUploadScope> dirtyScopes;
  final DateTime? requestedAt;

  /// 意图身份：每次新确认自增。开始请求时只消费“自己捕获之前”的意图，
  /// 不吞掉捕获之后到达的新确认。
  final int pendingSequence;
  final CloudAutoUploadAttempt? request;

  /// 需要用户核对云端数据后才能继续的原因（PT422/PT425/未处理云版本）。
  final String? blockedReason;

  bool get pending => dirtyScopes.isNotEmpty;
  bool get hasWork => pending || request != null;

  CloudAutoUploadQueue recordIntent(CloudAutoUploadScope scope, DateTime at) =>
      CloudAutoUploadQueue(
        dirtyScopes: {...dirtyScopes, scope},
        requestedAt: pending ? requestedAt : at,
        pendingSequence: pendingSequence + 1,
        request: request,
        blockedReason: blockedReason,
      );

  /// 开始一个请求：[servedThrough] 是捕获载荷时已存在的意图序号。
  /// 之后到达的新确认仍是 pending，等待本轮结束后的新请求。
  CloudAutoUploadQueue startRequest(
    CloudAutoUploadAttempt attempt, {
    required int servedThrough,
  }) {
    final stillPending = pendingSequence > servedThrough;
    return CloudAutoUploadQueue(
      dirtyScopes: stillPending ? dirtyScopes : const {},
      requestedAt: stillPending ? requestedAt : null,
      pendingSequence: pendingSequence,
      request: attempt,
      blockedReason: blockedReason,
    );
  }

  CloudAutoUploadQueue clearRequest() => CloudAutoUploadQueue(
    dirtyScopes: dirtyScopes,
    requestedAt: requestedAt,
    pendingSequence: pendingSequence,
    blockedReason: blockedReason,
  );

  /// 只清掉自己负责的意图：更晚的确认（序号更大）保持待传。
  CloudAutoUploadQueue clearPending({required int through}) {
    final stillPending = pendingSequence > through;
    return CloudAutoUploadQueue(
      dirtyScopes: stillPending ? dirtyScopes : const {},
      requestedAt: stillPending ? requestedAt : null,
      pendingSequence: pendingSequence,
      request: request,
      blockedReason: blockedReason,
    );
  }

  /// 关闭某个通道时只取消该通道的待传标记。
  CloudAutoUploadQueue withoutScope(CloudAutoUploadScope scope) {
    if (!dirtyScopes.contains(scope)) return this;
    final remaining = {...dirtyScopes}..remove(scope);
    return CloudAutoUploadQueue(
      dirtyScopes: remaining,
      requestedAt: remaining.isEmpty ? null : requestedAt,
      pendingSequence: pendingSequence,
      request: request,
      blockedReason: blockedReason,
    );
  }

  CloudAutoUploadQueue block(String reason) => CloudAutoUploadQueue(
    dirtyScopes: dirtyScopes,
    requestedAt: requestedAt,
    pendingSequence: pendingSequence,
    request: request,
    blockedReason: reason,
  );

  CloudAutoUploadQueue reset() => const CloudAutoUploadQueue();

  static const int _formatVersion = 2;

  Map<String, dynamic> toJson() => {
    'version': _formatVersion,
    'dirtyScopes': [for (final scope in dirtyScopes) scope.name],
    'requestedAt': requestedAt?.toUtc().toIso8601String(),
    'pendingSequence': pendingSequence,
    'request': request?.toJson(),
    'blockedReason': blockedReason,
  };

  static const empty = CloudAutoUploadQueue();

  /// 旧版队列（含整份载荷或无版本标记）一律按空队列处理，不做兼容读取。
  static CloudAutoUploadQueue fromJson(Object? value) {
    if (value is! Map || value['version'] != _formatVersion) return empty;
    final rawScopes = value['dirtyScopes'];
    final requestedAt = value['requestedAt'];
    final pendingSequence = value['pendingSequence'];
    final blockedReason = value['blockedReason'];
    return CloudAutoUploadQueue(
      dirtyScopes: {
        if (rawScopes is List)
          for (final raw in rawScopes) ?_scopeFromName(raw),
      },
      requestedAt: requestedAt is String
          ? DateTime.tryParse(requestedAt)
          : null,
      pendingSequence: pendingSequence is int && pendingSequence > 0
          ? pendingSequence
          : 0,
      request: CloudAutoUploadAttempt.fromJson(value['request']),
      blockedReason: blockedReason is String && blockedReason.isNotEmpty
          ? blockedReason
          : null,
    );
  }

  static CloudAutoUploadScope? _scopeFromName(Object? value) {
    if (value is! String) return null;
    for (final scope in CloudAutoUploadScope.values) {
      if (scope.name == value) return scope;
    }
    return null;
  }
}

abstract interface class CloudAutoUploadQueueStore {
  Future<CloudAutoUploadQueue> load(String userId);

  Future<void> save(String userId, CloudAutoUploadQueue queue);

  Future<void> clear(String userId);

  /// 仍留有队列的用户，供账号清除时枚举；
  /// 这些用户可能已经没有业务表行，必须能单独发现。
  Future<List<String>> userIds();
}

class SharedPreferencesCloudAutoUploadQueueStore
    implements CloudAutoUploadQueueStore {
  const SharedPreferencesCloudAutoUploadQueueStore({
    this.preferencesLoader = SharedPreferences.getInstance,
  });

  final Future<SharedPreferences> Function() preferencesLoader;

  static const _prefix = 'pacta.device.cloud_auto_upload.queue.';

  String _key(String userId) => '$_prefix$userId';

  @override
  Future<CloudAutoUploadQueue> load(String userId) async {
    final preferences = await preferencesLoader();
    await preferences.reload();
    final encoded = preferences.getString(_key(userId));
    if (encoded == null) return CloudAutoUploadQueue.empty;
    try {
      return CloudAutoUploadQueue.fromJson(jsonDecode(encoded));
    } on FormatException {
      return CloudAutoUploadQueue.empty;
    }
  }

  @override
  Future<void> save(String userId, CloudAutoUploadQueue queue) async {
    final preferences = await preferencesLoader();
    if (!queue.hasWork && queue.blockedReason == null) {
      await clear(userId);
      return;
    }
    final saved = await preferences.setString(
      _key(userId),
      jsonEncode(queue.toJson()),
    );
    if (!saved) throw StateError('待上传请求未保存，请重试。');
  }

  @override
  Future<void> clear(String userId) async {
    final preferences = await preferencesLoader();
    final removed = await preferences.remove(_key(userId));
    if (!removed) throw StateError('待上传请求未清除，请重试。');
  }

  @override
  Future<List<String>> userIds() async {
    final preferences = await preferencesLoader();
    await preferences.reload();
    return [
      for (final key in preferences.getKeys())
        if (key.startsWith(_prefix) && key.length > _prefix.length)
          key.substring(_prefix.length),
    ];
  }
}

/// 测试用：与真实存储同样的读写语义，便于注入失败。
class InMemoryCloudAutoUploadQueueStore implements CloudAutoUploadQueueStore {
  final Map<String, CloudAutoUploadQueue> queues = {};
  Object? failure;

  @override
  Future<CloudAutoUploadQueue> load(String userId) async {
    _throwIfFailing();
    return queues[userId] ?? CloudAutoUploadQueue.empty;
  }

  @override
  Future<void> save(String userId, CloudAutoUploadQueue queue) async {
    _throwIfFailing();
    queues[userId] = queue;
  }

  @override
  Future<void> clear(String userId) async {
    _throwIfFailing();
    queues.remove(userId);
  }

  @override
  Future<List<String>> userIds() async {
    _throwIfFailing();
    return queues.keys.toList();
  }

  void _throwIfFailing() {
    final error = failure;
    if (error != null) throw error;
  }
}
