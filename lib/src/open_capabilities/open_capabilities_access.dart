import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'open_capabilities_models.dart';

export 'open_capabilities_models.dart';

/// 根据基础服务地址和授权范围派生具体的 `/mcp/readonly` 或 `/mcp/readwrite` 地址。
String nationalFocusMcpEndpointUrl(
  String baseMcpUrl,
  NationalFocusAiScope scope,
) {
  var normalized = baseMcpUrl.trim().replaceFirst(RegExp(r'/+$'), '');
  normalized = normalized.replaceFirst(RegExp(r'/(readonly|readwrite)$'), '');
  if (!normalized.endsWith('/mcp')) {
    normalized = '$normalized/mcp';
  }
  return '$normalized${scope.endpointSuffix}';
}

/// 为指定 Agent 预设生成可直接粘贴的 MCP 配置文本。
String buildNationalFocusAgentConfig({
  required NationalFocusAgentPreset preset,
  required String endpointUrl,
  required String token,
}) {
  const encoder = JsonEncoder.withIndent('  ');
  switch (preset) {
    case NationalFocusAgentPreset.claudeCode:
      return 'claude mcp add --transport http pacta-national-focus '
          '"$endpointUrl" --header "Authorization: Bearer $token"';
    case NationalFocusAgentPreset.codex:
      return '[mcp_servers.pacta_national_focus]\n'
          'url = "$endpointUrl"\n'
          'http_headers = { "Authorization" = "Bearer $token" }';
    case NationalFocusAgentPreset.antigravity:
    case NationalFocusAgentPreset.cursor:
    case NationalFocusAgentPreset.genericHttp:
      return encoder.convert({
        'mcpServers': {
          'pacta-national-focus': {
            'url': endpointUrl,
            'headers': {'Authorization': 'Bearer $token'},
          },
        },
      });
    case NationalFocusAgentPreset.dsh:
      return encoder.convert({
        'mcpServers': {
          'pacta-national-focus': {
            'type': 'http',
            'url': endpointUrl,
            'headers': {'Authorization': 'Bearer $token'},
          },
        },
      });
    case NationalFocusAgentPreset.urlToken:
      return '$endpointUrl?token=$token';
  }
}

abstract interface class NationalFocusAiGrantRepository {
  Future<List<NationalFocusAiGrant>> listMyGrants();

  Future<CreatedNationalFocusAiGrant> createGrant({
    required String label,
    required NationalFocusAiScope scope,
    Duration? ttl,
    String? agentPreset,
    GrantMemoryAccess memoryAccess = GrantMemoryAccess.none,
    bool allowQueryToken = false,
  });

  /// 就地调整生效中连接的个人记忆权限；下一次 MCP 请求即时生效。
  Future<NationalFocusAiGrant> setMemoryAccess(
    String grantId,
    GrantMemoryAccess access,
  );

  /// 就地重命名生效中连接；令牌与外部客户端配置保持不变。
  Future<NationalFocusAiGrant> renameGrant(String grantId, String label);

  /// 就地延长生效中连接的租期；绝不复活已撤销或已过期连接。
  Future<NationalFocusAiGrant> extendLease(
    String grantId,
    GrantLeaseExtension extension,
  );

  /// 就地调整生效中连接的日程权限；下一次 MCP 请求即时生效。
  Future<NationalFocusAiGrant> setScheduleAccess(
    String grantId,
    GrantScheduleAccess access,
  );

  Future<void> revokeGrant(String grantId);

  Future<void> deleteGrant(String grantId);

  Future<int> revokeAllGrants();

  Future<int> clearExpiredGrants();

  Future<List<NationalFocusAiAuditLog>> listRecentAuditLogs({int limit = 20});
}

class SupabaseNationalFocusAiGrantRepository
    implements NationalFocusAiGrantRepository {
  const SupabaseNationalFocusAiGrantRepository({
    required this.client,
    required this.userId,
  });

  final SupabaseClient client;
  final String userId;

  void _assertCurrentUser() {
    if (client.auth.currentUser?.id != userId) {
      throw StateError('当前登录用户已变化，请重新打开开放能力页。');
    }
  }

  @override
  Future<List<NationalFocusAiGrant>> listMyGrants() async {
    _assertCurrentUser();
    try {
      final result = await client.rpc('list_national_focus_mcp_grants');
      if (result is! List) throw const FormatException();
      return [
        for (final row in result)
          NationalFocusAiGrant.fromJson(Map<String, dynamic>.from(row as Map)),
      ];
    } on PostgrestException catch (error) {
      throw NationalFocusAiAccessError(error.code);
    }
  }

  @override
  Future<CreatedNationalFocusAiGrant> createGrant({
    required String label,
    required NationalFocusAiScope scope,
    Duration? ttl,
    String? agentPreset,
    GrantMemoryAccess memoryAccess = GrantMemoryAccess.none,
    bool allowQueryToken = false,
  }) async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'create_national_focus_mcp_grant',
        params: {
          'p_label': label.trim(),
          'p_scope': scope.storageValue,
          'p_ttl_seconds': ttl?.inSeconds,
          'p_agent_preset': agentPreset,
          'p_memory_access': memoryAccess.storageValue,
          'p_allow_query_token': allowQueryToken,
        },
      );
      if (result is! Map) throw const FormatException();
      return CreatedNationalFocusAiGrant.fromJson(
        Map<String, dynamic>.from(result),
      );
    } on PostgrestException catch (error) {
      throw NationalFocusAiAccessError(error.code);
    }
  }

  @override
  Future<NationalFocusAiGrant> setMemoryAccess(
    String grantId,
    GrantMemoryAccess access,
  ) async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'update_national_focus_mcp_grant_memory_access',
        params: {'p_grant_id': grantId, 'p_memory_access': access.storageValue},
      );
      if (result is! Map) throw const FormatException();
      return NationalFocusAiGrant.fromJson(Map<String, dynamic>.from(result));
    } on PostgrestException catch (error) {
      throw NationalFocusAiAccessError(error.code);
    }
  }

  @override
  Future<NationalFocusAiGrant> renameGrant(String grantId, String label) async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'rename_national_focus_mcp_grant',
        params: {'p_grant_id': grantId, 'p_label': label.trim()},
      );
      if (result is! Map) throw const FormatException();
      return NationalFocusAiGrant.fromJson(Map<String, dynamic>.from(result));
    } on PostgrestException catch (error) {
      throw NationalFocusAiAccessError(error.code);
    }
  }

  @override
  Future<NationalFocusAiGrant> extendLease(
    String grantId,
    GrantLeaseExtension extension,
  ) async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'extend_national_focus_mcp_grant_lease',
        params: {'p_grant_id': grantId, 'p_duration': extension.storageValue},
      );
      if (result is! Map) throw const FormatException();
      return NationalFocusAiGrant.fromJson(Map<String, dynamic>.from(result));
    } on PostgrestException catch (error) {
      throw NationalFocusAiAccessError(error.code);
    }
  }

  @override
  Future<NationalFocusAiGrant> setScheduleAccess(
    String grantId,
    GrantScheduleAccess access,
  ) async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'update_national_focus_mcp_grant_schedule_access',
        params: {
          'p_grant_id': grantId,
          'p_schedule_access': access.storageValue,
        },
      );
      if (result is! Map) throw const FormatException();
      return NationalFocusAiGrant.fromJson(Map<String, dynamic>.from(result));
    } on PostgrestException catch (error) {
      throw NationalFocusAiAccessError(error.code);
    }
  }

  @override
  Future<void> revokeGrant(String grantId) async {
    _assertCurrentUser();
    try {
      await client.rpc(
        'revoke_national_focus_mcp_grant',
        params: {'p_grant_id': grantId},
      );
    } on PostgrestException catch (error) {
      throw NationalFocusAiAccessError(error.code);
    }
  }

  @override
  Future<void> deleteGrant(String grantId) async {
    _assertCurrentUser();
    try {
      await client.rpc(
        'delete_national_focus_mcp_grant',
        params: {'p_grant_id': grantId},
      );
    } on PostgrestException catch (error) {
      throw NationalFocusAiAccessError(error.code);
    }
  }

  @override
  Future<int> revokeAllGrants() async {
    _assertCurrentUser();
    try {
      final result = await client.rpc('revoke_all_national_focus_mcp_grants');
      if (result is num) return result.toInt();
      throw const FormatException();
    } on PostgrestException catch (error) {
      throw NationalFocusAiAccessError(error.code);
    }
  }

  @override
  Future<int> clearExpiredGrants() async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'clear_expired_national_focus_mcp_grants',
      );
      if (result is num) return result.toInt();
      throw const FormatException();
    } on PostgrestException catch (error) {
      throw NationalFocusAiAccessError(error.code);
    }
  }

  @override
  Future<List<NationalFocusAiAuditLog>> listRecentAuditLogs({
    int limit = 20,
  }) async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'list_national_focus_mcp_audit_logs',
        params: {'p_limit': limit},
      );
      if (result is! List) throw const FormatException();
      return [
        for (final row in result)
          NationalFocusAiAuditLog.fromJson(
            Map<String, dynamic>.from(row as Map),
          ),
      ];
    } on PostgrestException catch (error) {
      throw NationalFocusAiAccessError(error.code);
    }
  }
}

final nationalFocusAiGrantRepositoryFactoryProvider =
    Provider<NationalFocusAiGrantRepository Function(String userId)?>(
      (ref) => null,
    );

final nationalFocusMcpUrlProvider = Provider<String?>((ref) => null);
