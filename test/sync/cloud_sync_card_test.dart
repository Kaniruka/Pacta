import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/focus/unavailable_focus_repository.dart';
import 'package:pacta/src/sync/cloud_auto_upload.dart';
import 'package:pacta/src/sync/cloud_auto_upload_preference.dart';
import 'package:pacta/src/sync/cloud_auto_upload_queue.dart';
import 'package:pacta/src/sync/cloud_auto_upload_signal.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/sync/cloud_sync_card.dart';
import 'package:pacta/src/sync/cloud_sync_result.dart';
import 'package:pacta/src/sync/cloud_version_check.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_expressive_loading_indicator.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/real_async.dart';

const _userId = 'user-a';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  setUpAll(() {
    // Each simulated device has its own independent in-memory executor.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets('首次上传仍需显式覆盖确认，取消不写云端', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    final remote = InMemoryCloudSnapshotRemote();
    final repository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: _userId,
      deviceId: 'phone-a',
      deviceName: '我的手机',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CloudSyncCard(
            repository: repository,
            onDownloaded: () async {},
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('查看云同步'));
    await tester.pumpAndSettle();
    expect(find.text('云端暂无数据，可首次上传。'), findsOneWidget);
    // 云端没有内容：上传升为主操作，下载仍并排占位但不可用。
    final downloadButton = find.ancestor(
      of: find.text('下载'),
      matching: find.bySubtype<FilledButton>(),
    );
    expect(
      tester.widget<FilledButton>(downloadButton).onPressed,
      isNull,
      reason: '空云端时没有可下载内容',
    );
    final uploadButton = find.ancestor(
      of: find.text('上传'),
      matching: find.bySubtype<FilledButton>(),
    );
    expect(tester.widget<FilledButton>(uploadButton).onPressed, isNotNull);
    // 首份快照的含义属于覆盖确认，不占用操作面板。
    expect(find.text('本机数据将作为首份云端快照。'), findsNothing);
    await tester.ensureVisible(find.text('上传'));
    await tester.tap(find.text('上传'));
    await settleAfterRealAsync(tester);
    expect(find.text('上传并覆盖云端？'), findsOneWidget);
    expect(find.text('本机数据将作为首份云端快照。'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(await remote.inspect(userId: _userId), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await database.close();
  });

  testWidgets('云端较旧也可明确下载覆盖，并显示设备来源', (tester) async {
    final phone = PactaDatabase(NativeDatabase.memory());
    final desktop = PactaDatabase(NativeDatabase.memory());
    final remote = InMemoryCloudSnapshotRemote();
    final phoneTasks = LocalTaskRepository(
      database: phone,
      userId: _userId,
      now: () => DateTime.utc(2026, 10, 4, 10),
    );
    final desktopTasks = LocalTaskRepository(
      database: desktop,
      userId: _userId,
      now: () => DateTime.utc(2026, 10, 3, 10),
    );
    await phoneTasks.createGoal(
      const GoalDraft(
        title: '手机独有',
        classification: TaskClassification.regular,
      ),
    );
    await desktopTasks.createGoal(
      const GoalDraft(
        title: '电脑记录',
        classification: TaskClassification.regular,
      ),
    );
    final desktopSync = CloudSnapshotRepository(
      database: desktop,
      remote: remote,
      userId: _userId,
      deviceId: 'desktop-a',
      deviceName: '家里的电脑',
    );
    final state = await desktopSync.captureLocalState();
    await desktopSync.uploadLocal(
      expectedRevision: 0,
      expectedFingerprint: state.fingerprint,
    );
    final phoneSync = CloudSnapshotRepository(
      database: phone,
      remote: remote,
      userId: _userId,
      deviceId: 'phone-a',
      deviceName: '手机',
    );
    var refreshed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CloudSyncCard(
            repository: phoneSync,
            onDownloaded: () async {
              refreshed = true;
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('查看云同步'));
    await tester.pumpAndSettle();
    expect(find.textContaining('家里的电脑'), findsWidgets);
    // 来源只显示名称与平台，不再单列设备标识或厂商型号。
    expect(find.textContaining('设备标识'), findsNothing);
    expect(find.textContaining('型号未知'), findsNothing);
    // 数据时间与新旧判断只在所选方向的确认里出现。
    expect(find.textContaining('本地数据时间较新'), findsNothing);
    await tester.ensureVisible(find.text('下载'));
    await tester.tap(find.text('下载'));
    await settleAfterRealAsync(tester);
    expect(find.text('下载并覆盖本机？'), findsOneWidget);
    expect(find.textContaining('请选择要保留的数据'), findsNothing);
    expect(find.text('将用云端快照完整替换本机数据；未上传到云端的修改无法恢复。'), findsOneWidget);
    expect(find.widgetWithText(PactaStatusBadge, '较新'), findsOneWidget);
    expect(find.textContaining('家里的电脑'), findsWidgets);
    await tester.tap(find.text('覆盖本机'));
    await settleAfterRealAsync(tester);
    expect((await phoneTasks.getGoals()).single.title, '电脑记录');
    expect(refreshed, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await phoneTasks.dispose();
    await desktopTasks.dispose();
    await phone.close();
    await desktop.close();
  });

  testWidgets('卡片标题同时服务自动与手动同步', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    final repository = CloudSnapshotRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: _userId,
      deviceId: 'phone-a',
      deviceName: '我的手机',
    );
    final coordinator = await _autoUpload(repository);
    addTearDown(coordinator.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CloudSyncCard(
            repository: repository,
            autoUpload: coordinator,
            onDownloaded: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('数据同步'), findsOneWidget);
    expect(find.text('手动云同步'), findsNothing);
    await tester.tap(find.byTooltip('查看云同步'));
    await tester.pumpAndSettle();
    // 自动上传偏好与手动动作同处一个抽屉表面，使用独立分组卡片。
    expect(find.text('自动上传'), findsOneWidget);
    expect(find.text('计划、日程与随手记变动'), findsOneWidget);
    expect(find.text('专注与预约结算完成'), findsOneWidget);
    expect(find.text('国策变动'), findsOneWidget);
    await tester.tap(find.byTooltip('收起'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await database.close();
  });

  testWidgets('操作面板只留来源、方向动作、自动上传偏好与历史入口', (tester) async {
    final fixture = await _CloudFixture.create();
    final coordinator = await _autoUpload(fixture.phoneSync);
    addTearDown(coordinator.dispose);
    try {
      await fixture.pump(tester, autoUpload: coordinator);
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();

      expect(find.textContaining('家里的电脑'), findsWidgets);
      expect(find.widgetWithText(OutlinedButton, '下载'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, '上传'), findsOneWidget);
      expect(find.text('自动上传'), findsOneWidget);
      expect(find.text('计划、日程与随手记变动'), findsOneWidget);
      expect(find.text('专注与预约结算完成'), findsOneWidget);
      expect(find.text('国策变动'), findsOneWidget);
      expect(find.text('历史备份'), findsOneWidget);
      expect(find.byTooltip('收起'), findsOneWidget);

      // 两端时间、记录数、基线判断与覆盖后果都不占用操作面板。
      for (final detail in [
        '本机数据更新：',
        '条记录',
        '云端数据更新：',
        '云端记录：',
        '上传时间：',
        '设备设置和登录状态不变。',
        '请选择要保留的数据',
        '丢弃',
      ]) {
        expect(
          find.textContaining(detail),
          findsNothing,
          reason: '操作面板不该铺开 $detail',
        );
      }
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await fixture.dispose();
    }
  });

  testWidgets('选择上传后才显示两端必要数据与云来源，取消不传输', (tester) async {
    final fixture = await _CloudFixture.create();
    try {
      await fixture.pump(tester);
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('上传'));
      await settleAfterRealAsync(tester);

      expect(find.text('上传并覆盖云端？'), findsOneWidget);
      final local = await fixture.phoneSync.captureLocalState();
      // 两张卡都用「N 条记录」的同一句式，条数相同时会命中两个——这里按
      // 卡片作用域分别核对，断言的信息量反而更准。
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cloud-sync-compare-local')),
          matching: find.text('${local.rowCount} 条记录'),
        ),
        findsOneWidget,
        reason: '确认必须给出本机记录数。',
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cloud-sync-compare-cloud')),
          matching: find.text('${fixture.cloudRowCount} 条记录'),
        ),
        findsOneWidget,
        reason: '确认必须给出云端记录数。',
      );
      expect(find.textContaining('家里的电脑'), findsWidgets);
      expect(find.text('将用本机数据替换云端；云端当前快照会被覆盖。'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(fixture.remote.uploadCalls, 1, reason: '取消不得写入云端。');
      expect(
        (await fixture.remote.inspect(userId: _userId))!.revision,
        1,
        reason: '云端版本保持准备时的状态。',
      );
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await fixture.dispose();
    }
  });

  testWidgets('选择下载后才显示覆盖后果与基线判断，取消保留待上传请求', (tester) async {
    final fixture = await _CloudFixture.create();
    final store = InMemoryCloudAutoUploadQueueStore();
    final coordinator = CloudAutoUploadCoordinator(
      userId: _userId,
      repository: fixture.phoneSync,
      preference: const CloudAutoUploadPreference(),
      queueStore: store,
      canAccess: () async => true,
      isAccessible: () async => true,
      requestIdFactory: () => 'request-1',
    );
    addTearDown(coordinator.dispose);
    await store.save(
      _userId,
      const CloudAutoUploadQueue().recordIntent(
        CloudAutoUploadScope.planScheduleNotes,
        DateTime.utc(2026, 11, 13),
      ),
    );
    try {
      await fixture.pump(tester, autoUpload: coordinator);
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('下载'));
      await settleAfterRealAsync(tester);

      expect(find.text('下载并覆盖本机？'), findsOneWidget);
      expect(find.text('将用云端快照完整替换本机数据；未上传到云端的修改无法恢复。'), findsOneWidget);
      expect(find.text('本机有尚未同步的修改，覆盖后无法恢复。'), findsOneWidget);
      expect(find.textContaining('家里的电脑'), findsWidgets);
      final theme = Theme.of(tester.element(find.text('下载并覆盖本机？')));
      final callout = tester.widget<Container>(
        find.byKey(const ValueKey('cloud-sync-risk-callout')),
      );
      expect(
        (callout.decoration as BoxDecoration).color,
        theme.colorScheme.tertiaryContainer,
        reason: '有未同步修改时必须用警告色',
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(fixture.remote.downloadCalls, 0, reason: '取消不得下载。');
      expect(
        (await store.load(_userId)).hasWork,
        isTrue,
        reason: '取消不得清掉既有自动上传队列。',
      );
      expect((await fixture.goalTitles()), ['手机独有']);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await fixture.dispose();
    }
  });

  testWidgets('同步记录读取失败在操作面板内可读，不当成正常状态', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    final repository = CloudSnapshotRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: _userId,
      deviceId: 'phone-a',
      deviceName: '我的手机',
      syncResultStore: _ThrowingResultStore(),
    );
    var restored = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CloudSyncCard(
            repository: repository,
            onDownloaded: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(restored, isFalse);
    await tester.tap(find.byTooltip('查看云同步'));
    await tester.pumpAndSettle();
    expect(find.text('同步记录读取失败，请重新查看云端。'), findsOneWidget);
    // 读取失败不阻断手动上传这一安全动作。
    expect(
      tester
          .widget<FilledButton>(
            find.ancestor(
              of: find.text('上传'),
              matching: find.bySubtype<FilledButton>(),
            ),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byTooltip('收起'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await database.close();
  });

  testWidgets('320 dp和200%文字下覆盖选择仍可操作', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final database = PactaDatabase(NativeDatabase.memory());
    final remote = InMemoryCloudSnapshotRemote();
    final repository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: _userId,
      deviceId: '12345678-1234-1234-1234-123456789abc',
      deviceName: '放在家里书房使用的个人电脑设备',
    );
    final state = await repository.captureLocalState();
    await repository.uploadLocal(
      expectedRevision: 0,
      expectedFingerprint: state.fingerprint,
    );
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            children: [
              CloudSyncCard(repository: repository, onDownloaded: () async {}),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byTooltip('查看云同步'));
    await tester.tap(find.byTooltip('查看云同步'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('下载'));
    await tester.tap(find.text('下载'));
    await settleAfterRealAsync(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('下载并覆盖本机？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await database.close();
  });

  testWidgets('窄屏同步时间与标题同列左对齐，不掉到图标正下方', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final database = PactaDatabase(NativeDatabase.memory());
    final repository = CloudSnapshotRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: _userId,
      deviceId: 'phone-a',
      deviceName: '我的手机',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CloudSyncCard(
            repository: repository,
            onDownloaded: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final title = tester.getRect(find.text('数据同步'));
    final status = tester.getRect(find.text('尚未同步'));
    final icon = tester.getRect(find.byIcon(Icons.cloud_sync_outlined));
    expect(
      status.left,
      moreOrLessEquals(title.left, epsilon: 0.5),
      reason: '360dp 下时间戳换行后必须与标题左缘对齐',
    );
    expect(
      status.top,
      greaterThanOrEqualTo(title.bottom - 0.01),
      reason: '时间戳在标题下一行',
    );
    expect(status.left, greaterThan(icon.right), reason: '时间戳不得掉到左侧图标正下方');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await database.close();
  });

  // 平板/桌面宽度下曾经把标题与状态各分一半 flex：状态短的时候从 50% 分界
  // 处开始右对齐，看上去飘在卡片中间；状态一换行又会把标题与箭头推离中线。
  // 这里把 360 / 600 / 840 / 1280 四个宽度的几何关系全部钉死。
  for (final width in <double>[360, 600, 840, 1280]) {
    testWidgets('${width.toInt()}dp 下标题、状态与箭头严格同一条水平中线', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final database = PactaDatabase(NativeDatabase.memory());
      final repository = CloudSnapshotRepository(
        database: database,
        remote: InMemoryCloudSnapshotRemote(),
        userId: _userId,
        deviceId: 'tablet-a',
        deviceName: '平板',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CloudSyncCard(
              repository: repository,
              onDownloaded: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final title = tester.getRect(find.text('数据同步'));
      final status = tester.getRect(find.text('尚未同步'));
      final icon = tester.getRect(find.byIcon(Icons.cloud_sync_outlined));
      final chevron = tester.getRect(find.byIcon(Icons.chevron_right));
      final statusText = tester.widget<Text>(find.text('尚未同步'));

      // 时间戳永远单行：换行会把行高撑起来，标题与箭头就不再与它同中线。
      expect(statusText.maxLines, 1);
      expect(statusText.softWrap, isFalse);
      expect(
        title.left,
        moreOrLessEquals(icon.right + 12, epsilon: 0.5),
        reason: '标题始终紧贴左侧图标，不被右侧状态挤压',
      );

      if (width < 400) {
        expect(
          status.left,
          moreOrLessEquals(title.left, epsilon: 0.5),
          reason: '窄屏时间戳在标题下一行左对齐',
        );
        expect(
          status.top,
          greaterThanOrEqualTo(title.bottom - 0.01),
          reason: '窄屏时间戳在标题下方',
        );
      } else {
        expect(
          status.center.dy,
          moreOrLessEquals(title.center.dy, epsilon: 1),
          reason: '${width.toInt()}dp 下标题与时间戳必须同一条水平中线',
        );
        expect(
          status.center.dy,
          moreOrLessEquals(chevron.center.dy, epsilon: 1),
          reason: '时间戳与右箭头同样同中线，不掉到标题上方或下方',
        );
        expect(
          status.right,
          moreOrLessEquals(chevron.left - 4, epsilon: 0.5),
          reason: '时间戳右缘紧邻箭头，而不是停在卡片中线靠左',
        );
        expect(
          status.left,
          greaterThan(title.right),
          reason: '时间戳排在标题右侧，不与标题重叠',
        );
      }
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await database.close();
    });
  }

  // 工单 02：点击「数据同步」不再等云端与本机读取完成才弹面板。
  testWidgets('点击数据同步首帧即弹出面板，读取完成前只给加载态与本地项', (tester) async {
    final fixture = await _CloudFixture.create();
    final coordinator = await _autoUpload(fixture.phoneSync);
    addTearDown(coordinator.dispose);
    final gate = Completer<void>();
    fixture.remote.inspectGate = gate;
    try {
      await fixture.pump(tester, autoUpload: coordinator);
      expect(fixture.remote.inspectCalls, 0, reason: '打开前不读取云端');

      await tester.tap(find.byTooltip('查看云同步'));
      // 只发一帧：inspectCloud 被门控挂住，弹层必须已经出现。
      await tester.pump();

      expect(find.text('云端与本机'), findsOneWidget);
      expect(find.byType(PactaExpressiveLoadingIndicator), findsOneWidget);
      expect(find.text('正在读取云端与本机状态…'), findsNothing);
      // 本地项立即可用，不必等网络或查库。
      expect(find.text('自动上传'), findsOneWidget);
      expect(find.text('历史备份'), findsOneWidget);
      expect(find.byTooltip('收起'), findsOneWidget);
      // 读取完成前不给方向动作：任何旧结果都不该被当成当前状态。
      expect(find.text('上传'), findsNothing);
      expect(find.text('下载'), findsNothing);
      expect(find.textContaining('来自 '), findsNothing);
      expect(fixture.remote.inspectCalls, 1, reason: '读取发生在弹层内部');

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.byType(PactaExpressiveLoadingIndicator), findsNothing);
      expect(find.textContaining('家里的电脑'), findsWidgets);
      expect(find.widgetWithText(OutlinedButton, '下载'), findsOneWidget);
      await tester.tap(find.text('上传'));
      await settleAfterRealAsync(tester);
      expect(find.text('上传并覆盖云端？'), findsOneWidget);
      await tester.tap(find.text('覆盖云端'));
      await settleAfterRealAsync(tester);
      expect(find.text('上传完成，已覆盖云端数据。'), findsOneWidget);
      expect(fixture.remote.uploadCalls, 2, reason: '准备条件一次，用户上传一次');
    } finally {
      if (!gate.isCompleted) gate.complete();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('读取失败时面板保留并可原地重试', (tester) async {
    final fixture = await _CloudFixture.create();
    final coordinator = await _autoUpload(fixture.phoneSync);
    addTearDown(coordinator.dispose);
    fixture.remote.failInspect = true;
    try {
      await fixture.pump(tester, autoUpload: coordinator);
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();

      expect(find.textContaining('同步未完成'), findsOneWidget);
      expect(find.widgetWithText(TextButton, '重试'), findsOneWidget);
      // 失败不关面板，也不阻塞本地项。
      expect(find.text('自动上传'), findsOneWidget);
      expect(find.text('历史备份'), findsOneWidget);
      expect(find.byTooltip('收起'), findsOneWidget);
      expect(find.text('下载'), findsNothing);
      expect(find.text('上传'), findsNothing);

      fixture.remote.failInspect = false;
      await tester.tap(find.text('重试'));
      await tester.pumpAndSettle();

      expect(find.textContaining('同步未完成'), findsNothing);
      expect(find.textContaining('家里的电脑'), findsWidgets);
      expect(find.widgetWithText(OutlinedButton, '下载'), findsOneWidget);
      await tester.tap(find.byTooltip('收起'));
      await tester.pumpAndSettle();
      expect(find.text('云端与本机'), findsNothing);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('B1/B2/B3 确认弹层展示对比卡片、较新徽标、方向提醒、警告容器与破坏性按钮', (tester) async {
    final fixture = await _CloudFixture.create();
    try {
      await fixture.pump(tester);
      // 1) 下载且本机较新（本机也有未同步修改）：本机卡片带「较新」，警告容器取
      // tertiaryContainer，按钮为 error 色「覆盖本机」。
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('下载'));
      await settleAfterRealAsync(tester);

      expect(find.text('本机数据'), findsOneWidget);
      expect(find.text('云端数据'), findsOneWidget);
      expect(find.textContaining('请选择要保留的数据'), findsNothing);
      final localCard = find.byKey(const ValueKey('cloud-sync-compare-local'));
      final cloudCard = find.byKey(const ValueKey('cloud-sync-compare-cloud'));
      expect(localCard, findsOneWidget);
      expect(cloudCard, findsOneWidget);
      expect(
        find.descendant(
          of: localCard,
          matching: find.widgetWithText(PactaStatusBadge, '较新'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: cloudCard,
          matching: find.widgetWithText(PactaStatusBadge, '较新'),
        ),
        findsNothing,
      );

      final theme = Theme.of(tester.element(find.text('下载并覆盖本机？')));
      final colors = theme.colorScheme;
      final callout = tester.widget<Container>(
        find.byKey(const ValueKey('cloud-sync-risk-callout')),
      );
      expect(
        (callout.decoration as BoxDecoration).color,
        colors.tertiaryContainer,
        reason: '有未同步修改时用警告色，而不是错误色',
      );

      final overwriteLocalBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '覆盖本机'),
      );
      expect(
        overwriteLocalBtn.style?.backgroundColor?.resolve({}),
        colors.error,
      );
      expect(
        overwriteLocalBtn.style?.foregroundColor?.resolve({}),
        colors.onError,
      );

      final settingsNote = tester.widget<Text>(find.text('设备设置和登录状态不变。'));
      expect(settingsNote.style?.color, colors.onSurfaceVariant);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      // 2) 上传且云端较旧：破坏性按钮仍为 error 色「覆盖云端」，无「较新」在云端，
      // 风险块用警告色。
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('上传'));
      await settleAfterRealAsync(tester);
      final uploadCallout = tester.widget<Container>(
        find.byKey(const ValueKey('cloud-sync-risk-callout')),
      );
      expect(
        (uploadCallout.decoration as BoxDecoration).color,
        colors.tertiaryContainer,
        reason: '覆盖云端仍是破坏性操作，但较旧云端不属于错误级风险',
      );
      final overwriteCloudBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '覆盖云端'),
      );
      expect(
        overwriteCloudBtn.style?.backgroundColor?.resolve({}),
        colors.error,
      );
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('C8 确认后原地切到阶段进度条，成功自动关闭，失败保留并可重试与转入后台', (tester) async {
    final fixture = await _CloudFixture.create();
    try {
      await fixture.pump(tester);

      // 1) 失败留窗重试：打开上传确认 -> 失败 -> 无后台 SnackBar，弹窗内显示错误与重试 -> 重试成功自动关闭。
      fixture.remote.failNextUpload = true;
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('上传'));
      await settleAfterRealAsync(tester);
      await tester.tap(find.text('覆盖云端'));
      await settleAfterRealAsync(tester);

      // 失败后弹窗保持打开，且不与后台 SnackBar 叠层竞争。
      expect(find.textContaining('同步未完成'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '重试'), findsOneWidget);
      expect(find.byTooltip('收起'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      // 重试并挂起远端上传，检验实时进度条与「转入后台」+「取消」。
      final gate = Completer<void>();
      fixture.remote.uploadGate = gate;
      await tester.tap(find.text('重试'));
      await tester.pump();
      await tester.pump();

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('正在上传到云端…'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('转入后台'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, '取消'))
            .onPressed,
        isNotNull,
      );

      // 点击「转入后台」关闭弹层，卡片摘要展示传输的真实阶段名 + 指示器，
      // 且仍可点回进度弹层。
      await tester.tap(find.text('转入后台'));
      await tester.pumpAndSettle();
      expect(
        find.text('正在上传到云端…'),
        findsOneWidget,
        reason: '卡片摘要应显示真实阶段名，而不是静态的「正在上传…」',
      );
      expect(find.text('正在上传…'), findsNothing, reason: '有阶段名时不再退回静态方向文案');
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(find.byType(Card));
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('正在上传到云端…'), findsOneWidget);

      // 放行完成：弹层自动关闭并提示上传完成。
      gate.complete();
      fixture.remote.uploadGate = null;
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text('上传完成，已覆盖云端数据。'), findsOneWidget);
      expect((await fixture.remote.inspect(userId: _userId))!.revision, 2);
    } finally {
      fixture.remote.uploadGate = null;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('上传遇到服务端语句超时时留在弹窗并显示可重试的中文提示', (tester) async {
    final fixture = await _CloudFixture.create();
    try {
      await fixture.pump(tester);
      fixture.remote.nextUploadError = CloudUploadTimedOut();
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('上传'));
      await settleAfterRealAsync(tester);
      await tester.tap(find.text('覆盖云端'));
      await settleAfterRealAsync(tester);

      expect(find.textContaining('同步未完成'), findsOneWidget);
      expect(find.textContaining('云端处理上传超时'), findsOneWidget);
      // 不能把超时伪装成“接口尚未就绪”，那会让用户以为改动无效。
      expect(find.textContaining('云端服务接口尚未就绪'), findsNothing);
      expect(find.widgetWithText(FilledButton, '重试'), findsOneWidget);
    } finally {
      fixture.remote.nextUploadError = null;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('C8 传输取消在提交前中止且不修改本机或云端数据', (tester) async {
    final fixture = await _CloudFixture.create();
    try {
      await fixture.pump(tester);
      final gate = Completer<void>();
      fixture.remote.downloadGate = gate;

      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('下载'));
      await settleAfterRealAsync(tester);
      await tester.tap(find.text('覆盖本机'));
      await settleAfterRealAsync(tester);

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('正在下载云端快照…'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(await fixture.goalTitles(), ['手机独有']);
      gate.complete();
      fixture.remote.downloadGate = null;
    } finally {
      fixture.remote.downloadGate = null;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('C9 本机与云端最新已同步状态一致时点击上传直接短路，不递增 revision', (tester) async {
    final fixture = await _CloudFixture.create();
    try {
      await fixture.pump(tester);
      // 先完成一次上传使本机指纹与云端 revision 2 对齐。
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('上传'));
      await settleAfterRealAsync(tester);
      await tester.tap(find.text('覆盖云端'));
      await settleAfterRealAsync(tester);
      expect((await fixture.remote.inspect(userId: _userId))!.revision, 2);
      final uploadsAfterFirst = fixture.remote.uploadCalls;

      // 再次点击上传应直接短路提示，不弹窗也不增 revision。
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('上传'));
      await settleAfterRealAsync(tester);

      expect(find.text('上传并覆盖云端？'), findsNothing);
      expect(find.text('本机与云端数据一致，无需重复上传'), findsOneWidget);
      expect(fixture.remote.uploadCalls, uploadsAfterFirst);
      expect((await fixture.remote.inspect(userId: _userId))!.revision, 2);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('C8 原子写库提交阶段取消按钮禁用，提交完成后自动关闭', (tester) async {
    final phone = PactaDatabase(NativeDatabase.memory());
    final desktop = PactaDatabase(NativeDatabase.memory());
    final remote = _CountingRemote();
    final desktopTasks = LocalTaskRepository(
      database: desktop,
      userId: _userId,
      now: () => DateTime.utc(2026, 10, 3, 10),
    );
    await desktopTasks.createGoal(
      const GoalDraft(
        title: '电脑记录',
        classification: TaskClassification.regular,
      ),
    );
    final desktopSync = CloudSnapshotRepository(
      database: desktop,
      remote: remote,
      userId: _userId,
      deviceId: 'desktop-a',
      deviceName: '家里的电脑',
    );
    final desktopState = await desktopSync.captureLocalState();
    await desktopSync.uploadLocal(
      expectedRevision: 0,
      expectedFingerprint: desktopState.fingerprint,
    );
    await desktopTasks.dispose();

    final phoneTasks = LocalTaskRepository(
      database: phone,
      userId: _userId,
      now: () => DateTime.utc(2026, 10, 4, 10),
    );
    await phoneTasks.createGoal(
      const GoalDraft(
        title: '手机独有',
        classification: TaskClassification.regular,
      ),
    );
    final commitStarted = Completer<void>();
    final commitGate = Completer<void>();
    final phoneSync = CloudSnapshotRepository(
      database: phone,
      remote: remote,
      userId: _userId,
      deviceId: 'phone-a',
      deviceName: '我的手机',
      onRestoreStage: (stage) async {
        if (stage == CloudRestoreStage.beforeReplacement) {
          if (!commitStarted.isCompleted) commitStarted.complete();
          await commitGate.future;
        }
      },
    );

    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CloudSyncCard(
              repository: phoneSync,
              onDownloaded: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('下载'));
      await settleAfterRealAsync(tester);
      await tester.tap(find.text('覆盖本机'));

      await tester.runAsync(() => commitStarted.future);
      await tester.pump();
      await tester.pump();

      expect(find.text('正在写入本机数据库…'), findsOneWidget);
      expect(find.text('正在提交数据，请稍候…'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, '取消'))
            .onPressed,
        isNull,
        reason: '原子写库提交阶段不得允许取消',
      );

      commitGate.complete();
      await tester.pumpAndSettle();
      expect(find.text('下载完成，已覆盖本机数据。'), findsOneWidget);
      expect((await phoneTasks.getGoals()).single.title, '电脑记录');
    } finally {
      if (!commitGate.isCompleted) commitGate.complete();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await phoneTasks.dispose();
      await phone.close();
      await desktop.close();
    }
  });

  testWidgets('下载收尾期间焦点仓储身份变化仍完成并自动关闭弹窗', (tester) async {
    final fixture = await _CloudFixture.create();
    final tailStarted = Completer<void>();
    final tailGate = Completer<void>();
    var focusRepository = _ProbeFocusRepository();
    StateSetter? rebuild;
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return CloudSyncCard(
                  repository: fixture.phoneSync,
                  focusRepository: focusRepository,
                  onDownloaded: () async {
                    // 模拟 onDownloaded 里的 ref.invalidate：卡片在下一帧
                    // 拿到新的焦点仓储实例，正在收尾的传输不能被拆掉。
                    rebuild?.call(() {
                      focusRepository = _ProbeFocusRepository();
                    });
                    tailStarted.complete();
                    await tailGate.future;
                  },
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('下载'));
      await settleAfterRealAsync(tester);
      await tester.tap(find.text('覆盖本机'));

      await tester.runAsync(() => tailStarted.future);
      await tester.pump();
      await tester.pump();

      tailGate.complete();
      await tester.pumpAndSettle();

      expect(find.text('下载完成，已覆盖本机数据。'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(await fixture.goalTitles(), ['电脑记录']);
    } finally {
      if (!tailGate.isCompleted) tailGate.complete();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('clean 基线且云端不旧于本机：下载确认给出可安全更新与中性风险色', (tester) async {
    final fixture = await _CloudFixture.create(
      desktopNow: DateTime.utc(2026, 10, 6, 10),
      cleanBaseline: true,
    );
    try {
      await fixture.pump(tester);
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('下载'));
      await settleAfterRealAsync(tester);

      expect(find.text('下载并覆盖本机？'), findsOneWidget);
      expect(find.text('将用云端快照完整替换本机数据；未上传到云端的修改无法恢复。'), findsOneWidget);
      expect(find.text('本机自上次成功同步后没有修改；云端快照较新，可安全更新。'), findsOneWidget);
      expect(find.textContaining('独有'), findsNothing);
      expect(find.textContaining('条记录会丢弃'), findsNothing);

      final theme = Theme.of(tester.element(find.text('下载并覆盖本机？')));
      final colors = theme.colorScheme;
      final callout = tester.widget<Container>(
        find.byKey(const ValueKey('cloud-sync-risk-callout')),
      );
      expect(
        (callout.decoration as BoxDecoration).color,
        colors.surfaceContainerLow,
        reason: '可安全更新属于信息/中性风险，不用错误色',
      );
      expect(find.byIcon(Icons.info_outline), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('clean 基线但云端较旧：下载确认警告会回退到较早数据', (tester) async {
    final fixture = await _CloudFixture.create(cleanBaseline: true);
    try {
      await fixture.pump(tester);
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('下载'));
      await settleAfterRealAsync(tester);

      expect(find.text('下载并覆盖本机？'), findsOneWidget);
      expect(find.text('本机自上次同步后没有修改，但云端快照比本机旧；下载会回退到较早的数据。'), findsOneWidget);

      final theme = Theme.of(tester.element(find.text('下载并覆盖本机？')));
      final colors = theme.colorScheme;
      final callout = tester.widget<Container>(
        find.byKey(const ValueKey('cloud-sync-risk-callout')),
      );
      expect(
        (callout.decoration as BoxDecoration).color,
        colors.tertiaryContainer,
        reason: '回退到较早数据属于警告',
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('上传覆盖较新云端：保持错误色并提示会覆盖更新', (tester) async {
    final fixture = await _CloudFixture.create(
      desktopNow: DateTime.utc(2026, 10, 6, 10),
    );
    try {
      await fixture.pump(tester);
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('上传'));
      await settleAfterRealAsync(tester);

      expect(find.text('上传并覆盖云端？'), findsOneWidget);
      expect(find.text('将用本机数据替换云端；云端当前快照会被覆盖。'), findsOneWidget);
      expect(find.text('云端较新，上传会覆盖这些更新。'), findsOneWidget);
      expect(find.textContaining('独有'), findsNothing);
      expect(find.textContaining('条记录会丢弃'), findsNothing);

      final theme = Theme.of(tester.element(find.text('上传并覆盖云端？')));
      final colors = theme.colorScheme;
      final callout = tester.widget<Container>(
        find.byKey(const ValueKey('cloud-sync-risk-callout')),
      );
      expect(
        (callout.decoration as BoxDecoration).color,
        colors.errorContainer,
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('普通面板只有关闭；确有待提醒版本才出现忽略此版本提醒', (tester) async {
    final fixture = await _CloudFixture.create();
    final versionCheck = CloudVersionCheck(
      repository: fixture.phoneSync,
      now: () => DateTime.utc(2026, 10, 4, 10),
      canAccess: () async => true,
      isAccessible: () async => true,
    );
    addTearDown(versionCheck.dispose);
    try {
      await fixture.pump(tester, versionCheck: versionCheck);
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('收起'), findsOneWidget);
      expect(find.text('忽略此版本提醒'), findsNothing);
      await tester.tap(find.byTooltip('收起'));
      await tester.pumpAndSettle();

      // 云端确有未处理版本：忽略动作才出现，且只抑制该版本提醒。
      await const CloudSyncResultStore().save(
        _userId,
        CloudSyncResult(
          succeededAt: DateTime.utc(2026, 10, 3, 10),
          localFingerprint: 'v2:previous-session-fingerprint',
          cloudRevision: 0,
        ),
      );
      await versionCheck.check(force: true);
      await tester.pump();
      expect(versionCheck.hasPendingVersion, isTrue);
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      expect(find.text('忽略此版本提醒'), findsOneWidget);
      expect(find.byTooltip('收起'), findsOneWidget);
      await tester.tap(find.text('忽略此版本提醒'));
      await tester.pumpAndSettle();
      expect(find.text('云端与本机'), findsNothing);
      expect(versionCheck.hasPendingVersion, isFalse);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });
}

/// 与 App 组合一致的自动上传协调器：开关只在配置了云端连接的卡片里出现。
Future<CloudAutoUploadCoordinator> _autoUpload(
  CloudSnapshotRepository repository,
) async {
  final coordinator = CloudAutoUploadCoordinator(
    userId: _userId,
    repository: repository,
    preference: const CloudAutoUploadPreference(),
    queueStore: InMemoryCloudAutoUploadQueueStore(),
    canAccess: () async => true,
    isAccessible: () async => true,
    requestIdFactory: () => 'request-1',
  );
  await coordinator.load();
  return coordinator;
}

/// 只用于验证卡片对焦点仓储身份变化的反应；不承担任何读取。
class _ProbeFocusRepository extends UnavailableFocusRepository {
  _ProbeFocusRepository();
}

/// 两台设备的真实仓储 + 内存云端：云端已有「家里的电脑」的快照，本机另有记录。
class _CloudFixture {
  _CloudFixture._({
    required this.phone,
    required this.desktop,
    required this.remote,
    required this.tasks,
    required this.phoneSync,
    required this.cloudRowCount,
  });

  final PactaDatabase phone;
  final PactaDatabase desktop;
  final _CountingRemote remote;
  final LocalTaskRepository tasks;
  final CloudSnapshotRepository phoneSync;
  final int cloudRowCount;

  static Future<_CloudFixture> create({
    DateTime? phoneNow,
    DateTime? desktopNow,
    bool cleanBaseline = false,
  }) async {
    final phoneTime = phoneNow ?? DateTime.utc(2026, 10, 4, 10);
    final desktopTime = desktopNow ?? DateTime.utc(2026, 10, 3, 10);
    final phone = PactaDatabase(NativeDatabase.memory());
    final desktop = PactaDatabase(NativeDatabase.memory());
    final remote = _CountingRemote();
    final desktopTasks = LocalTaskRepository(
      database: desktop,
      userId: _userId,
      now: () => desktopTime,
    );
    await desktopTasks.createGoal(
      const GoalDraft(
        title: '电脑记录',
        classification: TaskClassification.regular,
      ),
    );
    final desktopSync = CloudSnapshotRepository(
      database: desktop,
      remote: remote,
      userId: _userId,
      deviceId: 'desktop-a',
      deviceName: '家里的电脑',
    );
    final desktopState = await desktopSync.captureLocalState();
    final cloud = await desktopSync.uploadLocal(
      expectedRevision: 0,
      expectedFingerprint: desktopState.fingerprint,
    );
    await desktopTasks.dispose();

    final tasks = LocalTaskRepository(
      database: phone,
      userId: _userId,
      now: () => phoneTime,
    );
    await tasks.createGoal(
      const GoalDraft(
        title: '手机独有',
        classification: TaskClassification.regular,
      ),
    );
    final phoneSync = CloudSnapshotRepository(
      database: phone,
      remote: remote,
      userId: _userId,
      deviceId: 'phone-a',
      deviceName: '我的手机',
    );
    if (cleanBaseline) {
      // 与上次成功同步一致：基线指纹就是当前本机指纹。
      final local = await phoneSync.captureLocalState();
      await const CloudSyncResultStore().save(
        _userId,
        CloudSyncResult(
          succeededAt: phoneTime,
          localFingerprint: local.fingerprint,
          cloudRevision: cloud.revision,
        ),
      );
    } else {
      // 旧格式基线：无法确认本机是否有未同步修改，下载确认必须说明这一点。
      await const CloudSyncResultStore().save(
        _userId,
        CloudSyncResult(
          succeededAt: DateTime.utc(2026, 10, 3, 10),
          localFingerprint: 'v2:previous-session-fingerprint',
          cloudRevision: cloud.revision,
        ),
      );
    }
    return _CloudFixture._(
      phone: phone,
      desktop: desktop,
      remote: remote,
      tasks: tasks,
      phoneSync: phoneSync,
      cloudRowCount: cloud.rowCount,
    );
  }

  Future<void> pump(
    WidgetTester tester, {
    CloudAutoUploadCoordinator? autoUpload,
    CloudVersionCheck? versionCheck,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CloudSyncCard(
            repository: phoneSync,
            autoUpload: autoUpload,
            versionCheck: versionCheck,
            onDownloaded: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<List<String>> goalTitles() async =>
      (await tasks.getGoals()).map((goal) => goal.title).toList();

  Future<void> dispose() async {
    await tasks.dispose();
    await phone.close();
    await desktop.close();
  }
}

class _ThrowingResultStore extends CloudSyncResultStore {
  @override
  Future<CloudSyncResult?> load(String userId) async {
    throw StateError('unreadable');
  }
}

class _CountingRemote extends InMemoryCloudSnapshotRemote {
  int uploadCalls = 0;
  int downloadCalls = 0;
  int inspectCalls = 0;

  /// 非空时把云端检查挂起：用来断言弹层在读取完成前就已出现。
  Completer<void>? inspectGate;
  Completer<void>? uploadGate;
  Completer<void>? downloadGate;
  bool failInspect = false;
  bool failNextUpload = false;

  /// 下一次上传抛出的具体异常；用来断言各类服务端失败在弹窗里显示什么文案。
  Object? nextUploadError;

  @override
  Future<CloudSnapshotMetadata?> inspect({required String userId}) async {
    inspectCalls++;
    await inspectGate?.future;
    if (failInspect) throw StateError('测试网络不可用');
    return super.inspect(userId: userId);
  }

  @override
  Future<CloudSnapshotMetadata> download({required String userId}) async {
    downloadCalls++;
    await downloadGate?.future;
    return super.download(userId: userId);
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
    uploadCalls++;
    await uploadGate?.future;
    final failure = nextUploadError;
    if (failure != null) {
      nextUploadError = null;
      throw failure;
    }
    if (failNextUpload) {
      failNextUpload = false;
      throw StateError('测试网络不可用');
    }
    return super.upload(
      userId: userId,
      expectedRevision: expectedRevision,
      payload: payload,
      deviceId: deviceId,
      deviceName: deviceName,
      dataUpdatedAt: dataUpdatedAt,
      rowCount: rowCount,
      deviceManufacturer: deviceManufacturer,
      deviceModel: deviceModel,
      requestId: requestId,
    );
  }
}
