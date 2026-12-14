import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/sync/cloud_sync_card.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _userId = 'user-a';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('打开数据同步只做轻量预检，选定方向后才扫描整库', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    final repository = _CountingRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: _userId,
      deviceId: 'phone-a',
      deviceName: '我的手机',
    );
    try {
      await _pumpCard(tester, repository);
      await tester.tap(find.text('数据同步'));
      await tester.pumpAndSettle();

      expect(find.text('云端与本机'), findsOneWidget);
      expect(repository.inspectCalls, 1);
      expect(repository.unfinishedChecks, 1);
      expect(repository.localCaptures, 0, reason: '打开面板与轻量预检都不得扫描整库');

      await tester.ensureVisible(find.text('上传'));
      await tester.tap(find.text('上传'));
      await tester.pumpAndSettle();
      expect(find.text('上传并覆盖云端？'), findsOneWidget);
      expect(repository.localCaptures, 1, reason: '选定方向后才计算整库快照');
      expect(repository.inspectCalls, 1, reason: '选定方向不应重复检查云端');
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
    }
  });

  testWidgets('空云端时上传为主操作，下载并排占位且禁用', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    final repository = CloudSnapshotRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: _userId,
      deviceId: 'phone-a',
      deviceName: '我的手机',
    );
    try {
      await _pumpCard(tester, repository);
      await tester.tap(find.text('数据同步'));
      await tester.pumpAndSettle();

      final upload = _buttonWithText<FilledButton>('上传');
      final download = _buttonWithText<FilledButton>('下载');
      expect(upload, findsOneWidget);
      expect(download, findsOneWidget);
      expect(tester.widget<FilledButton>(upload).onPressed, isNotNull);
      expect(
        tester.widget<FilledButton>(download).onPressed,
        isNull,
        reason: '空云端时没有可下载内容',
      );
      expect(
        tester.getCenter(upload).dy,
        closeTo(tester.getCenter(download).dy, 0.5),
        reason: '两个方向必须在同一行并排',
      );
      expect(
        tester.getSize(upload).width,
        closeTo(tester.getSize(download).width, 0.5),
        reason: '并排按钮等宽',
      );
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
    }
  });

  testWidgets('关闭、取消与断网失败后可以多次重开数据同步面板', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    final remote = _FlakyInspectRemote();
    final repository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: _userId,
      deviceId: 'phone-a',
      deviceName: '我的手机',
    );
    try {
      await _pumpCard(tester, repository);

      // 连续开合：每次关闭后入口都能再次打开，不会留下第二层或卡住的重入。
      for (var round = 0; round < 3; round++) {
        await tester.tap(find.text('数据同步'));
        await tester.pumpAndSettle();
        expect(find.text('云端与本机'), findsOneWidget);
        await tester.tap(find.byTooltip('收起'));
        await tester.pumpAndSettle();
        expect(find.text('云端与本机'), findsNothing);
      }

      // 取消覆盖确认后立即重开。
      await tester.tap(find.text('数据同步'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('上传'));
      await tester.tap(find.text('上传'));
      await tester.pumpAndSettle();
      expect(find.text('上传并覆盖云端？'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(find.text('上传并覆盖云端？'), findsNothing);
      await tester.tap(find.text('数据同步'));
      await tester.pumpAndSettle();
      expect(find.text('云端与本机'), findsOneWidget);
      await tester.tap(find.byTooltip('收起'));
      await tester.pumpAndSettle();

      // 断网失败：错误留在面板内，可反复打开与原地重试。
      remote.failInspect = true;
      for (var round = 0; round < 2; round++) {
        await tester.tap(find.text('数据同步'));
        await tester.pumpAndSettle();
        expect(find.textContaining('同步未完成'), findsOneWidget);
        await tester.tap(find.byTooltip('收起'));
        await tester.pumpAndSettle();
      }
      remote.failInspect = false;
      await tester.tap(find.text('数据同步'));
      await tester.pumpAndSettle();
      expect(find.textContaining('同步未完成'), findsNothing);
      expect(find.text('云端暂无数据，可首次上传。'), findsOneWidget);
      await tester.tap(find.byTooltip('收起'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
    }
  });

  testWidgets('上传转入后台后重新打开只显示进度，不再叠出第二层', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    final remote = _FlakyInspectRemote()..uploadGate = Completer<void>();
    final repository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: _userId,
      deviceId: 'phone-a',
      deviceName: '我的手机',
    );
    try {
      await _pumpCard(tester, repository);
      await tester.tap(find.text('数据同步'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('上传'));
      await tester.tap(find.text('上传'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认上传'));
      await tester.pumpAndSettle();
      expect(find.text('正在上传到云端'), findsOneWidget);

      await tester.tap(find.text('转入后台'));
      await tester.pumpAndSettle();
      expect(find.text('正在上传到云端'), findsNothing);

      await tester.tap(find.byTooltip('查看同步进度'));
      await tester.pumpAndSettle();
      expect(find.text('正在上传到云端'), findsOneWidget);
      expect(find.text('云端与本机'), findsNothing, reason: '不得叠出第二层操作面板');

      remote.uploadGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('上传完成，已覆盖云端数据。'), findsOneWidget);
      expect(find.text('正在上传到云端'), findsNothing);
    } finally {
      if (remote.uploadGate?.isCompleted == false) {
        remote.uploadGate!.complete();
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
    }
  });
}

Future<void> _pumpCard(
  WidgetTester tester,
  CloudSnapshotRepository repository,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: CloudSyncCard(repository: repository, onDownloaded: () async {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _buttonWithText<T extends Widget>(String text) =>
    find.ancestor(of: find.text(text), matching: find.bySubtype<T>());

/// 打开面板只允许轻量预检；任何整库捕获都计数以便回归锁定。
class _CountingRepository extends CloudSnapshotRepository {
  _CountingRepository({
    required super.database,
    required super.remote,
    required super.userId,
    required super.deviceName,
    super.deviceId,
  });

  int localCaptures = 0;
  int inspectCalls = 0;
  int unfinishedChecks = 0;

  @override
  Future<CloudSnapshotLocalState> captureLocalState() {
    localCaptures++;
    return super.captureLocalState();
  }

  @override
  Future<CloudSnapshotMetadata?> inspectCloud() {
    inspectCalls++;
    return super.inspectCloud();
  }

  @override
  Future<bool> hasUnfinishedFlow() {
    unfinishedChecks++;
    return super.hasUnfinishedFlow();
  }
}

class _FlakyInspectRemote extends InMemoryCloudSnapshotRemote {
  bool failInspect = false;
  Completer<void>? uploadGate;

  @override
  Future<CloudSnapshotMetadata?> inspect({required String userId}) {
    if (failInspect) throw StateError('测试网络不可用');
    return super.inspect(userId: userId);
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
    await uploadGate?.future;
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
      source: source,
    );
  }
}
