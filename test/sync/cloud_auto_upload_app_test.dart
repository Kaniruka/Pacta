import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/auth/user_lifecycle.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_provider.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_repository.dart';
import 'package:pacta/src/sync/cloud_auto_upload.dart';
import 'package:pacta/src/sync/cloud_auto_upload_preference.dart';
import 'package:pacta/src/sync/cloud_auto_upload_queue.dart';
import 'package:pacta/src/sync/cloud_auto_upload_signal.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/time/national_focus_checkpoints.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';

const _userId = 'auto-upload-app-user';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          null,
        );
  });

  Future<void> settleUi(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> seedPendingConfirmation(PactaDatabase database) async {
    final checkpoint = nationalFocusCheckpointAtOrBefore(
      DateTime.now().toUtc(),
    );
    final marker = checkpoint.subtract(nationalFocusCheckpointPeriod);
    final seeding = LocalNationalFocusRepository(
      database: database,
      userId: _userId,
      now: () => marker,
    );
    await seeding.settleDueCheckpoints();
    final card = await seeding.createCard(
      const NationalFocusCardDraft(
        name: '每日复盘',
        triggerCondition: '坐下',
        action: '写下今天的一步',
      ),
    );
    await seeding.placeCard(cardId: card.id, parentId: null);
    await seeding.lightCard(card.id);
    await seeding.dispose();
    final settling = LocalNationalFocusRepository(
      database: database,
      userId: _userId,
      now: DateTime.now,
    );
    await settling.settleDueCheckpoints();
    await settling.dispose();
  }

  PactaApp appFor(
    PactaDatabase database,
    FakeAuthRepository auth,
    CloudSnapshotRepository repository, {
    DateTime Function()? clock,
  }) {
    final bus = CloudAutoUploadSignalBus();
    return PactaApp(
      authRepository: auth,
      cloudAutoUploadSignal: bus,
      // 应用层测试不验证去抖本身：计时器在测试区外创建，假时钟推不动它。
      cloudAutoUploadDebounce: Duration.zero,
      cloudCheckClock: clock ?? () => DateTime.utc(2026, 11, 13, 12),
      taskRepositoryFactory: (id) => LocalTaskRepository(
        database: database,
        userId: id,
        autoUploadSignal: bus.notify,
      ),
      focusRepositoryFactory: (id) => LocalFocusRepository(
        database: database,
        userId: id,
        autoUploadSignal: bus.notify,
      ),
      nationalFocusRepositoryFactory: (id) => LocalNationalFocusRepository(
        database: database,
        userId: id,
        autoUploadSignal: bus.notify,
      ),
      calendarRepositoryFactory: (id) => LocalSystemCalendarImportRepository(
        provider: const UnsupportedCalendarProvider(),
      ),
      userLifecycleRepositoryFactory: (id) => UserLifecycleRepository(
        authRepository: auth,
        localAccess: LocalUserLifecycleAccess(database: database, userId: id),
      ),
      cloudSnapshotRepositoryFactory: (id) => id == repository.userId
          ? repository
          : CloudSnapshotRepository(
              database: database,
              remote: repository.remote,
              userId: id,
              deviceName: 'Other（Windows）',
            ),
    );
  }

  testWidgets('默认开启三条开关：确认自动上传，关闭的计划通道不再触发', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1800));
    final database = PactaDatabase(NativeDatabase.memory());
    final auth = FakeAuthRepository()..signedInUser = _userId;
    final remote = _TrackingRemote();
    final repository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: _userId,
      deviceId: 'device-a',
      deviceName: 'Device A（Windows）',
      now: () => DateTime.utc(2026, 11, 13, 12),
    );
    final store = const SharedPreferencesCloudAutoUploadQueueStore();
    await seedPendingConfirmation(database);
    try {
      await tester.pumpWidget(appFor(database, auth, repository));
      await settleUi(tester);

      // 操作层的三条开关默认全部开启。
      await openProfile(tester);
      await settleUi(tester);
      await tester.tap(find.byKey(const ValueKey('my-cloud-sync-entry')));
      await settleUi(tester);
      expect(find.text('计划、日程与随手记变动'), findsOneWidget);
      expect(find.text('专注与预约结算完成'), findsOneWidget);
      expect(find.text('国策变动'), findsOneWidget);
      expect(
        tester
            .widgetList<SwitchListTile>(find.byType(SwitchListTile))
            .map((toggle) => toggle.value),
        everyElement(isTrue),
      );
      await tester.tap(find.text('计划、日程与随手记变动'));
      await settleUi(tester);
      await tester.tap(find.byTooltip('收起'));
      await settleUi(tester);

      // 国策通道仍开启：批量确认后自动上传一次。
      await openNationalFocus(tester);
      await settleUi(tester);
      expect(find.text('今日有 1 个国策节点待确认'), findsOneWidget);
      await tester.tap(find.text('今日有 1 个国策节点待确认'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      await settleUi(tester);
      expect(remote.uploadCalls, 1);
      expect(await remote.history(userId: _userId), hasLength(1));
      expect((await store.load(_userId)).hasWork, isFalse);
      expect((await const CloudAutoUploadPreference().load(_userId)), {
        CloudAutoUploadScope.focusAppointmentSettlement,
        CloudAutoUploadScope.nationalFocus,
      });

      // 计划通道已关闭：普通计划编辑不触发上传。
      await tester.tap(find.text('计划'));
      await settleUi(tester);
      await tester.tap(find.text('新建目标'));
      await settleUi(tester);
      await tester.enterText(find.widgetWithText(TextField, '目标名称'), '普通编辑');
      await tester.tap(find.text('保存'));
      await settleUi(tester);
      await tester.pump(const Duration(seconds: 30));
      await settleUi(tester);
      expect(remote.uploadCalls, 1);
      expect((await repository.loadSyncResult())!.cloudRevision, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    } finally {
      await database.close();
      await tester.binding.setSurfaceSize(null);
    }
  });

  testWidgets('未处理的云端新版本停止自动覆盖，仍需用户处理', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1800));
    final database = PactaDatabase(NativeDatabase.memory());
    final auth = FakeAuthRepository()..signedInUser = _userId;
    final remote = _TrackingRemote();
    final repository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: _userId,
      deviceId: 'device-a',
      deviceName: 'Device A（Windows）',
      now: () => DateTime.utc(2026, 11, 13, 12),
    );
    await remote.upload(
      userId: _userId,
      expectedRevision: 0,
      payload: const {'schemaVersion': 1, 'userId': _userId, 'tables': {}},
      deviceId: 'other-device',
      deviceName: '另一台设备（Windows）',
      dataUpdatedAt: DateTime.utc(2026, 11, 12),
      rowCount: 0,
    );
    remote.uploadCalls = 0;
    remote.requestIds.clear();
    await seedPendingConfirmation(database);
    try {
      await tester.pumpWidget(appFor(database, auth, repository));
      await settleUi(tester);
      // 冷启动的版本检查会先询问用户；忽略提示不构成覆盖授权。
      if (find.text('云端与本机').evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('收起'));
        await settleUi(tester);
      }
      await openNationalFocus(tester);
      await settleUi(tester);
      await tester.tap(find.text('今日有 1 个国策节点待确认'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      await settleUi(tester);
      await settleUi(tester);

      expect(remote.uploadCalls, 0);
      final queue = await const SharedPreferencesCloudAutoUploadQueueStore()
          .load(_userId);
      expect(queue.pending, isTrue);
      expect(queue.blockedReason, cloudAutoUploadUnhandledCloudReason);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    } finally {
      await database.close();
      await tester.binding.setSurfaceSize(null);
    }
  });

  testWidgets('离线确认后联网恢复时重试同一请求，只落一份备份', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1800));
    final database = PactaDatabase(NativeDatabase.memory());
    final auth = FakeAuthRepository()..signedInUser = _userId;
    final remote = _TrackingRemote()..failUploads = true;
    final repository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: _userId,
      deviceId: 'device-a',
      deviceName: 'Device A（Windows）',
      now: () => DateTime.utc(2026, 11, 13, 12),
    );
    final store = const SharedPreferencesCloudAutoUploadQueueStore();
    await seedPendingConfirmation(database);
    try {
      await tester.pumpWidget(appFor(database, auth, repository));
      await settleUi(tester);
      await openNationalFocus(tester);
      await settleUi(tester);
      await tester.tap(find.text('今日有 1 个国策节点待确认'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      await settleUi(tester);
      await settleUi(tester);
      expect(remote.uploadCalls, 1);
      final pending = await store.load(_userId);
      expect(pending.request, isNotNull);
      final requestId = pending.request!.requestId;

      remote.failUploads = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settleUi(tester);
      await settleUi(tester);

      expect(remote.requestIds, [requestId, requestId]);
      expect(await remote.history(userId: _userId), hasLength(1));
      expect((await store.load(_userId)).hasWork, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    } finally {
      await database.close();
      await tester.binding.setSurfaceSize(null);
    }
  });

  testWidgets('切换账号清除上一账号的待上传请求且不代为上传', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1800));
    final database = PactaDatabase(NativeDatabase.memory());
    final auth = _StreamingAuth()..signedInUser = _userId;
    final remote = _TrackingRemote()..failUploads = true;
    final repository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: _userId,
      deviceId: 'device-a',
      deviceName: 'Device A（Windows）',
      now: () => DateTime.utc(2026, 11, 13, 12),
    );
    final store = const SharedPreferencesCloudAutoUploadQueueStore();
    await seedPendingConfirmation(database);
    try {
      await tester.pumpWidget(appFor(database, auth, repository));
      await settleUi(tester);
      await openNationalFocus(tester);
      await settleUi(tester);
      await tester.tap(find.text('今日有 1 个国策节点待确认'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      await settleUi(tester);
      await settleUi(tester);
      expect(remote.uploadCalls, 1);
      expect((await store.load(_userId)).hasWork, isTrue);

      await auth.signOut();
      await settleUi(tester);
      await settleUi(tester);

      expect(find.byType(AuthScreen), findsOneWidget);
      expect((await store.load(_userId)).hasWork, isFalse);
      expect(remote.uploadCalls, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    } finally {
      await auth.changes.close();
      await database.close();
      await tester.binding.setSurfaceSize(null);
    }
  });
}

class _StreamingAuth extends FakeAuthRepository {
  final changes = StreamController<String?>.broadcast();

  @override
  Stream<String?> get authState => changes.stream;

  @override
  String? get currentUserIdentifier => 'device-user@example.test';

  @override
  Future<void> signOut() async {
    await super.signOut();
    changes.add(null);
  }
}

class _TrackingRemote extends InMemoryCloudSnapshotRemote {
  final List<String?> requestIds = [];
  int uploadCalls = 0;
  bool failUploads = false;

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
  }) {
    uploadCalls++;
    requestIds.add(requestId);
    if (failUploads) throw StateError('测试网络不可用');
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
