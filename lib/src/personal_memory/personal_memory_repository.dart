import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 个人记忆两层结构的长度与数量边界，与服务端校验同源。
///
/// 核心摘要软目标 `<= 800` 字符、超过 `1,200` 字符给出反沉积提示、硬上限
/// `4,000`；单条条目标题 `<= 60`、`when_to_read <= 160`、正文 `<= 4,000`；
/// 每个账号最多 30 条主题条目。
const int personalMemoryCoreSummarySoftLimit = 800;
const int personalMemoryCoreSummaryWarnLimit = 1200;
const int personalMemoryCoreSummaryHardLimit = 4000;
const int personalMemoryEntryTitleMaxLength = 60;
const int personalMemoryWhenToReadMaxLength = 160;
const int personalMemoryEntryContentMaxLength = 4000;
const int personalMemoryMaxEntries = 30;

/// 服务端为每个账号保留的完整历史版本数；回退与清空都写为新 revision。
const int personalMemoryHistoryLimit = 15;

/// 主题条目的轻量语义标签，与服务端 `kind` 枚举一一对应。
enum PersonalMemoryKind {
  constraint,
  pattern,
  phase,
  preference;

  String get storageValue => switch (this) {
    PersonalMemoryKind.constraint => 'constraint',
    PersonalMemoryKind.pattern => 'pattern',
    PersonalMemoryKind.phase => 'phase',
    PersonalMemoryKind.preference => 'preference',
  };

  String get label => switch (this) {
    PersonalMemoryKind.constraint => '约束',
    PersonalMemoryKind.pattern => '模式',
    PersonalMemoryKind.phase => '阶段',
    PersonalMemoryKind.preference => '偏好',
  };

  static PersonalMemoryKind fromStorage(String? value) => switch (value) {
    'constraint' => PersonalMemoryKind.constraint,
    'pattern' => PersonalMemoryKind.pattern,
    'phase' => PersonalMemoryKind.phase,
    _ => PersonalMemoryKind.preference,
  };
}

/// 一条主题记忆条目。
///
/// 写入时 [id] 为 null 表示新建，由服务端分配稳定 UUID；编辑现有条目时保留
/// 服务端 id。除写作边界外不携带任何额外字段。
class PersonalMemoryEntry {
  const PersonalMemoryEntry({
    this.id,
    required this.title,
    required this.kind,
    required this.whenToRead,
    required this.content,
    this.updatedAt,
  });

  final String? id;
  final String title;
  final PersonalMemoryKind kind;
  final String whenToRead;
  final String content;
  final DateTime? updatedAt;

  /// 返回面向用户的第一条校验失败文案；通过返回 null。
  String? validate() {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) return '请填写条目标题。';
    if (trimmedTitle.length > personalMemoryEntryTitleMaxLength) {
      return '条目标题不能超过 $personalMemoryEntryTitleMaxLength 字。';
    }
    if (whenToRead.trim().isEmpty) return '请填写阅读触发场景。';
    if (whenToRead.trim().length > personalMemoryWhenToReadMaxLength) {
      return '阅读触发场景不能超过 $personalMemoryWhenToReadMaxLength 字。';
    }
    if (content.trim().isEmpty) return '请填写条目正文。';
    if (content.trim().length > personalMemoryEntryContentMaxLength) {
      return '条目正文不能超过 $personalMemoryEntryContentMaxLength 字。';
    }
    return null;
  }

  PersonalMemoryEntry copyWith({
    String? id,
    String? title,
    PersonalMemoryKind? kind,
    String? whenToRead,
    String? content,
    DateTime? updatedAt,
  }) => PersonalMemoryEntry(
    id: id ?? this.id,
    title: title ?? this.title,
    kind: kind ?? this.kind,
    whenToRead: whenToRead ?? this.whenToRead,
    content: content ?? this.content,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toWriteJson() => {
    'id': id,
    'title': title,
    'kind': kind.storageValue,
    'when_to_read': whenToRead,
    'content': content,
  };

  factory PersonalMemoryEntry.fromJson(Map<String, dynamic> json) =>
      PersonalMemoryEntry(
        id: json['id'] as String?,
        title: (json['title'] as String? ?? '').trim(),
        kind: PersonalMemoryKind.fromStorage(json['kind'] as String?),
        whenToRead: (json['when_to_read'] as String? ?? '').trim(),
        content: json['content'] as String? ?? '',
        updatedAt: parsePersonalMemoryTime(json['updated_at']),
      );
}

/// 解析服务端时间戳：接受字符串或 null，失败返回 null。
DateTime? parsePersonalMemoryTime(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toUtc();
}

/// 一次完整读取到的个人记忆（账号级，含统一 revision）。
class PersonalMemory {
  const PersonalMemory({
    required this.revision,
    required this.coreSummary,
    required this.entries,
    this.updatedAt,
  });

  static const empty = PersonalMemory(
    revision: 0,
    coreSummary: '',
    entries: [],
  );

  final int revision;
  final String coreSummary;
  final List<PersonalMemoryEntry> entries;
  final DateTime? updatedAt;

  bool get isEmpty => coreSummary.trim().isEmpty && entries.isEmpty;

  factory PersonalMemory.fromJson(Object? value) {
    if (value is! Map) return empty;
    final json = Map<String, dynamic>.from(value);
    final rawEntries = json['entries'];
    return PersonalMemory(
      revision: parsePersonalMemoryRevision(json['memory_revision']),
      coreSummary: json['core_summary'] as String? ?? '',
      updatedAt: parsePersonalMemoryTime(json['updated_at']),
      entries: [
        if (rawEntries is List)
          for (final row in rawEntries)
            if (row is Map)
              PersonalMemoryEntry.fromJson(Map<String, dynamic>.from(row)),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'memory_revision': revision,
    'core_summary': coreSummary,
    'updated_at': updatedAt?.toUtc().toIso8601String(),
    'entries': [
      for (final entry in entries)
        {
          'id': entry.id,
          'title': entry.title,
          'kind': entry.kind.storageValue,
          'when_to_read': entry.whenToRead,
          'content': entry.content,
          'updated_at': entry.updatedAt?.toUtc().toIso8601String(),
        },
    ],
  };
}

/// revision 可能是 JSON number 或 PostgreSQL bigint 的字符串形态。
int parsePersonalMemoryRevision(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

/// 200 的成功读取，附带内容是否来自本机只读缓存。
class PersonalMemorySnapshot {
  const PersonalMemorySnapshot({required this.memory, required this.isCached});

  final PersonalMemory memory;

  /// true 表示云端读取失败，展示的是上一次成功拉取的只读缓存。
  final bool isCached;
}

/// 一份历史版本：完整内容 + 写入来源与脱敏变更摘要。
///
/// 历史由服务端在每次实质写入后归档，单账号只保留最近 15 版；App 端只读，
/// 回退会把选定版本写成新的 revision，不删除任何历史。
class PersonalMemoryHistoryVersion {
  const PersonalMemoryHistoryVersion({
    required this.memory,
    required this.source,
    required this.changeSummary,
    this.createdAt,
  });

  factory PersonalMemoryHistoryVersion.fromJson(Object? value) {
    final json = value is Map
        ? Map<String, dynamic>.from(value)
        : const <String, dynamic>{};
    return PersonalMemoryHistoryVersion(
      memory: PersonalMemory.fromJson(json),
      source: (json['source'] as String? ?? 'app').trim(),
      changeSummary: (json['change_summary'] as String? ?? '').trim(),
      createdAt:
          parsePersonalMemoryTime(json['created_at']) ??
          parsePersonalMemoryTime(json['updated_at']),
    );
  }

  final PersonalMemory memory;

  /// 写入来源：`app` 或 `mcp`。
  final String source;

  /// 服务端生成的脱敏摘要，不含核心摘要与条目正文。
  final String changeSummary;

  final DateTime? createdAt;

  int get revision => memory.revision;

  /// 历史行的来源标签；未知值回退为 App，避免界面出现空标签。
  String get sourceLabel => source == 'mcp' ? 'MCP' : 'App';
}

/// 网络不可用时的领域错误：读取无缓存、保存 / 回退 / 清空一律在调用云端
/// 之前抛出，且不触碰本机缓存与调用方草稿。
class PersonalMemoryOfflineError implements Exception {
  const PersonalMemoryOfflineError();

  @override
  String toString() => '当前处于离线状态，个人记忆只能查看本机缓存。';
}

/// 服务端 `memory_changed`（PT409）：已有更新版本，调用方应刷新后重试。
class PersonalMemoryConflict implements Exception {
  const PersonalMemoryConflict();

  @override
  String toString() => '内容已在别处更新，请刷新后重试。';
}

/// 停用账号、越权组合或非法参数等带 SQLSTATE 的拒绝。
class PersonalMemoryAccessError implements Exception {
  const PersonalMemoryAccessError(this.code);

  final String? code;
}

/// PostgREST 层返回的错误码（服务端 SQLSTATE 原样透出）。
class PersonalMemoryRemoteError implements Exception {
  const PersonalMemoryRemoteError(this.code);

  final String? code;

  @override
  String toString() => '个人记忆服务拒绝了本次请求（$code）。';
}

/// 云端个人记忆读写面。生产实现走 owner-scoped RPC；测试注入替身。
abstract interface class PersonalMemoryRemote {
  Future<PersonalMemory> fetch();

  /// 整批写入后的完整期望条目集合；返回新 revision。
  Future<int> write({
    required int expectedRevision,
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  });

  /// 把历史版本写成新 revision；返回新 revision。
  Future<int> rollback({required int revision, required int expectedRevision});

  /// 清空全部内容并生成新 revision；返回新 revision。
  Future<int> clearAll({required int expectedRevision});

  /// 最近最多 15 份历史版本，最新在前；历史只读且需要联网。
  Future<List<PersonalMemoryHistoryVersion>> listHistory({
    int limit = personalMemoryHistoryLimit,
  });

  /// 单个历史版本（预览前核对）；不存在或不属于当前用户时抛 22023。
  Future<PersonalMemoryHistoryVersion> readHistoryVersion(int revision);
}

/// 没有配置 Supabase 时的占位实现：读取视为离线，写入不可用。
class UnavailablePersonalMemoryRemote implements PersonalMemoryRemote {
  const UnavailablePersonalMemoryRemote();

  @override
  Future<PersonalMemory> fetch() async =>
      throw const PersonalMemoryOfflineError();

  @override
  Future<int> write({
    required int expectedRevision,
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  }) async => throw const PersonalMemoryOfflineError();

  @override
  Future<int> rollback({
    required int revision,
    required int expectedRevision,
  }) async => throw const PersonalMemoryOfflineError();

  @override
  Future<int> clearAll({required int expectedRevision}) async =>
      throw const PersonalMemoryOfflineError();

  @override
  Future<List<PersonalMemoryHistoryVersion>> listHistory({
    int limit = personalMemoryHistoryLimit,
  }) async => throw const PersonalMemoryOfflineError();

  @override
  Future<PersonalMemoryHistoryVersion> readHistoryVersion(int revision) async =>
      throw const PersonalMemoryOfflineError();
}

/// 通过 owner-scoped RPC 读写调用者自己的个人记忆；表本身不给客户端直连。
class SupabasePersonalMemoryRemote implements PersonalMemoryRemote {
  const SupabasePersonalMemoryRemote({
    required this.client,
    required this.userId,
  });

  final SupabaseClient client;
  final String userId;

  void _assertCurrentUser() {
    if (client.auth.currentUser?.id != userId) {
      throw StateError('当前登录用户已变化，请重新打开个人记忆页。');
    }
  }

  @override
  Future<PersonalMemory> fetch() async {
    _assertCurrentUser();
    try {
      final result = await client.rpc('read_personal_memory');
      if (result is! Map) throw const FormatException();
      return PersonalMemory.fromJson(result);
    } on PostgrestException catch (error) {
      throw personalMemoryErrorFromCode(error.code);
    }
  }

  @override
  Future<int> write({
    required int expectedRevision,
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  }) async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'write_personal_memory',
        params: {
          'p_expected_memory_revision': expectedRevision,
          'p_core_summary': coreSummary,
          'p_entries': [for (final entry in entries) entry.toWriteJson()],
        },
      );
      if (result is! Map) throw const FormatException();
      return parsePersonalMemoryRevision(
        Map<String, dynamic>.from(result)['memory_revision'],
      );
    } on PostgrestException catch (error) {
      throw personalMemoryErrorFromCode(error.code);
    }
  }

  @override
  Future<int> rollback({
    required int revision,
    required int expectedRevision,
  }) async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'rollback_personal_memory',
        params: {
          'p_revision': revision,
          'p_expected_memory_revision': expectedRevision,
        },
      );
      if (result is! Map) throw const FormatException();
      return parsePersonalMemoryRevision(
        Map<String, dynamic>.from(result)['memory_revision'],
      );
    } on PostgrestException catch (error) {
      throw personalMemoryErrorFromCode(error.code);
    }
  }

  @override
  Future<int> clearAll({required int expectedRevision}) async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'clear_personal_memory',
        params: {'p_expected_memory_revision': expectedRevision},
      );
      if (result is! Map) throw const FormatException();
      return parsePersonalMemoryRevision(
        Map<String, dynamic>.from(result)['memory_revision'],
      );
    } on PostgrestException catch (error) {
      throw personalMemoryErrorFromCode(error.code);
    }
  }

  @override
  Future<List<PersonalMemoryHistoryVersion>> listHistory({
    int limit = personalMemoryHistoryLimit,
  }) async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'read_personal_memory_history',
        params: {'p_limit': limit},
      );
      if (result is! List) throw const FormatException();
      return [
        for (final row in result) PersonalMemoryHistoryVersion.fromJson(row),
      ];
    } on PostgrestException catch (error) {
      throw personalMemoryErrorFromCode(error.code);
    }
  }

  @override
  Future<PersonalMemoryHistoryVersion> readHistoryVersion(int revision) async {
    _assertCurrentUser();
    try {
      final result = await client.rpc(
        'read_personal_memory_history_version',
        params: {'p_revision': revision},
      );
      if (result is! Map) throw const FormatException();
      return PersonalMemoryHistoryVersion.fromJson(
        Map<String, dynamic>.from(result),
      );
    } on PostgrestException catch (error) {
      throw personalMemoryErrorFromCode(error.code);
    }
  }
}

/// 把 PostgREST 错误码映射为仓储层错误类型。
///
/// `PT409` 是 CAS 冲突；`42501` / `PT403` / `22023` 是停用、越权与非法参数；
/// 其余一律按远端不可用处理（网络、部署缺失、服务端异常）。
Object personalMemoryErrorFromCode(String? code) {
  final normalized = code?.trim().toUpperCase();
  return switch (normalized) {
    'PT409' => const PersonalMemoryConflict(),
    '42501' || 'PT403' || '22023' => PersonalMemoryAccessError(normalized),
    _ => const PersonalMemoryOfflineError(),
  };
}

/// 本机只读缓存：按用户隔离的一份 JSON。
abstract interface class PersonalMemoryCacheStore {
  Future<PersonalMemory?> load(String userId);

  Future<void> save(String userId, PersonalMemory memory);

  Future<void> clear(String userId);

  /// 仍留有缓存的用户，供账号清除时枚举。
  Future<List<String>> userIds();
}

/// SharedPreferences 实现：与自动上传队列同样的 per-user 键与语义。
///
/// 个人记忆缓存刻意不进入 Drift 业务表，因此也永远不会被 Cloud Data
/// Snapshot 或「重置所有记录」带走。
class SharedPreferencesPersonalMemoryCacheStore
    implements PersonalMemoryCacheStore {
  const SharedPreferencesPersonalMemoryCacheStore({
    this.preferencesLoader = SharedPreferences.getInstance,
  });

  final Future<SharedPreferences> Function() preferencesLoader;

  static const _prefix = 'pacta.device.personal_memory.';

  String _key(String userId) => '$_prefix$userId';

  @override
  Future<PersonalMemory?> load(String userId) async {
    final preferences = await preferencesLoader();
    await preferences.reload();
    final encoded = preferences.getString(_key(userId));
    if (encoded == null) return null;
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map) return null;
      return PersonalMemory.fromJson(decoded);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> save(String userId, PersonalMemory memory) async {
    final preferences = await preferencesLoader();
    final saved = await preferences.setString(
      _key(userId),
      jsonEncode(memory.toJson()),
    );
    if (!saved) throw StateError('本机个人记忆缓存未保存，请重试。');
  }

  @override
  Future<void> clear(String userId) async {
    final preferences = await preferencesLoader();
    await preferences.remove(_key(userId));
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
class InMemoryPersonalMemoryCacheStore implements PersonalMemoryCacheStore {
  final Map<String, PersonalMemory> memories = {};
  Object? failure;

  @override
  Future<PersonalMemory?> load(String userId) async {
    _throwIfFailing();
    return memories[userId];
  }

  @override
  Future<void> save(String userId, PersonalMemory memory) async {
    _throwIfFailing();
    memories[userId] = memory;
  }

  @override
  Future<void> clear(String userId) async {
    _throwIfFailing();
    memories.remove(userId);
  }

  @override
  Future<List<String>> userIds() async {
    _throwIfFailing();
    return memories.keys.toList();
  }

  void _throwIfFailing() {
    final error = failure;
    if (error != null) throw error;
  }
}

/// 个人记忆的读取与受控写入：读可回落只读缓存，写必须联网。
abstract interface class PersonalMemoryRepository {
  /// 联网读取并刷新缓存；网络失败时返回上一次成功拉取的缓存（isCached）。
  Future<PersonalMemorySnapshot> load();

  /// 原子保存完整条目集合；携带 CAS revision。离线或冲突不触碰缓存。
  Future<PersonalMemorySnapshot> save({
    required int expectedRevision,
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  });

  Future<PersonalMemorySnapshot> rollback({
    required int revision,
    required int expectedRevision,
  });

  Future<PersonalMemorySnapshot> clearAll({required int expectedRevision});

  /// 最近最多 15 份历史版本（最新在前）；历史不落本机缓存，离线直报错误。
  Future<List<PersonalMemoryHistoryVersion>> listHistory({
    int limit = personalMemoryHistoryLimit,
  });

  /// 读取单个历史版本用于只读预览；需要联网，删除或裁剪后抛 22023。
  Future<PersonalMemoryHistoryVersion> loadHistoryVersion(int revision);
}

class UnavailablePersonalMemoryRepository implements PersonalMemoryRepository {
  const UnavailablePersonalMemoryRepository();

  @override
  Future<PersonalMemorySnapshot> load() async =>
      throw const PersonalMemoryOfflineError();

  @override
  Future<PersonalMemorySnapshot> save({
    required int expectedRevision,
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  }) async => throw const PersonalMemoryOfflineError();

  @override
  Future<PersonalMemorySnapshot> rollback({
    required int revision,
    required int expectedRevision,
  }) async => throw const PersonalMemoryOfflineError();

  @override
  Future<PersonalMemorySnapshot> clearAll({
    required int expectedRevision,
  }) async => throw const PersonalMemoryOfflineError();

  @override
  Future<List<PersonalMemoryHistoryVersion>> listHistory({
    int limit = personalMemoryHistoryLimit,
  }) async => throw const PersonalMemoryOfflineError();

  @override
  Future<PersonalMemoryHistoryVersion> loadHistoryVersion(int revision) async =>
      throw const PersonalMemoryOfflineError();
}

class LocalPersonalMemoryRepository implements PersonalMemoryRepository {
  LocalPersonalMemoryRepository({
    required this.userId,
    required this.remote,
    required this.cacheStore,
  });

  final String userId;
  final PersonalMemoryRemote remote;
  final PersonalMemoryCacheStore cacheStore;

  @override
  Future<PersonalMemorySnapshot> load() async {
    try {
      final memory = await remote.fetch();
      await _cache(memory);
      return PersonalMemorySnapshot(memory: memory, isCached: false);
    } on PersonalMemoryAccessError {
      rethrow;
    } on PersonalMemoryConflict {
      rethrow;
    } on PersonalMemoryRemoteError catch (error) {
      throw personalMemoryErrorFromCode(error.code);
    } on Object {
      final cached = await cacheStore.load(userId);
      if (cached == null) throw const PersonalMemoryOfflineError();
      return PersonalMemorySnapshot(memory: cached, isCached: true);
    }
  }

  @override
  Future<PersonalMemorySnapshot> save({
    required int expectedRevision,
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  }) => _write(
    () => remote.write(
      expectedRevision: expectedRevision,
      coreSummary: coreSummary,
      entries: entries,
    ),
  );

  @override
  Future<PersonalMemorySnapshot> rollback({
    required int revision,
    required int expectedRevision,
  }) => _write(
    () =>
        remote.rollback(revision: revision, expectedRevision: expectedRevision),
  );

  @override
  Future<PersonalMemorySnapshot> clearAll({required int expectedRevision}) =>
      _write(() => remote.clearAll(expectedRevision: expectedRevision));

  @override
  Future<List<PersonalMemoryHistoryVersion>> listHistory({
    int limit = personalMemoryHistoryLimit,
  }) async {
    try {
      return await remote.listHistory(limit: limit);
    } on PersonalMemoryAccessError {
      rethrow;
    } on PersonalMemoryConflict {
      rethrow;
    } on PersonalMemoryRemoteError catch (error) {
      throw personalMemoryErrorFromCode(error.code);
    } on Object {
      throw const PersonalMemoryOfflineError();
    }
  }

  @override
  Future<PersonalMemoryHistoryVersion> loadHistoryVersion(int revision) async {
    try {
      return await remote.readHistoryVersion(revision);
    } on PersonalMemoryAccessError {
      rethrow;
    } on PersonalMemoryConflict {
      rethrow;
    } on PersonalMemoryRemoteError catch (error) {
      throw personalMemoryErrorFromCode(error.code);
    } on Object {
      throw const PersonalMemoryOfflineError();
    }
  }

  /// 所有写入共用：成功后再刷新一次云端内容并更新缓存；任何失败都原样
  /// 上抛，不把草稿或旧缓存改成半新状态。
  Future<PersonalMemorySnapshot> _write(Future<int> Function() write) async {
    try {
      await write();
    } on PersonalMemoryConflict {
      rethrow;
    } on PersonalMemoryAccessError {
      rethrow;
    } on PersonalMemoryRemoteError catch (error) {
      throw personalMemoryErrorFromCode(error.code);
    } on Object {
      throw const PersonalMemoryOfflineError();
    }
    final memory = await remote.fetch();
    await _cache(memory);
    return PersonalMemorySnapshot(memory: memory, isCached: false);
  }

  Future<void> _cache(PersonalMemory memory) async {
    try {
      await cacheStore.save(userId, memory);
    } on Object {
      // 缓存是只读副本：写失败不影响本次读写结果，下次成功读取时再补写。
    }
  }
}
