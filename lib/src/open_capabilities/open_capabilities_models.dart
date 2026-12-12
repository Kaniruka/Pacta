/// 开放能力（MCP 连接）的纯数据模型、枚举与展示标签。
///
/// 与 `open_capabilities_access.dart` 的仓储实现分开，保持单文件在 600 行
/// 上限内；access.dart 通过 `export` 继续对外暴露这些类型。
library;

/// MCP 连接授权范围。
enum NationalFocusAiScope {
  read,
  readWrite;

  String get storageValue => switch (this) {
    NationalFocusAiScope.read => 'national_focus:read',
    NationalFocusAiScope.readWrite => 'national_focus:readwrite',
  };

  String get label => switch (this) {
    NationalFocusAiScope.read => '只读',
    NationalFocusAiScope.readWrite => '读写',
  };

  String get endpointSuffix => switch (this) {
    NationalFocusAiScope.read => '/readonly',
    NationalFocusAiScope.readWrite => '/readwrite',
  };

  static NationalFocusAiScope fromStorage(String value) => switch (value) {
    'national_focus:read' => NationalFocusAiScope.read,
    'national_focus:readwrite' => NationalFocusAiScope.readWrite,
    _ => throw ArgumentError('Unknown National Focus AI scope: $value'),
  };
}

/// 常见多端 Agent 接入预设。
enum NationalFocusAgentPreset {
  antigravity,
  claudeCode,
  codex,
  dsh,
  cursor,
  genericHttp,
  urlToken;

  String get storageValue => switch (this) {
    NationalFocusAgentPreset.antigravity => 'antigravity',
    NationalFocusAgentPreset.claudeCode => 'claude_code',
    NationalFocusAgentPreset.codex => 'codex',
    NationalFocusAgentPreset.dsh => 'dsh',
    NationalFocusAgentPreset.cursor => 'cursor',
    NationalFocusAgentPreset.genericHttp => 'generic_http',
    NationalFocusAgentPreset.urlToken => 'url_token',
  };

  String get label => switch (this) {
    NationalFocusAgentPreset.antigravity => 'Antigravity',
    NationalFocusAgentPreset.claudeCode => 'Claude Code',
    NationalFocusAgentPreset.codex => 'Codex',
    NationalFocusAgentPreset.dsh => 'DSH',
    NationalFocusAgentPreset.cursor => 'Cursor',
    NationalFocusAgentPreset.genericHttp => '通用 HTTP MCP',
    NationalFocusAgentPreset.urlToken => 'URL 令牌',
  };

  String get defaultConnectionName => switch (this) {
    NationalFocusAgentPreset.antigravity => 'Antigravity',
    NationalFocusAgentPreset.claudeCode => 'Claude Code',
    NationalFocusAgentPreset.codex => 'Codex',
    NationalFocusAgentPreset.dsh => 'DSH',
    NationalFocusAgentPreset.cursor => 'Cursor',
    NationalFocusAgentPreset.genericHttp => 'HTTP MCP',
    NationalFocusAgentPreset.urlToken => 'URL 令牌',
  };

  /// 是否按连接显式开启 URL 查询参数 `?token=` 鉴权。
  bool get allowsQueryToken => this == NationalFocusAgentPreset.urlToken;

  static NationalFocusAgentPreset? fromStorage(String? value) =>
      switch (value) {
        'antigravity' => NationalFocusAgentPreset.antigravity,
        'claude_code' => NationalFocusAgentPreset.claudeCode,
        'codex' => NationalFocusAgentPreset.codex,
        'dsh' => NationalFocusAgentPreset.dsh,
        'cursor' => NationalFocusAgentPreset.cursor,
        'generic_http' => NationalFocusAgentPreset.genericHttp,
        'url_token' => NationalFocusAgentPreset.urlToken,
        _ => null,
      };
}

/// 连接有效期预设；`never` 对应 `ttl == null`（永不过期）。
enum NationalFocusAiTtlPreset {
  thirtyMinutes,
  twentyFourHours,
  sevenDays,
  thirtyDays,
  never;

  String get label => switch (this) {
    NationalFocusAiTtlPreset.thirtyMinutes => '30 分钟',
    NationalFocusAiTtlPreset.twentyFourHours => '24 小时',
    NationalFocusAiTtlPreset.sevenDays => '7 天',
    NationalFocusAiTtlPreset.thirtyDays => '30 天',
    NationalFocusAiTtlPreset.never => '永不过期',
  };

  Duration? get duration => switch (this) {
    NationalFocusAiTtlPreset.thirtyMinutes => const Duration(minutes: 30),
    NationalFocusAiTtlPreset.twentyFourHours => const Duration(hours: 24),
    NationalFocusAiTtlPreset.sevenDays => const Duration(days: 7),
    NationalFocusAiTtlPreset.thirtyDays => const Duration(days: 30),
    NationalFocusAiTtlPreset.never => null,
  };
}

/// 自定义有效期的单位。
enum NationalFocusAiCustomTtlUnit {
  minutes,
  hours,
  days;

  String get label => switch (this) {
    NationalFocusAiCustomTtlUnit.minutes => '分钟',
    NationalFocusAiCustomTtlUnit.hours => '小时',
    NationalFocusAiCustomTtlUnit.days => '天',
  };

  int get secondsPerUnit => switch (this) {
    NationalFocusAiCustomTtlUnit.minutes => 60,
    NationalFocusAiCustomTtlUnit.hours => 3600,
    NationalFocusAiCustomTtlUnit.days => 86400,
  };
}

/// 服务端允许的最小/最大连接有效期（秒）：1 分钟 ~ 10 年（3650 天）。
const int minNationalFocusAiTtlSeconds = 60;
const int maxNationalFocusAiTtlSeconds = 315360000;

/// 解析并校验用户输入的自定义有效期；非法或越界返回 `null`。
Duration? parseCustomNationalFocusTtl(
  String raw,
  NationalFocusAiCustomTtlUnit unit,
) {
  final value = int.tryParse(raw.trim());
  if (value == null || value <= 0) return null;
  final seconds = value * unit.secondsPerUnit;
  if (seconds < minNationalFocusAiTtlSeconds ||
      seconds > maxNationalFocusAiTtlSeconds) {
    return null;
  }
  return Duration(seconds: seconds);
}

/// 连接级的个人记忆授权，与主权限正交。
///
/// 默认 `none`；主权限为只读时最高只能到 `read`（数据库 CHECK 与 RPC 双重
/// 拦截）。就地调整只影响下一次 MCP 请求，不吊销令牌、不触碰记忆数据。
enum GrantMemoryAccess {
  none,
  read,
  readWrite;

  String get storageValue => switch (this) {
    GrantMemoryAccess.none => 'none',
    GrantMemoryAccess.read => 'read',
    GrantMemoryAccess.readWrite => 'readwrite',
  };

  String get label => switch (this) {
    GrantMemoryAccess.none => '不可访问',
    GrantMemoryAccess.read => '仅读记忆',
    GrantMemoryAccess.readWrite => '可读写记忆',
  };

  /// 只读主权限连接的记忆权限上限。
  bool allowedFor(NationalFocusAiScope scope) =>
      this != GrantMemoryAccess.readWrite ||
      scope == NationalFocusAiScope.readWrite;

  static GrantMemoryAccess fromStorage(String? value) => switch (value) {
    'read' => GrantMemoryAccess.read,
    'readwrite' => GrantMemoryAccess.readWrite,
    _ => GrantMemoryAccess.none,
  };
}

/// 连接租期延长的档位（就地续期，不轮换令牌）。
enum GrantLeaseExtension {
  sevenDays,
  thirtyDays,
  never;

  String get storageValue => switch (this) {
    GrantLeaseExtension.sevenDays => 'seven_days',
    GrantLeaseExtension.thirtyDays => 'thirty_days',
    GrantLeaseExtension.never => 'never',
  };

  String get label => switch (this) {
    GrantLeaseExtension.sevenDays => '+ 7 天',
    GrantLeaseExtension.thirtyDays => '+ 30 天',
    GrantLeaseExtension.never => '永不过期',
  };
}

/// 连接级的国策点亮计划日程权限，与主权限正交。
///
/// 默认 `none`：日程工具不出现在工具清单，服务端返回 403。`busy` 只返回
/// 其他日程的脱敏忙闲窗口；`fullRead` 额外只读完整标题与备注。非点亮计划
/// 永远不可通过 MCP 改写或删除。
enum GrantScheduleAccess {
  none,
  busy,
  fullRead;

  String get storageValue => switch (this) {
    GrantScheduleAccess.none => 'none',
    GrantScheduleAccess.busy => 'lighting_plans_busy',
    GrantScheduleAccess.fullRead => 'lighting_plans_full_read',
  };

  String get label => switch (this) {
    GrantScheduleAccess.none => '不可访问',
    GrantScheduleAccess.busy => '忙闲只读',
    GrantScheduleAccess.fullRead => '完整只读',
  };

  String get description => switch (this) {
    GrantScheduleAccess.none => '该连接看不到也无法安排你的任何日程。',
    GrantScheduleAccess.busy => '可读写点亮计划日程；其他日程只暴露起止与全天，不显示标题与备注。',
    GrantScheduleAccess.fullRead => '可读写点亮计划日程；其他日程可只读完整标题与备注作排程参考，但永远不可改写或删除。',
  };

  static GrantScheduleAccess fromStorage(String? value) => switch (value) {
    'lighting_plans_busy' => GrantScheduleAccess.busy,
    'lighting_plans_full_read' => GrantScheduleAccess.fullRead,
    _ => GrantScheduleAccess.none,
  };
}

class NationalFocusAiGrant {
  const NationalFocusAiGrant({
    required this.id,
    required this.label,
    required this.scope,
    required this.tokenPrefix,
    required this.createdAt,
    this.agentPreset,
    this.expiresAt,
    this.lastUsedAt,
    this.revokedAt,
    this.memoryAccess = GrantMemoryAccess.none,
    this.scheduleAccess = GrantScheduleAccess.none,
    this.allowQueryToken = false,
  });

  final String id;
  final String label;
  final String? agentPreset;
  final NationalFocusAiScope scope;
  final String tokenPrefix;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final DateTime? lastUsedAt;
  final DateTime? revokedAt;
  final GrantMemoryAccess memoryAccess;
  final GrantScheduleAccess scheduleAccess;
  final bool allowQueryToken;

  bool isExpiredAt(DateTime now) {
    final expiry = expiresAt;
    return expiry != null && !expiry.isAfter(now);
  }

  bool isActiveAt(DateTime now) => revokedAt == null && !isExpiredAt(now);

  NationalFocusAiGrant copyWith({
    String? label,
    DateTime? expiresAt,
    DateTime? revokedAt,
    GrantMemoryAccess? memoryAccess,
    GrantScheduleAccess? scheduleAccess,
  }) => NationalFocusAiGrant(
    id: id,
    label: label ?? this.label,
    agentPreset: agentPreset,
    scope: scope,
    tokenPrefix: tokenPrefix,
    createdAt: createdAt,
    expiresAt: expiresAt ?? this.expiresAt,
    lastUsedAt: lastUsedAt,
    revokedAt: revokedAt ?? this.revokedAt,
    memoryAccess: memoryAccess ?? this.memoryAccess,
    scheduleAccess: scheduleAccess ?? this.scheduleAccess,
    allowQueryToken: allowQueryToken,
  );

  factory NationalFocusAiGrant.fromJson(Map<String, dynamic> json) {
    DateTime? optionalDate(String key) {
      final raw = json[key];
      return raw == null ? null : DateTime.parse(raw as String).toUtc();
    }

    return NationalFocusAiGrant(
      id: json['id'] as String,
      label: json['label'] as String,
      agentPreset: json['agent_preset'] as String?,
      scope: NationalFocusAiScope.fromStorage(json['scope'] as String),
      tokenPrefix: json['token_prefix'] as String,
      createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
      expiresAt: optionalDate('expires_at'),
      lastUsedAt: optionalDate('last_used_at'),
      revokedAt: optionalDate('revoked_at'),
      memoryAccess: GrantMemoryAccess.fromStorage(
        json['memory_access'] as String?,
      ),
      scheduleAccess: GrantScheduleAccess.fromStorage(
        json['schedule_access'] as String?,
      ),
      allowQueryToken: json['allow_query_token'] as bool? ?? false,
    );
  }
}

class CreatedNationalFocusAiGrant {
  const CreatedNationalFocusAiGrant({required this.grant, required this.token});

  final NationalFocusAiGrant grant;
  final String token;

  factory CreatedNationalFocusAiGrant.fromJson(Map<String, dynamic> json) =>
      CreatedNationalFocusAiGrant(
        grant: NationalFocusAiGrant.fromJson(json),
        token: json['token'] as String,
      );
}

class NationalFocusAiAuditLog {
  const NationalFocusAiAuditLog({
    required this.id,
    this.grantId,
    required this.grantLabel,
    required this.toolName,
    required this.actionKind,
    required this.summary,
    this.snapshotRevision,
    required this.createdAt,
  });

  final String id;
  final String? grantId;
  final String grantLabel;
  final String toolName;
  final String actionKind;
  final String summary;
  final int? snapshotRevision;
  final DateTime createdAt;

  bool get isWrite => actionKind == 'write';

  factory NationalFocusAiAuditLog.fromJson(Map<String, dynamic> json) =>
      NationalFocusAiAuditLog(
        id: json['id'] as String,
        grantId: json['grant_id'] as String?,
        grantLabel: json['grant_label'] as String,
        toolName: json['tool_name'] as String,
        actionKind: json['action_kind'] as String,
        summary: json['summary'] as String,
        snapshotRevision: (json['snapshot_revision'] as num?)?.toInt(),
        createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
      );
}

class NationalFocusAiAccessError implements Exception {
  const NationalFocusAiAccessError(this.code);

  final String? code;
}
