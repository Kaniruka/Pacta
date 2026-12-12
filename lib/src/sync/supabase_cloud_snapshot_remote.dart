import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'cloud_snapshot_device_metadata.dart';
import 'cloud_snapshot_history.dart';
import 'cloud_snapshot_remote.dart';
import 'cloud_snapshot_transfer_types.dart';

class SupabaseCloudSnapshotRemote implements CloudSnapshotRemote {
  SupabaseCloudSnapshotRemote(this.client);

  final SupabaseClient client;

  void _assertCurrentUser(String userId) {
    if (client.auth.currentUser?.id != userId) {
      throw StateError('当前登录用户已变化，请重新打开同步页面。');
    }
  }

  /// 历史备份来源只允许手动与自动；未知值在本地就拒绝，避免服务端 22023。
  String _normalizeSource(String source) {
    if (source == 'manual' || source == 'auto') return source;
    throw ArgumentError.value(source, 'source', '未知的上传来源。');
  }

  @override
  Future<CloudSnapshotMetadata?> inspect({required String userId}) async {
    _assertCurrentUser(userId);
    final row = await _inspectSnapshotRow(userId);
    return row == null ? null : _metadataFromJson(row);
  }

  Future<Map<String, dynamic>?> _inspectSnapshotRow(String userId) async {
    try {
      return await client
          .from('cloud_business_snapshots')
          .select(
            'revision,device_id,device_name,data_updated_at,uploaded_at,'
            'row_count,device_manufacturer,device_model',
          )
          .eq('user_id', userId)
          .maybeSingle();
    } on PostgrestException catch (error) {
      if (!_isMissingHardwareMetadataColumn(error)) rethrow;
      // Older projects may not have applied the nullable metadata migration
      // yet. Keep those snapshots inspectable using their original columns.
      _assertCurrentUser(userId);
      return await client
          .from('cloud_business_snapshots')
          .select(
            'revision,device_id,device_name,data_updated_at,uploaded_at,row_count',
          )
          .eq('user_id', userId)
          .maybeSingle();
    }
  }

  bool _isMissingHardwareMetadataColumn(PostgrestException error) {
    var code = error.code;
    var message = error.message;
    // PostgREST's maybeSingle error path can wrap a structured error body as
    // the message while replacing its code with the HTTP status.
    if (code == '400') {
      try {
        final body = jsonDecode(message);
        if (body is Map) {
          code = body['code']?.toString() ?? code;
          message = body['message']?.toString() ?? message;
        }
      } on FormatException {
        // Leave non-JSON errors untouched; they must still propagate.
      }
    }
    if (code != '42703' && code != 'PGRST204') return false;
    message = message.toLowerCase();
    return message.contains('cloud_business_snapshots') &&
        (message.contains('device_manufacturer') ||
            message.contains('device_model'));
  }

  @override
  Future<CloudSnapshotMetadata> download({required String userId}) async {
    _assertCurrentUser(userId);
    final row = await client
        .from('cloud_business_snapshots')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null) throw StateError('Cloud snapshot does not exist.');
    return _metadataFromJson(row);
  }

  @override
  Future<List<CloudSnapshotHistoryEntry>> history({
    required String userId,
  }) async {
    _assertCurrentUser(userId);
    final rows = await client
        .from('cloud_business_snapshot_history')
        .select(
          'revision,device_name,data_updated_at,uploaded_at,row_count,'
          'device_manufacturer,device_model',
        )
        .eq('user_id', userId)
        .order('revision', ascending: false)
        .limit(cloudSnapshotHistoryLimit);
    return [
      for (final row in rows)
        CloudSnapshotHistoryEntry(
          revision: row['revision'] as int,
          deviceName: row['device_name'] as String,
          rowCount: row['row_count'] as int,
          dataUpdatedAt: DateTime.parse(row['data_updated_at'] as String)
              .toUtc(),
          uploadedAt: DateTime.parse(row['uploaded_at'] as String).toUtc(),
          deviceManufacturer: normalizeDeviceMetadata(
            row['device_manufacturer'] as String?,
          ),
          deviceModel: normalizeDeviceMetadata(row['device_model'] as String?),
        ),
    ];
  }

  @override
  Future<CloudSnapshotMetadata> downloadRevision({
    required String userId,
    required int revision,
  }) async {
    _assertCurrentUser(userId);
    final row = await client
        .from('cloud_business_snapshot_history')
        .select()
        .eq('user_id', userId)
        .eq('revision', revision)
        .maybeSingle();
    if (row == null) {
      throw StateError('该云端备份已不在最近 $cloudSnapshotHistoryLimit 份之内。');
    }
    return _metadataFromJson(row);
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
    _assertCurrentUser(userId);
    if (expectedRevision < 0) {
      throw StateError('云端快照版本无效，请重新检查后再上传。');
    }
    final parameters = <String, dynamic>{
      'p_expected_revision': expectedRevision,
      'p_payload': payload,
      'p_device_id': deviceId,
      'p_device_name': deviceName,
      'p_data_updated_at': dataUpdatedAt.toUtc().toIso8601String(),
      'p_row_count': rowCount,
      'p_device_manufacturer': normalizeDeviceMetadata(deviceManufacturer),
      'p_device_model': normalizeDeviceMetadata(deviceModel),
      'p_request_id': normalizeDeviceMetadata(requestId),
      if (source != null) 'p_source': _normalizeSource(source),
    };
    Object? result;
    try {
      try {
        result = await client.rpc(
          'save_cloud_business_snapshot',
          params: parameters,
        );
      } on PostgrestException catch (error) {
        final fallback = _olderSnapshotSignature(error, parameters);
        if (fallback == null) rethrow;
        // 幂等上传依赖 p_request_id：旧服务没有该参数时不能静默降级成
        // 会重复落档的上传，必须让调用方先升级服务端。
        if (requestId != null && !fallback.containsKey('p_request_id')) {
          throw CloudUploadRequestIdUnsupported();
        }
        // PGRST202 means no function ran. Retry only the confirmed older
        // signature, preserving the same payload and concurrency guards.
        _assertCurrentUser(userId);
        result = await client.rpc(
          'save_cloud_business_snapshot',
          params: fallback,
        );
      }
    } on PostgrestException catch (error) {
      if (error.code == 'PT409') throw CloudUploadRevisionChanged();
      if (error.code == 'PT422') throw CloudUploadRequestConflict();
      if (error.code == 'PT425') throw CloudUploadRequestEvicted();
      if (error.code == 'PT426') throw CloudSnapshotSchemaOutdated();
      if (error.code == '57014') throw CloudUploadTimedOut();
      if (error.code == '42501') {
        throw StateError('当前用户无法同步，请检查登录或停用状态。');
      }
      rethrow;
    }
    final Map<String, dynamic> row;
    if (result is List && result.length == 1 && result.single is Map) {
      row = Map<String, dynamic>.from(result.single as Map);
    } else if (result is Map) {
      row = Map<String, dynamic>.from(result);
    } else {
      throw StateError('Cloud snapshot RPC returned an invalid result.');
    }
    return _metadataFromJson(row);
  }

  /// 旧项目可能缺少后加的可选参数（设备元数据、上传请求标识）。
  /// 只有在服务端明确列出更旧的同名函数签名时，才用该签名重试一次；
  /// 其他缺失函数或权限错误按原错误处理，避免重试掩盖真实故障。
  Map<String, dynamic>? _olderSnapshotSignature(
    PostgrestException error,
    Map<String, dynamic> attempted,
  ) {
    if (error.code != 'PGRST202') return null;
    if (!error.message.contains('Could not find the function')) return null;
    final attemptedSignature = _rpcSignature(error.message);
    if (attemptedSignature == null ||
        !_sameSignature(attemptedSignature, attempted.keys.toSet())) {
      return null;
    }
    final existing = _rpcSignature(error.hint ?? '');
    if (existing == null) return null;
    for (final dropped in const [
      {'p_source'},
      {'p_request_id'},
      {'p_source', 'p_request_id'},
      {'p_request_id', 'p_device_manufacturer', 'p_device_model'},
      {'p_source', 'p_request_id', 'p_device_manufacturer', 'p_device_model'},
    ]) {
      final candidate = Map<String, dynamic>.from(attempted);
      for (final key in dropped) {
        candidate.remove(key);
      }
      if (candidate.length == attempted.length) continue;
      if (_sameSignature(existing, candidate.keys.toSet())) return candidate;
    }
    return null;
  }

  Set<String>? _rpcSignature(String text) {
    final match = RegExp(r'public\.save_cloud_business_snapshot\(([^()]*)\)')
        .firstMatch(text);
    if (match == null) return null;
    final group = match.group(1)!.trim();
    if (group.isEmpty) return <String>{};
    return group.split(',').map((value) => value.trim()).toSet();
  }

  bool _sameSignature(Set<String> left, Set<String> right) =>
      left.length == right.length && left.containsAll(right);

  CloudSnapshotMetadata _metadataFromJson(Map<String, dynamic> row) =>
      CloudSnapshotMetadata(
        revision: row['revision'] as int,
        deviceId: row['device_id'] as String,
        deviceName: row['device_name'] as String,
        dataUpdatedAt: DateTime.parse(row['data_updated_at'] as String).toUtc(),
        uploadedAt: DateTime.parse(row['uploaded_at'] as String).toUtc(),
        rowCount: row['row_count'] as int,
        payload: row['payload'] == null
            ? null
            : Map<String, dynamic>.from(row['payload'] as Map),
        deviceManufacturer: normalizeDeviceMetadata(
          row['device_manufacturer'] as String?,
        ),
        deviceModel: normalizeDeviceMetadata(row['device_model'] as String?),
      );
}
