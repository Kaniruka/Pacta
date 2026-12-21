import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/personal_memory/personal_memory_history_page.dart';
import 'package:pacta/src/personal_memory/personal_memory_page.dart';
import 'package:pacta/src/personal_memory/personal_memory_repository.dart';
import 'package:pacta/src/ui/pacta_expressive_loading_indicator.dart';

import '../support/button_visual_geometry.dart';
import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';

class _FakePersonalMemoryRepository implements PersonalMemoryRepository {
  _FakePersonalMemoryRepository({PersonalMemory? initial})
    : memory = initial ?? PersonalMemory.empty;

  PersonalMemory memory;
  bool cached = false;
  Object? loadError;
  Object? saveError;
  Object? clearError;
  Object? historyError;
  Object? historyVersionError;
  List<PersonalMemoryHistorySummary> history = const [];
  PersonalMemoryHistoryVersion? historyVersion;
  int loadCalls = 0;
  Completer<void>? loadGate;
  Completer<void>? historyGate;
  final saveCalls = <_SaveArgs>[];
  final clearCalls = <int>[];
  final rollbackCalls = <(int, int)>[];
  final historyLimits = <int>[];
  final historyVersionCalls = <int>[];

  @override
  Future<PersonalMemorySnapshot> load() async {
    loadCalls++;
    final gate = loadGate;
    if (gate != null && !gate.isCompleted) await gate.future;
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
    saveCalls.add(_SaveArgs(expectedRevision, coreSummary, entries));
    final error = saveError;
    if (error != null) throw error;
    memory = PersonalMemory(
      revision: expectedRevision + 1,
      updatedAt: DateTime.utc(2026, 12, 6, 12),
      coreSummary: coreSummary,
      entries: [
        for (final (index, entry) in entries.indexed)
          entry.copyWith(id: entry.id ?? 'server-$index'),
      ],
    );
    return PersonalMemorySnapshot(memory: memory, isCached: false);
  }

  @override
  Future<PersonalMemorySnapshot> rollback({
    required int revision,
    required int expectedRevision,
  }) async {
    rollbackCalls.add((revision, expectedRevision));
    return PersonalMemorySnapshot(memory: memory, isCached: false);
  }

  @override
  Future<List<PersonalMemoryHistorySummary>> listHistory({
    int limit = 15,
  }) async {
    historyLimits.add(limit);
    final gate = historyGate;
    if (gate != null && !gate.isCompleted) await gate.future;
    final error = historyError;
    if (error != null) throw error;
    return history.take(limit).toList();
  }

  @override
  Future<PersonalMemoryHistoryVersion> loadHistoryVersion(int revision) async {
    historyVersionCalls.add(revision);
    final error = historyVersionError;
    if (error != null) throw error;
    final configured = historyVersion;
    if (configured != null) return configured;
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

class _SaveArgs {
  const _SaveArgs(this.expectedRevision, this.coreSummary, this.entries);

  final int expectedRevision;
  final String coreSummary;
  final List<PersonalMemoryEntry> entries;
}

PersonalMemory _populated({int revision = 4, int extraEntries = 0}) =>
    PersonalMemory(
      revision: revision,
      updatedAt: DateTime.utc(2026, 12, 6, 9),
      coreSummary: '22:00 后进入低能量，不安排高强度建卡任务。',
      entries: [
        PersonalMemoryEntry(
          id: 'entry-1',
          title: '低能量日',
          kind: PersonalMemoryKind.constraint,
          whenToRead: '为低谷日排计划时',
          content: '只保留最小可行动作。',
          updatedAt: DateTime.utc(2026, 12, 6, 8),
        ),
        PersonalMemoryEntry(
          id: 'entry-2',
          title: '早晨精力最好',
          kind: PersonalMemoryKind.pattern,
          whenToRead: '安排深度任务时',
          content: '把最难的一步放在上午。',
          updatedAt: DateTime.utc(2026, 12, 5, 8),
        ),
        for (var index = 0; index < extraEntries; index++)
          PersonalMemoryEntry(
            id: 'extra-$index',
            title: '范围条目 $index',
            kind: PersonalMemoryKind.preference,
            whenToRead: '需要时',
            content: '正文 $index。',
            updatedAt: DateTime.utc(2026, 12, 4, 8),
          ),
      ],
    );

void main() {
  final clipboardWrites = <String>[];

  setUp(() {
    clipboardWrites.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardWrites.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pumpPage(
    WidgetTester tester,
    _FakePersonalMemoryRepository repository, {
    Size size = const Size(393, 873),
    Brightness brightness = Brightness.light,
    List<String>? writableMemoryGrantLabels,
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
        home: PersonalMemoryPage(
          repository: repository,
          writableMemoryGrantLabels: writableMemoryGrantLabels,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('空态主推一键复制 AI 梳理引导语，并提供手动新建入口', (tester) async {
    final repository = _FakePersonalMemoryRepository();

    await pumpPage(
      tester,
      repository,
      writableMemoryGrantLabels: const ['Antigravity'],
    );

    expect(find.text('个人记忆'), findsWidgets);
    expect(find.text('还没有个人记忆'), findsOneWidget);
    expect(find.text('Antigravity 已开启「可读写记忆」，复制后直接粘贴对话即可开始梳理'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('personal-memory-copy-prompt')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('personal-memory-manual-create')),
      findsOneWidget,
    );

    final copyFinder = find.byKey(
      const ValueKey('personal-memory-copy-prompt'),
    );
    final createFinder = find.byKey(
      const ValueKey('personal-memory-manual-create'),
    );
    final copyVisualRect = buttonVisualRect(tester, copyFinder);
    final createVisualRect = buttonVisualRect(tester, createFinder);
    final copyTapRect = buttonTapTargetRect(tester, copyFinder);
    final createTapRect = buttonTapTargetRect(tester, createFinder);
    expect(
      createVisualRect.top - copyVisualRect.bottom,
      moreOrLessEquals(PactaSpacing.verticalButtonGroupGap, epsilon: 0.01),
      reason: '空态两颗竖排按钮同组，真实视觉空白为 8dp',
    );
    expect(
      createTapRect.top - copyTapRect.bottom,
      moreOrLessEquals(0, epsilon: 0.01),
      reason: '48dp 命中盒紧邻相接，不重叠',
    );
    expectDefaultButtonGeometry(tester, copyFinder);
    expectDefaultButtonGeometry(tester, createFinder);

    await tester.tap(find.byKey(const ValueKey('personal-memory-copy-prompt')));
    await tester.pumpAndSettle();
    expect(clipboardWrites, hasLength(1));
    expect(clipboardWrites.single, isNot(contains('开放能力')));
    expect(clipboardWrites.single, contains('personal-memory'));
    expect(clipboardWrites.single, contains('个人记忆'));
    expect(clipboardWrites.single, contains('梳理'));
    expect(clipboardWrites.single, contains('grill'));
    expect(find.text('已复制引导语'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-manual-create')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('personal-memory-entry-editor')),
      findsOneWidget,
    );
    expect(find.text('新建记忆条目'), findsOneWidget);
  });

  testWidgets('空态在无任何可读写记忆连接时给出前置开启提醒', (tester) async {
    final repository = _FakePersonalMemoryRepository();

    await pumpPage(tester, repository, writableMemoryGrantLabels: const []);

    expect(find.text('尚无连接开启「可读写记忆」，请先在「开放能力」中调整权限'), findsOneWidget);
  });

  testWidgets('有内容态展示核心摘要与条目元数据，顶栏说明隐私与数据流向', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated());

    await pumpPage(tester, repository);

    expect(find.text('核心摘要'), findsOneWidget);
    expect(find.textContaining('22:00 后进入低能量'), findsOneWidget);
    expect(find.text('低能量日'), findsOneWidget);
    expect(find.text('约束'), findsOneWidget);
    expect(find.text('为低谷日排计划时'), findsOneWidget);
    expect(find.text('主题记忆'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('personal-memory-entry-row-entry-1')),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.info_outline));
    await tester.pumpAndSettle();
    expect(find.textContaining('云端'), findsOneWidget);
    expect(find.textContaining('第三方'), findsOneWidget);
  });

  testWidgets('编辑核心摘要带字数计数，超过硬上限时阻止保存', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated());

    await pumpPage(tester, repository);

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-core-summary')),
    );
    await tester.pumpAndSettle();
    final field = find.byKey(
      const ValueKey('personal-memory-core-summary-field'),
    );
    expect(
      tester.widget<TextField>(field).maxLength,
      personalMemoryCoreSummaryHardLimit,
    );
    expect(find.byKey(const ValueKey('personal-memory-save')), findsOneWidget);
    expect(find.byTooltip('保存核心摘要'), findsNothing);
    expect(
      find.byKey(const ValueKey('personal-memory-core-summary-count')),
      findsOneWidget,
    );

    await tester.enterText(field, '新的核心摘要');
    await tester.pumpAndSettle();
    expect(
      find.text('${'新的核心摘要'.length} / $personalMemoryCoreSummaryHardLimit'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('personal-memory-save')));
    await tester.pumpAndSettle();

    expect(repository.saveCalls, hasLength(1));
    expect(repository.saveCalls.single.expectedRevision, 4);
    expect(repository.saveCalls.single.coreSummary, '新的核心摘要');
    expect(repository.saveCalls.single.entries, hasLength(2));
  });

  testWidgets('核心摘要计数唯一并按 trim 长度联动软硬上限配色', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated());

    await pumpPage(tester, repository);
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-core-summary')),
    );
    await tester.pumpAndSettle();
    final field = find.byKey(
      const ValueKey('personal-memory-core-summary-field'),
    );
    final counter = find.byKey(
      const ValueKey('personal-memory-core-summary-count'),
    );
    final colors = Theme.of(tester.element(field)).colorScheme;

    await tester.enterText(
      field,
      'a' * (personalMemoryCoreSummarySoftLimit + 1),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(counter).data,
      '${personalMemoryCoreSummarySoftLimit + 1} / $personalMemoryCoreSummaryHardLimit',
    );
    expect(tester.widget<Text>(counter).style?.color, colors.primary);

    await tester.enterText(
      field,
      'a' * (personalMemoryCoreSummaryWarnLimit + 1),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(counter).style?.color, colors.tertiary);

    tester.widget<TextField>(field).controller?.text =
        'a' * (personalMemoryCoreSummaryHardLimit + 1);
    await tester.pump();
    expect(tester.widget<Text>(counter).style?.color, colors.error);
  });

  testWidgets('新增、编辑与删除条目都走同一批完整集合保存', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated());

    await pumpPage(tester, repository);

    // 新增
    await tester.tap(find.byKey(const ValueKey('personal-memory-add-entry')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('personal-memory-entry-title')),
      '信息流灰区',
    );
    await tester.tap(find.text('偏好'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('personal-memory-entry-when')),
      '刷短视频前',
    );
    await tester.enterText(
      find.byKey(const ValueKey('personal-memory-entry-content')),
      '超过 30 分钟就停止。',
    );
    await tester.tap(find.byKey(const ValueKey('personal-memory-entry-save')));
    await tester.pumpAndSettle();

    expect(repository.saveCalls.last.entries, hasLength(3));
    expect(repository.saveCalls.last.entries.last.id, isNull);
    expect(
      repository.saveCalls.last.entries.last.kind,
      PersonalMemoryKind.preference,
    );

    // 编辑第二条
    await tester.tap(find.text('早晨精力最好'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('personal-memory-entry-title')),
      '早晨精力最好（更新）',
    );
    await tester.tap(find.byKey(const ValueKey('personal-memory-entry-save')));
    await tester.pumpAndSettle();
    expect(repository.saveCalls.last.entries, hasLength(3));
    expect(
      repository.saveCalls.last.entries.map((entry) => entry.title),
      contains('早晨精力最好（更新）'),
    );

    // 删除「低能量日」
    await tester.tap(find.text('低能量日'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-entry-delete')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();
    expect(repository.saveCalls.last.entries, hasLength(2));
    expect(
      repository.saveCalls.last.entries.map((entry) => entry.id),
      isNot(contains('entry-1')),
    );
  });

  testWidgets('离线删除失败时编辑页保留并提示删除需要联网', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated())
      ..saveError = const PersonalMemoryOfflineError();

    await pumpPage(tester, repository);
    await tester.tap(find.text('低能量日'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-entry-delete')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();

    // 失败不再被主页静默吞掉：编辑器仍打开，草稿仍在，错误可见。
    expect(
      find.byKey(const ValueKey('personal-memory-entry-editor')),
      findsOneWidget,
    );
    expect(find.textContaining('删除条目需要联网'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('personal-memory-entry-save')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('personal-memory-entry-title')),
          )
          .controller
          ?.text,
      '低能量日',
    );
  });

  testWidgets('条目字段的 maxLength 与服务端边界一致，必填项先于提交校验', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated());

    await pumpPage(tester, repository);

    await tester.tap(find.byKey(const ValueKey('personal-memory-add-entry')));
    await tester.pumpAndSettle();

    final titleField = tester.widget<TextField>(
      find.byKey(const ValueKey('personal-memory-entry-title')),
    );
    final whenField = tester.widget<TextField>(
      find.byKey(const ValueKey('personal-memory-entry-when')),
    );
    final contentField = tester.widget<TextField>(
      find.byKey(const ValueKey('personal-memory-entry-content')),
    );
    expect(titleField.maxLength, personalMemoryEntryTitleMaxLength);
    expect(whenField.maxLength, personalMemoryWhenToReadMaxLength);
    expect(contentField.maxLength, personalMemoryEntryContentMaxLength);

    await tester.tap(find.byKey(const ValueKey('personal-memory-entry-save')));
    await tester.pumpAndSettle();
    expect(find.text('请填写条目标题。'), findsOneWidget);
    expect(repository.saveCalls, isEmpty);
  });

  testWidgets('达到 30 条后隐藏新增入口', (tester) async {
    final repository = _FakePersonalMemoryRepository(
      initial: _populated(extraEntries: 28),
    );

    await pumpPage(tester, repository);

    expect(
      find.byKey(const ValueKey('personal-memory-add-entry')),
      findsNothing,
    );
    expect(find.textContaining('已达到 30 条上限'), findsOneWidget);
  });

  testWidgets('离线时展示缓存内容与只读提示，编辑保存被拦下且保留草稿', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated())
      ..cached = true
      ..saveError = const PersonalMemoryOfflineError();

    await pumpPage(tester, repository);

    expect(find.text('离线只读'), findsOneWidget);
    expect(find.text('低能量日'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-core-summary')),
    );
    await tester.pumpAndSettle();
    final field = find.byKey(
      const ValueKey('personal-memory-core-summary-field'),
    );
    await tester.enterText(field, '离线草稿');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('personal-memory-save')));
    await tester.pumpAndSettle();

    expect(find.textContaining('离线'), findsWidgets);
    expect(tester.widget<TextField>(field).controller?.text, '离线草稿');
    expect(
      find.byKey(const ValueKey('personal-memory-core-summary-field')),
      findsOneWidget,
    );
  });

  testWidgets('CAS 冲突提示刷新重试，刷新后采用最新 revision', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated())
      ..saveError = const PersonalMemoryConflict();

    await pumpPage(tester, repository);

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-core-summary')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('personal-memory-core-summary-field')),
      '别处已改过的摘要',
    );
    await tester.tap(find.byKey(const ValueKey('personal-memory-save')));
    await tester.pumpAndSettle();

    expect(find.text('内容已在别处更新，请刷新后重试。'), findsOneWidget);
    final loadsBefore = repository.loadCalls;

    // 刷新后返回更新版本；编辑页采用新 revision。
    repository
      ..saveError = null
      ..memory = _populated(revision: 9);
    await tester.tap(find.byKey(const ValueKey('personal-memory-reload')));
    await tester.pumpAndSettle();
    expect(repository.loadCalls, greaterThan(loadsBefore));
    expect(find.text('低能量日'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-core-summary')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('personal-memory-save')));
    await tester.pumpAndSettle();
    expect(repository.saveCalls.last.expectedRevision, 9);
  });

  testWidgets('底部危险区清空全部个人记忆需两步确认，完成后回到空态并可恢复', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated());

    await pumpPage(tester, repository);

    final clearTile = find.byKey(const ValueKey('personal-memory-clear-all'));
    await tester.ensureVisible(clearTile);
    await tester.pumpAndSettle();
    expect(find.text('危险操作'), findsOneWidget);
    expect(find.text('清空全部个人记忆'), findsOneWidget);

    await tester.tap(clearTile);
    await tester.pumpAndSettle();
    expect(find.text('会清空核心摘要与所有主题记忆条目。清空后仍可在 15 版历史中恢复。'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-clear-all-continue')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('确认清空全部个人记忆'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-clear-all-confirm')),
    );
    await tester.pumpAndSettle();

    expect(repository.clearCalls, [4]);
    expect(find.text('还没有个人记忆'), findsOneWidget);
    expect(find.textContaining('已清空个人记忆'), findsOneWidget);
    // 当前内容为空时危险区收起，但历史版本入口仍可用于一键恢复。
    expect(
      find.byKey(const ValueKey('personal-memory-clear-all')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('personal-memory-history-entry')),
      findsOneWidget,
    );
  });

  testWidgets('清空在任一步取消都不会调用服务端', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated());

    await pumpPage(tester, repository);

    final clearTile = find.byKey(const ValueKey('personal-memory-clear-all'));
    await tester.ensureVisible(clearTile);
    await tester.pumpAndSettle();

    await tester.tap(clearTile);
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(repository.clearCalls, isEmpty);
    expect(find.text('低能量日'), findsOneWidget);

    await tester.tap(clearTile);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-clear-all-continue')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(repository.clearCalls, isEmpty);
  });

  testWidgets('离线时清空被拦下并明确提示内容没有变化', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated())
      ..clearError = const PersonalMemoryOfflineError();

    await pumpPage(tester, repository);

    final clearTile = find.byKey(const ValueKey('personal-memory-clear-all'));
    await tester.ensureVisible(clearTile);
    await tester.pumpAndSettle();
    await tester.tap(clearTile);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-clear-all-continue')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-clear-all-confirm')),
    );
    await tester.pumpAndSettle();

    expect(repository.clearCalls, [4]);
    expect(find.textContaining('离线'), findsWidgets);
    expect(find.textContaining('没有任何变化'), findsOneWidget);
    expect(find.text('低能量日'), findsOneWidget);
  });

  testWidgets('清空遇到 CAS 冲突时自动刷新最新版本并提示再次确认', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated())
      ..clearError = const PersonalMemoryConflict();

    await pumpPage(tester, repository);
    // 别处已写入新版本：首次清空用旧 revision，冲突后刷新到 revision 9。
    repository.memory = _populated(revision: 9);

    final clearTile = find.byKey(const ValueKey('personal-memory-clear-all'));
    await tester.ensureVisible(clearTile);
    await tester.pumpAndSettle();
    await tester.tap(clearTile);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-clear-all-continue')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-clear-all-confirm')),
    );
    await tester.pumpAndSettle();

    expect(repository.clearCalls, [4]);
    expect(find.textContaining('已刷新最新内容'), findsOneWidget);

    repository.clearError = null;
    final clearTileAgain = find.byKey(
      const ValueKey('personal-memory-clear-all'),
    );
    await tester.ensureVisible(clearTileAgain);
    await tester.pumpAndSettle();
    await tester.tap(clearTileAgain);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-clear-all-continue')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-clear-all-confirm')),
    );
    await tester.pumpAndSettle();

    expect(repository.clearCalls.last, 9);
    expect(find.text('还没有个人记忆'), findsOneWidget);
  });

  testWidgets('顶栏「历史版本」入口打开历史页，返回后刷新当前内容', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated())
      ..history = [
        PersonalMemoryHistorySummary(
          revision: 4,
          source: 'app',
          changeSummary: 'App 端更新个人记忆',
          entryCount: 2,
          createdAt: DateTime.utc(2026, 12, 6, 9),
        ),
      ];

    await pumpPage(tester, repository);
    final loadsBefore = repository.loadCalls;

    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-entry')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('personal-memory-history-page')),
      findsOneWidget,
    );
    expect(repository.historyLimits, [15]);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(repository.loadCalls, greaterThan(loadsBefore));
    expect(find.byKey(const ValueKey('personal-memory-page')), findsOneWidget);
  });

  testWidgets('顶栏不再有刷新按钮，F5 快捷键重新读取当前内容', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated());
    await pumpPage(tester, repository);

    // AppBar 只保留说明入口：刷新改由下拉与 F5/Ctrl+R 承担。
    expect(find.byIcon(Icons.refresh), findsNothing);

    final loadsBefore = repository.loadCalls;
    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await tester.pumpAndSettle();
    expect(repository.loadCalls, greaterThan(loadsBefore));
    expect(find.text('核心摘要'), findsOneWidget);
  });

  testWidgets('360dp 窄屏与 393x873 长屏、深色主题下顶对齐且无溢出', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated());

    await pumpPage(
      tester,
      repository,
      size: const Size(393, 873),
      brightness: Brightness.dark,
    );
    expect(
      Theme.of(tester.element(find.byType(PersonalMemoryPage))).brightness,
      Brightness.dark,
    );
    expect(tester.getRect(find.text('核心摘要')).top, lessThan(240));
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('「我的」个人记忆入口打开个人记忆页', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated());

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        personalMemoryRepositoryFactory: (_) => repository,
      ),
    );
    await tester.pumpAndSettle();

    await openProfile(tester);
    await tester.pumpAndSettle();

    final entry = find.byKey(const ValueKey('personal-memory-entry'));
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('personal-memory-page')), findsOneWidget);
    expect(find.text('核心摘要'), findsOneWidget);
  });

  testWidgets('「我的」个人记忆入口在未配置服务时打开页面并提示需要联网', (tester) async {
    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
      ),
    );
    await tester.pumpAndSettle();

    await openProfile(tester);
    await tester.pumpAndSettle();

    final entry = find.byKey(const ValueKey('personal-memory-entry'));
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('personal-memory-page')), findsOneWidget);
    expect(find.textContaining('服务'), findsWidgets);
  });

  testWidgets('个人记忆初始加载为正文居中 48dp 形变指示器，不露出旧加载行', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated())
      ..loadGate = Completer<void>();
    tester.view.physicalSize = const Size(393, 873);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: PersonalMemoryPage(repository: repository),
      ),
    );
    await tester.pump();

    expect(find.text('正在读取个人记忆…'), findsNothing);
    final indicator = find.byType(PactaExpressiveLoadingIndicator);
    expect(indicator, findsOneWidget);
    expect(tester.widget<PactaExpressiveLoadingIndicator>(indicator).size, 48);
    final body = find.byKey(const ValueKey('personal-memory-page'));
    final bodyRect = tester.getRect(body);
    expect(
      tester.getCenter(indicator).dx,
      moreOrLessEquals(bodyRect.center.dx, epsilon: 0.5),
    );
    expect(
      tester.getCenter(indicator).dy,
      moreOrLessEquals(bodyRect.center.dy, epsilon: 0.5),
    );
    final overlay = find
        .ancestor(of: indicator, matching: find.byType(ColoredBox))
        .first;
    expect(tester.getSize(overlay), bodyRect.size);

    repository.loadGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(PactaExpressiveLoadingIndicator), findsNothing);
    expect(find.text('低能量日'), findsOneWidget);
  });

  testWidgets('历史版本初始加载同样为正文居中 48dp 形变指示器', (tester) async {
    final repository = _FakePersonalMemoryRepository(initial: _populated())
      ..historyGate = Completer<void>();
    tester.view.physicalSize = const Size(393, 873);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: PersonalMemoryHistoryPage(
          repository: repository,
          expectedRevision: 4,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('正在读取历史版本…'), findsNothing);
    final indicator = find.byType(PactaExpressiveLoadingIndicator);
    expect(indicator, findsOneWidget);
    expect(tester.widget<PactaExpressiveLoadingIndicator>(indicator).size, 48);
    final body = find.byKey(const ValueKey('personal-memory-history-page'));
    final bodyRect = tester.getRect(body);
    expect(
      tester.getCenter(indicator).dx,
      moreOrLessEquals(bodyRect.center.dx, epsilon: 0.5),
    );
    expect(
      tester.getCenter(indicator).dy,
      moreOrLessEquals(bodyRect.center.dy, epsilon: 0.5),
    );

    repository.historyGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(PactaExpressiveLoadingIndicator), findsNothing);
  });

  testWidgets('个人记忆与历史版本下拉刷新期间由居中刷新动画替代，完成后恢复内容', (tester) async {
    final initial = _populated();
    final repository = _FakePersonalMemoryRepository(initial: initial)
      ..history = [
        PersonalMemoryHistorySummary(
          revision: 3,
          source: 'app',
          changeSummary: 'App 端更新个人记忆',
          entryCount: 2,
          createdAt: DateTime.utc(2026, 12, 6, 9),
        ),
      ];
    await pumpPage(tester, repository);
    expect(find.text('低能量日'), findsOneWidget);

    final refreshGate = Completer<void>();
    repository.loadGate = refreshGate;
    repository.memory = PersonalMemory(
      revision: initial.revision + 1,
      updatedAt: initial.updatedAt,
      coreSummary: '更新后的核心摘要',
      entries: initial.entries,
    );

    const refreshOverlay = ValueKey('pacta-refresh-overlay');
    await tester.fling(
      find.byKey(const ValueKey('personal-memory-page')),
      const Offset(0, 320),
      800,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.byKey(refreshOverlay),
      findsOneWidget,
      reason: '刷新期间正文由居中刷新动画替代',
    );
    expect(find.text('正在读取个人记忆…'), findsNothing);

    refreshGate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(refreshOverlay), findsNothing);
    expect(find.text('更新后的核心摘要'), findsOneWidget);

    // 历史版本页下拉刷新同样由居中动画替代正文。
    await tester.tap(
      find.byKey(const ValueKey('personal-memory-history-entry')),
    );
    await tester.pumpAndSettle();
    expect(find.text('App 端更新个人记忆'), findsOneWidget);

    final historyGate = Completer<void>();
    repository.historyGate = historyGate;
    await tester.fling(
      find.byKey(const ValueKey('personal-memory-history-page')),
      const Offset(0, 320),
      800,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(refreshOverlay), findsOneWidget);
    expect(find.text('正在读取历史版本…'), findsNothing);

    historyGate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(refreshOverlay), findsNothing);
    expect(find.text('App 端更新个人记忆'), findsOneWidget);
  });

  testWidgets('下拉后反向向上拖回不松手：先收回指示器，再同手势滚页且不触发刷新', (tester) async {
    final repository = _FakePersonalMemoryRepository(
      initial: _populated(extraEntries: 10),
    );
    await pumpPage(tester, repository);
    final loadsBefore = repository.loadCalls;

    final page = find.byKey(const ValueKey('personal-memory-page'));
    final controller = tester.widget<ListView>(page).controller!;
    expect(controller.offset, 0);
    expect(
      controller.position.maxScrollExtent,
      greaterThan(0),
      reason: '内容需超过一屏，锁定断言才有意义',
    );

    final gesture = await tester.startGesture(tester.getCenter(page));
    for (var i = 0; i < 16; i++) {
      await gesture.moveBy(const Offset(0, 5));
      await tester.pump();
    }
    expect(controller.offset, 0, reason: '下拉只累积指示器，不移动列表');
    expect(repository.loadCalls, loadsBefore, reason: '未松手不刷新');

    for (var i = 0; i < 15; i++) {
      await gesture.moveBy(const Offset(0, -5));
      await tester.pump();
      expect(controller.offset, 0, reason: '指示器未收回前列表保持顶部');
    }
    await gesture.moveBy(const Offset(0, -5));
    await tester.pump();
    expect(controller.offset, 0, reason: '恰好收回时页面仍未滚动');
    expect(repository.loadCalls, loadsBefore);

    // 同一次手势继续上滑，页面才开始滚动。
    await gesture.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(controller.offset, greaterThan(0), reason: '归零后剩余位移交还列表');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(repository.loadCalls, loadsBefore, reason: '回拉到阈值以下松手不触发刷新');
  });
}
