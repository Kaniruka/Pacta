import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/personal_memory/personal_memory_history_page.dart';
import 'package:pacta/src/personal_memory/personal_memory_repository.dart';

class _FakePersonalMemoryRepository implements PersonalMemoryRepository {
  _FakePersonalMemoryRepository({
    PersonalMemory? initial,
    List<PersonalMemoryHistorySummary>? history,
    List<PersonalMemoryHistoryVersion>? versions,
  }) : memory = initial ?? PersonalMemory.empty,
       history = history ?? const [],
       versions = versions ?? const [];

  PersonalMemory memory;
  bool cached = false;
  List<PersonalMemoryHistorySummary> history;
  List<PersonalMemoryHistoryVersion> versions;
  Object? loadError;
  Object? saveError;
  Object? historyError;
  Object? historyVersionError;
  Object? rollbackError;
  Object? clearError;
  int loadCalls = 0;
  final historyLimits = <int>[];
  final historyVersionCalls = <int>[];
  final rollbackCalls = <(int, int)>[];
  final clearCalls = <int>[];

  @override
  Future<PersonalMemorySnapshot> load() async {
    loadCalls++;
    final error = loadError;
    if (error != null) throw error;
    return PersonalMemorySnapshot(memory: memory, isCached: cached);
  }

  @override
  Future<PersonalMemorySnapshot> save({
    required int expectedRevision,
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  }) async {
    final error = saveError;
    if (error != null) throw error;
    memory = PersonalMemory(
      revision: expectedRevision + 1,
      coreSummary: coreSummary,
      entries: entries,
    );
    return PersonalMemorySnapshot(memory: memory, isCached: false);
  }

  @override
  Future<PersonalMemorySnapshot> rollback({
    required int revision,
    required int expectedRevision,
  }) async {
    rollbackCalls.add((revision, expectedRevision));
    final error = rollbackError;
    if (error != null) throw error;
    PersonalMemoryHistoryVersion? target;
    for (final version in versions) {
      if (version.revision == revision) target = version;
    }
    if (target == null) throw const PersonalMemoryAccessError('22023');
    memory = PersonalMemory(
      revision: expectedRevision + 1,
      updatedAt: DateTime.utc(2026, 12, 6, 12),
      coreSummary: target.memory.coreSummary,
      entries: target.memory.entries,
    );
    history = [
      PersonalMemoryHistorySummary(
        revision: memory.revision,
        source: 'app',
        changeSummary: '从版本 $revision 回退',
        entryCount: memory.entries.length,
        createdAt: DateTime.utc(2026, 12, 6, 12),
      ),
      ...history,
    ];
    return PersonalMemorySnapshot(memory: memory, isCached: false);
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
  Future<PersonalMemoryHistoryVersion> loadHistoryVersion(int revision) async {
    historyVersionCalls.add(revision);
    final error = historyVersionError;
    if (error != null) throw error;
    for (final version in versions) {
      if (version.revision == revision) return version;
    }
    throw const PersonalMemoryAccessError('22023');
  }

  @override
  Future<PersonalMemorySnapshot> clearAll({
    required int expectedRevision,
  }) async {
    clearCalls.add(expectedRevision);
    final error = clearError;
    if (error != null) throw error;
    memory = PersonalMemory.empty;
    return const PersonalMemorySnapshot(
      memory: PersonalMemory.empty,
      isCached: false,
    );
  }
}

PersonalMemory _current({int revision = 5}) => PersonalMemory(
  revision: revision,
  updatedAt: DateTime.utc(2026, 12, 6, 12),
  coreSummary: '当前摘要',
  entries: [
    PersonalMemoryEntry(
      id: 'current-entry',
      title: '当前条目',
      kind: PersonalMemoryKind.pattern,
      whenToRead: '现在',
      content: '当前正文。',
      updatedAt: DateTime.utc(2026, 12, 6, 12),
    ),
  ],
);

PersonalMemoryHistoryVersion _version({
  required int revision,
  String source = 'app',
  String changeSummary = 'App 端更新个人记忆',
  String coreSummary = '',
  List<PersonalMemoryEntry> entries = const [],
  DateTime? createdAt,
}) => PersonalMemoryHistoryVersion(
  memory: PersonalMemory(
    revision: revision,
    updatedAt: createdAt ?? DateTime.utc(2026, 12, 6, 11),
    coreSummary: coreSummary,
    entries: entries,
  ),
  source: source,
  changeSummary: changeSummary,
  createdAt: createdAt ?? DateTime.utc(2026, 12, 6, 11),
);

PersonalMemoryEntry _entry({
  String id = 'entry-1',
  String title = '低能量日',
  PersonalMemoryKind kind = PersonalMemoryKind.constraint,
  String whenToRead = '为低谷日排计划时',
  String content = '只保留最小可行动作。',
}) => PersonalMemoryEntry(
  id: id,
  title: title,
  kind: kind,
  whenToRead: whenToRead,
  content: content,
  updatedAt: DateTime.utc(2026, 12, 6, 10),
);

List<PersonalMemoryHistoryVersion> _defaultHistory() => [
  _version(
    revision: 5,
    source: 'mcp',
    changeSummary: '写入个人记忆（条目 1 条：低能量日）',
    coreSummary: '22:00 后进入低能量，不安排高强度建卡任务。',
    entries: [_entry()],
  ),
  _version(
    revision: 4,
    coreSummary: '早晨精力最好。',
    entries: [_entry(id: 'entry-2', title: '早晨精力最好', content: '把最难的一步放在上午。')],
  ),
];

List<PersonalMemoryHistorySummary> _summariesFrom(
  List<PersonalMemoryHistoryVersion> versions,
) => [
  for (final version in versions)
    PersonalMemoryHistorySummary(
      revision: version.revision,
      source: version.source,
      changeSummary: version.changeSummary,
      entryCount: version.memory.entries.length,
      createdAt: version.createdAt,
    ),
];

/// 历史列表用轻量摘要，预览与回退仍用完整版本；两者从同一组版本派生。
_FakePersonalMemoryRepository _repositoryWithHistory({
  List<PersonalMemoryHistoryVersion>? versions,
  PersonalMemory? initial,
}) {
  final fullVersions = versions ?? const <PersonalMemoryHistoryVersion>[];
  return _FakePersonalMemoryRepository(
    initial: initial ?? _current(),
    history: _summariesFrom(fullVersions),
    versions: fullVersions,
  );
}

void main() {
  Future<void> pumpHistoryPage(
    WidgetTester tester,
    _FakePersonalMemoryRepository repository, {
    Size size = const Size(393, 873),
    Brightness brightness = Brightness.light,
    int expectedRevision = 5,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(brightness),
        home: PersonalMemoryHistoryPage(
          repository: repository,
          expectedRevision: expectedRevision,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('历史列表展示版本号、时间、来源、脱敏变更摘要与条目数', (tester) async {
    final repository = _repositoryWithHistory(versions: _defaultHistory());

    await pumpHistoryPage(tester, repository);

    expect(find.text('历史版本'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('personal-memory-history-list')),
      findsOneWidget,
    );
    expect(find.text('版本 5'), findsOneWidget);
    expect(find.text('版本 4'), findsOneWidget);
    expect(find.text('MCP'), findsOneWidget);
    expect(find.text('App'), findsOneWidget);
    expect(find.textContaining('写入个人记忆'), findsOneWidget);
    expect(find.text('App 端更新个人记忆'), findsOneWidget);
    expect(find.text('1 条'), findsWidgets);
    expect(find.textContaining('2026'), findsWidgets);
    expect(
      find.byKey(const ValueKey('personal-memory-history-version-5')),
      findsOneWidget,
    );
    expect(repository.historyLimits, [15]);
  });

  testWidgets('历史为空时提示还没有版本记录', (tester) async {
    final repository = _repositoryWithHistory();

    await pumpHistoryPage(tester, repository);

    expect(find.textContaining('还没有历史版本'), findsOneWidget);
  });

  testWidgets('离线读取历史被阻断，联网重试后恢复列表', (tester) async {
    final repository = _repositoryWithHistory(versions: _defaultHistory())
      ..historyError = const PersonalMemoryOfflineError();

    await pumpHistoryPage(tester, repository);

    expect(find.textContaining('离线'), findsWidgets);
    expect(
      find.byKey(const ValueKey('personal-memory-history-retry')),
      findsOneWidget,
    );

    repository.historyError = null;
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-retry')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('personal-memory-history-list')),
      findsOneWidget,
    );
    expect(find.text('版本 5'), findsOneWidget);
  });

  testWidgets('点开版本进入只读预览，展示核心摘要与条目正文', (tester) async {
    final repository = _repositoryWithHistory(versions: _defaultHistory());

    await pumpHistoryPage(tester, repository);

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-version-5')),
    );
    await tester.pumpAndSettle();

    expect(repository.historyVersionCalls, [5]);
    expect(
      find.byKey(const ValueKey('personal-memory-history-preview')),
      findsOneWidget,
    );
    expect(find.text('核心摘要'), findsOneWidget);
    expect(find.textContaining('22:00 后进入低能量'), findsOneWidget);
    expect(find.text('低能量日'), findsOneWidget);
    expect(find.text('约束'), findsOneWidget);
    expect(find.text('为低谷日排计划时'), findsOneWidget);
    expect(find.text('只保留最小可行动作。'), findsOneWidget);
    // 只读预览没有编辑与保存入口。
    expect(
      find.byKey(const ValueKey('personal-memory-entry-editor')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('personal-memory-save')), findsNothing);
    expect(
      find.byKey(const ValueKey('personal-memory-history-rollback')),
      findsOneWidget,
    );
  });

  testWidgets('回退需二次确认，成功后生成新版本并刷新历史', (tester) async {
    final repository = _repositoryWithHistory(versions: _defaultHistory());

    await pumpHistoryPage(tester, repository);
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-version-5')),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-rollback')),
    );
    await tester.pumpAndSettle();

    expect(find.text('回退到版本 5？'), findsOneWidget);
    expect(
      find.text('将把该版本的摘要与条目写回，并生成一个新的版本号；不会删除当前内容与其他历史版本。'),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-rollback-confirm')),
    );
    await tester.pumpAndSettle();

    expect(repository.rollbackCalls, [(5, 5)]);
    expect(find.textContaining('已回退到版本 5'), findsOneWidget);
    expect(find.text('版本 6'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('personal-memory-history-preview')),
      findsNothing,
    );
  });

  testWidgets('回退遇到 CAS 冲突时刷新最新内容，再次确认后使用新 revision', (tester) async {
    final repository = _repositoryWithHistory(versions: _defaultHistory())
      ..rollbackError = const PersonalMemoryConflict();

    await pumpHistoryPage(tester, repository);
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-version-5')),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-rollback')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-rollback-confirm')),
    );
    await tester.pumpAndSettle();

    expect(repository.rollbackCalls, [(5, 5)]);
    expect(find.textContaining('内容已在别处更新'), findsOneWidget);

    // 别处已写入新版本，刷新后应使用 revision 9。
    repository
      ..memory = _current(revision: 9)
      ..rollbackError = null;
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-conflict-refresh')),
    );
    await tester.pumpAndSettle();

    expect(repository.loadCalls, greaterThan(0));
    expect(find.textContaining('已刷新最新内容'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-rollback')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-rollback-confirm')),
    );
    await tester.pumpAndSettle();

    expect(repository.rollbackCalls.last, (5, 9));
    expect(find.text('版本 10'), findsOneWidget);
  });

  testWidgets('回退目标已不在最近 15 版历史时给出刷新列表提示', (tester) async {
    final repository = _repositoryWithHistory(versions: _defaultHistory())
      ..rollbackError = const PersonalMemoryAccessError('22023');

    await pumpHistoryPage(tester, repository);
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-version-5')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-rollback')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-rollback-confirm')),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('该版本已不在最近 15 版历史中'), findsOneWidget);
    expect(find.text('低能量日'), findsOneWidget);
  });

  testWidgets('预览离线读取被阻断且不展示回退入口', (tester) async {
    final repository = _repositoryWithHistory(versions: _defaultHistory())
      ..historyVersionError = const PersonalMemoryOfflineError();

    await pumpHistoryPage(tester, repository);
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-version-5')),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('离线'), findsWidgets);
    expect(
      find.byKey(const ValueKey('personal-memory-history-preview-summary')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('personal-memory-history-rollback')),
      findsNothing,
    );
  });

  testWidgets('预览加载后断网，回退被拦下且内容没有变化', (tester) async {
    final repository = _repositoryWithHistory(versions: _defaultHistory());

    await pumpHistoryPage(tester, repository);
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-version-5')),
    );
    await tester.pumpAndSettle();

    repository.rollbackError = const PersonalMemoryOfflineError();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-rollback')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-rollback-confirm')),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('离线'), findsWidgets);
    expect(find.textContaining('没有变化'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('personal-memory-history-preview-summary')),
      findsOneWidget,
    );
  });

  testWidgets('360dp 窄屏与 393x873 长屏、深色主题下无溢出', (tester) async {
    final repository = _repositoryWithHistory(
      versions: [
        ..._defaultHistory(),
        _version(
          revision: 3,
          source: 'mcp',
          changeSummary: '写入个人记忆（条目 12 条：低能量日、早晨精力最好、信息流灰区、阅读条件）',
          coreSummary: '很长的核心摘要 ' * 6,
          entries: [_entry(id: 'entry-3')],
        ),
      ],
    );

    await pumpHistoryPage(
      tester,
      repository,
      size: const Size(393, 873),
      brightness: Brightness.dark,
    );
    expect(
      Theme.of(tester.element(find.byType(PersonalMemoryHistoryPage)))
          .brightness,
      Brightness.dark,
    );
    expect(tester.getRect(find.text('版本 5')).top, lessThan(240));
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-version-5')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
