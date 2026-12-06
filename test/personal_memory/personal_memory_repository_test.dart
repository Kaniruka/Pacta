import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/personal_memory/personal_memory_repository.dart';

class _FakePersonalMemoryRemote implements PersonalMemoryRemote {
  PersonalMemory memory = const PersonalMemory(
    revision: 0,
    coreSummary: '',
    entries: [],
  );
  Object? fetchError;
  Object? writeError;
  Object? rollbackError;
  Object? clearError;
  Object? historyError;
  Object? historyVersionError;
  List<PersonalMemoryHistorySummary> history = const [];
  PersonalMemoryHistoryVersion? historyVersion;
  final writeCalls = <_WriteArgs>[];
  final rollbackCalls = <(int, int)>[];
  final clearCalls = <int>[];
  final historyLimits = <int>[];
  final historyVersionCalls = <int>[];
  int fetchCalls = 0;

  @override
  Future<PersonalMemory> fetch() async {
    fetchCalls++;
    final error = fetchError;
    if (error != null) throw error;
    return memory;
  }

  @override
  Future<int> write({
    required int expectedRevision,
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  }) async {
    writeCalls.add(_WriteArgs(expectedRevision, coreSummary, entries));
    final error = writeError;
    if (error != null) throw error;
    memory = PersonalMemory(
      revision: expectedRevision + 1,
      updatedAt: DateTime.utc(2026, 12, 6, 12),
      coreSummary: coreSummary,
      entries: [
        for (final (index, entry) in entries.indexed)
          PersonalMemoryEntry(
            id: entry.id ?? 'server-id-$index',
            title: entry.title,
            kind: entry.kind,
            whenToRead: entry.whenToRead,
            content: entry.content,
            updatedAt: DateTime.utc(2026, 12, 6, 12),
          ),
      ],
    );
    return memory.revision;
  }

  @override
  Future<int> rollback({
    required int revision,
    required int expectedRevision,
  }) async {
    rollbackCalls.add((revision, expectedRevision));
    final error = rollbackError;
    if (error != null) throw error;
    memory = PersonalMemory(
      revision: expectedRevision + 1,
      updatedAt: DateTime.utc(2026, 12, 6, 12),
      coreSummary: '回退后的摘要',
      entries: [
        PersonalMemoryEntry(
          id: 'entry-0',
          title: '低能量日',
          kind: PersonalMemoryKind.constraint,
          whenToRead: '为低谷日排计划时',
          content: '只保留最小可行动作。',
          updatedAt: DateTime.utc(2026, 12, 6, 8),
        ),
      ],
    );
    return memory.revision;
  }

  @override
  Future<List<PersonalMemoryHistorySummary>> listHistory({
    int limit = 15,
  }) async {
    historyLimits.add(limit);
    final error = historyError;
    if (error != null) throw error;
    return history.take(limit).toList();
  }

  @override
  Future<PersonalMemoryHistoryVersion> readHistoryVersion(int revision) async {
    historyVersionCalls.add(revision);
    final error = historyVersionError;
    if (error != null) throw error;
    final configured = historyVersion;
    if (configured != null) return configured;
    throw const PersonalMemoryAccessError('22023');
  }

  @override
  Future<int> clearAll({required int expectedRevision}) async {
    clearCalls.add(expectedRevision);
    final error = clearError;
    if (error != null) throw error;
    memory = PersonalMemory(
      revision: expectedRevision + 1,
      updatedAt: DateTime.utc(2026, 12, 6, 12),
      coreSummary: '',
      entries: const [],
    );
    return memory.revision;
  }
}

class _WriteArgs {
  const _WriteArgs(this.expectedRevision, this.coreSummary, this.entries);

  final int expectedRevision;
  final String coreSummary;
  final List<PersonalMemoryEntry> entries;
}

PersonalMemory _memory({int revision = 3, int entries = 1}) => PersonalMemory(
  revision: revision,
  updatedAt: DateTime.utc(2026, 12, 6, 9),
  coreSummary: '作息：22:00 后低能量，避免安排高强度任务。',
  entries: [
    for (var index = 0; index < entries; index++)
      PersonalMemoryEntry(
        id: 'entry-$index',
        title: '低能量日',
        kind: PersonalMemoryKind.constraint,
        whenToRead: '为低谷日排计划时',
        content: '只保留最小可行动作。',
        updatedAt: DateTime.utc(2026, 12, 6, 8),
      ),
  ],
);

PersonalMemoryHistoryVersion _historyVersion() => PersonalMemoryHistoryVersion(
  memory: PersonalMemory(
    revision: 5,
    updatedAt: DateTime.utc(2026, 12, 6, 11),
    coreSummary: '回退前摘要',
    entries: [
      PersonalMemoryEntry(
        id: 'entry-0',
        title: '低能量日',
        kind: PersonalMemoryKind.constraint,
        whenToRead: '为低谷日排计划时',
        content: '只保留最小可行动作。',
        updatedAt: DateTime.utc(2026, 12, 6, 10),
      ),
    ],
  ),
  source: 'mcp',
  changeSummary: '写入个人记忆（条目 1 条：低能量日）',
  createdAt: DateTime.utc(2026, 12, 6, 11),
);

List<PersonalMemoryHistorySummary> _historySummaries() => [
  PersonalMemoryHistorySummary(
    revision: 5,
    source: 'mcp',
    changeSummary: '写入个人记忆（条目 1 条：低能量日）',
    entryCount: 1,
    createdAt: DateTime.utc(2026, 12, 6, 11),
  ),
  PersonalMemoryHistorySummary(
    revision: 4,
    source: 'app',
    changeSummary: 'App 端更新个人记忆',
    entryCount: 0,
    createdAt: DateTime.utc(2026, 12, 6, 9),
  ),
];

void main() {
  late InMemoryPersonalMemoryCacheStore cache;
  late _FakePersonalMemoryRemote remote;

  setUp(() {
    cache = InMemoryPersonalMemoryCacheStore();
    remote = _FakePersonalMemoryRemote()
      ..memory = _memory(revision: 3, entries: 2);
  });

  LocalPersonalMemoryRepository repository({String userId = 'user-a'}) =>
      LocalPersonalMemoryRepository(
        userId: userId,
        remote: remote,
        cacheStore: cache,
      );

  test('联网读取返回最新内容并写入本机缓存', () async {
    final loaded = await repository().load();

    expect(loaded.isCached, isFalse);
    expect(loaded.memory.revision, 3);
    expect(loaded.memory.entries, hasLength(2));
    final cached = await cache.load('user-a');
    expect(cached?.revision, 3);
    expect(cached?.coreSummary, contains('低能量'));
  });

  test('网络失败时返回本机只读缓存并标记为缓存内容', () async {
    await repository().load();
    remote.fetchError = const SocketException('offline');

    final offline = await repository().load();

    expect(offline.isCached, isTrue);
    expect(offline.memory.revision, 3);
    expect(offline.memory.entries, hasLength(2));
  });

  test('网络失败且没有缓存时抛出离线错误', () async {
    remote.fetchError = const SocketException('offline');

    await expectLater(
      repository().load(),
      throwsA(isA<PersonalMemoryOfflineError>()),
    );
  });

  test('未知 PostgREST 错误码映射为服务端错误而不是离线', () async {
    remote.fetchError = const PersonalMemoryRemoteError('XX000');

    await expectLater(
      repository().load(),
      throwsA(isA<PersonalMemoryServerError>()),
    );
  });

  test('响应格式异常且没有缓存时抛出服务端错误', () async {
    remote.fetchError = const FormatException('bad payload');

    await expectLater(
      repository().load(),
      throwsA(isA<PersonalMemoryServerError>()),
    );
  });

  test('响应格式异常但有缓存时回退到只读缓存', () async {
    await repository().load();
    remote.fetchError = const FormatException('bad payload');

    final fallback = await repository().load();

    expect(fallback.isCached, isTrue);
    expect(fallback.memory.revision, 3);
    expect(fallback.memory.coreSummary, contains('低能量'));
  });

  test('缓存按用户隔离，读取不到其他账号的记忆', () async {
    await repository(userId: 'user-a').load();

    remote.fetchError = const SocketException('offline');
    await expectLater(
      repository(userId: 'user-b').load(),
      throwsA(isA<PersonalMemoryOfflineError>()),
    );
    expect(await cache.load('user-b'), isNull);
  });

  test('保存携带 expectedMemoryRevision，成功后刷新并更新缓存', () async {
    final saved = await repository().save(
      expectedRevision: 3,
      coreSummary: '新的核心摘要',
      entries: [
        PersonalMemoryEntry(
          id: 'entry-0',
          title: '低能量日',
          kind: PersonalMemoryKind.pattern,
          whenToRead: '为低谷日排计划时',
          content: '只保留最小可行动作。',
        ),
      ],
    );

    expect(remote.writeCalls.single.expectedRevision, 3);
    expect(remote.writeCalls.single.coreSummary, '新的核心摘要');
    expect(saved.isCached, isFalse);
    expect(saved.memory.revision, 4);
    expect((await cache.load('user-a'))?.revision, 4);
  });

  test('PT409 映射为内容冲突，且不覆盖本机缓存', () async {
    await repository().load();
    remote.writeError = const PersonalMemoryRemoteError('PT409');

    await expectLater(
      repository().save(
        expectedRevision: 3,
        coreSummary: '别处已改过的内容',
        entries: const [],
      ),
      throwsA(isA<PersonalMemoryConflict>()),
    );
    expect((await cache.load('user-a'))?.coreSummary, contains('低能量'));
  });

  test('离线保存抛出离线错误，且不改动缓存与提交内容', () async {
    await repository().load();
    remote.writeError = const SocketException('offline');

    await expectLater(
      repository().save(
        expectedRevision: 3,
        coreSummary: '离线时写下的草稿',
        entries: const [],
      ),
      throwsA(isA<PersonalMemoryOfflineError>()),
    );
    expect(remote.writeCalls.single.coreSummary, '离线时写下的草稿');
    expect((await cache.load('user-a'))?.coreSummary, contains('低能量'));
    expect((await cache.load('user-a'))?.coreSummary, isNot(contains('草稿')));
  });

  test('写入遇到未知错误码映射为服务端错误，且不改动缓存', () async {
    await repository().load();
    remote.writeError = const PersonalMemoryRemoteError('XX000');

    await expectLater(
      repository().save(
        expectedRevision: 3,
        coreSummary: '服务端故障时的草稿',
        entries: const [],
      ),
      throwsA(isA<PersonalMemoryServerError>()),
    );
    expect((await cache.load('user-a'))?.coreSummary, contains('低能量'));
  });

  test('错误码映射与文字不泄露原始错误码', () {
    expect(personalMemoryErrorFromCode('PT409'), isA<PersonalMemoryConflict>());
    expect(
      personalMemoryErrorFromCode('42501'),
      isA<PersonalMemoryAccessError>(),
    );
    expect(
      personalMemoryErrorFromCode('PGRST116'),
      isA<PersonalMemoryServerError>(),
    );
    expect(personalMemoryErrorFromCode(null), isA<PersonalMemoryServerError>());
    expect(
      const PersonalMemoryServerError().toString(),
      isNot(contains('PGRST')),
    );
    expect(
      const PersonalMemoryRemoteError('XX000').toString(),
      isNot(contains('XX000')),
    );
  });

  test('停用账号与无效参数映射为可展示的访问错误', () async {
    remote.writeError = const PersonalMemoryRemoteError('42501');
    await expectLater(
      repository().save(
        expectedRevision: 3,
        coreSummary: '',
        entries: const [],
      ),
      throwsA(
        isA<PersonalMemoryAccessError>().having(
          (error) => error.code,
          'code',
          '42501',
        ),
      ),
    );

    remote.writeError = const PersonalMemoryRemoteError('22023');
    await expectLater(
      repository().save(
        expectedRevision: 3,
        coreSummary: '',
        entries: const [],
      ),
      throwsA(
        isA<PersonalMemoryAccessError>().having(
          (error) => error.code,
          'code',
          '22023',
        ),
      ),
    );
  });

  test('离线时回退与清空同样被拦下，不触碰缓存', () async {
    await repository().load();
    remote.rollbackError = const SocketException('offline');
    remote.clearError = const SocketException('offline');

    await expectLater(
      repository().rollback(revision: 2, expectedRevision: 3),
      throwsA(isA<PersonalMemoryOfflineError>()),
    );
    await expectLater(
      repository().clearAll(expectedRevision: 3),
      throwsA(isA<PersonalMemoryOfflineError>()),
    );
    expect((await cache.load('user-a'))?.revision, 3);
  });

  test('联网清空后返回空内容并刷新缓存', () async {
    await repository().load();

    final cleared = await repository().clearAll(expectedRevision: 3);

    expect(remote.clearCalls, [3]);
    expect(cleared.memory.isEmpty, isTrue);
    expect(cleared.memory.revision, 4);
    expect((await cache.load('user-a'))?.isEmpty, isTrue);
  });

  test('历史版本从服务端 JSON 解析 revision、来源、变更摘要与条目', () {
    final version = PersonalMemoryHistoryVersion.fromJson({
      'memory_revision': '5',
      'updated_at': '2026-12-06T11:00:00Z',
      'created_at': '2026-12-06T11:00:00Z',
      'core_summary': '回退前摘要',
      'source': 'mcp',
      'change_summary': '写入个人记忆（条目 1 条：低能量日）',
      'entries': [
        {
          'id': 'entry-0',
          'title': '低能量日',
          'kind': 'constraint',
          'when_to_read': '为低谷日排计划时',
          'content': '只保留最小可行动作。',
          'updated_at': '2026-12-06T10:00:00Z',
        },
      ],
    });

    expect(version.revision, 5);
    expect(version.sourceLabel, 'MCP');
    expect(version.changeSummary, contains('低能量日'));
    expect(version.createdAt, DateTime.utc(2026, 12, 6, 11));
    expect(version.memory.coreSummary, '回退前摘要');
    expect(version.memory.entries.single.title, '低能量日');
    expect(version.memory.entries.single.kind, PersonalMemoryKind.constraint);
  });

  test('历史列表从服务端 JSON 解析 revision、来源、变更摘要、条目数与时间', () {
    final summary = PersonalMemoryHistorySummary.fromJson({
      'memory_revision': '7',
      'updated_at': '2026-12-06T11:00:00Z',
      'created_at': '2026-12-06T11:00:00Z',
      'source': 'mcp',
      'change_summary': '写入个人记忆（条目 1 条：低能量日）',
      'entry_count': 1,
    });

    expect(summary.revision, 7);
    expect(summary.sourceLabel, 'MCP');
    expect(summary.changeSummary, contains('低能量日'));
    expect(summary.entryCount, 1);
    expect(summary.createdAt, DateTime.utc(2026, 12, 6, 11));
  });

  test('历史列表以 15 版上限读取最新在前版本，网络失败直接报离线', () async {
    remote.history = _historySummaries();

    final versions = await repository().listHistory();

    expect(remote.historyLimits, [15]);
    expect(versions.map((version) => version.revision), [5, 4]);
    expect(versions.first.source, 'mcp');
    expect(versions.first.entryCount, 1);
    expect(versions.last.entryCount, 0);

    remote.historyError = const SocketException('offline');
    await expectLater(
      repository().listHistory(),
      throwsA(isA<PersonalMemoryOfflineError>()),
    );
  });

  test('单个历史版本按 revision 读取，版本不存在映射为参数错误', () async {
    remote.historyVersion = _historyVersion();

    final version = await repository().loadHistoryVersion(5);

    expect(remote.historyVersionCalls, [5]);
    expect(version.memory.coreSummary, '回退前摘要');
    expect(version.memory.entries, hasLength(1));

    remote.historyVersionError = const PersonalMemoryRemoteError('22023');
    await expectLater(
      repository().loadHistoryVersion(4),
      throwsA(
        isA<PersonalMemoryAccessError>().having(
          (error) => error.code,
          'code',
          '22023',
        ),
      ),
    );
  });

  test('回退成功返回恢复后的内容并刷新本机缓存', () async {
    await repository().load();

    final restored = await repository().rollback(
      revision: 2,
      expectedRevision: 3,
    );

    expect(remote.rollbackCalls.single, (2, 3));
    expect(restored.isCached, isFalse);
    expect(restored.memory.revision, 4);
    expect(restored.memory.coreSummary, '回退后的摘要');
    expect((await cache.load('user-a'))?.revision, 4);
  });

  test('内容边界常量与条目校验与服务端一致', () {
    expect(personalMemoryCoreSummarySoftLimit, 800);
    expect(personalMemoryCoreSummaryWarnLimit, 1200);
    expect(personalMemoryCoreSummaryHardLimit, 4000);
    expect(personalMemoryEntryTitleMaxLength, 60);
    expect(personalMemoryWhenToReadMaxLength, 160);
    expect(personalMemoryEntryContentMaxLength, 4000);
    expect(personalMemoryMaxEntries, 30);

    final tooLong = '没' * (personalMemoryEntryTitleMaxLength + 1);
    expect(
      PersonalMemoryEntry(
        title: '',
        kind: PersonalMemoryKind.pattern,
        whenToRead: '需要时',
        content: '正文',
      ).validate(),
      isNotNull,
    );
    expect(
      PersonalMemoryEntry(
        title: tooLong,
        kind: PersonalMemoryKind.pattern,
        whenToRead: '需要时',
        content: '正文',
      ).validate(),
      isNotNull,
    );
    expect(
      PersonalMemoryEntry(
        title: '标题',
        kind: PersonalMemoryKind.pattern,
        whenToRead: '需要时',
        content: '正文',
      ).validate(),
      isNull,
    );
  });
}
