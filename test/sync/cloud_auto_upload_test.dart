import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/sync/cloud_auto_upload.dart';
import 'package:pacta/src/sync/cloud_auto_upload_preference.dart';
import 'package:pacta/src/sync/cloud_auto_upload_queue.dart';
import 'package:pacta/src/sync/cloud_auto_upload_signal.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _userId = 'auto-upload-user';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late PactaDatabase database;
  late _TrackingRemote remote;
  late CloudSnapshotRepository repository;
  late InMemoryCloudAutoUploadQueueStore store;
  var requestCounter = 0;

  Future<void> seedGoal(String title) async {
    final tasks = LocalTaskRepository(database: database, userId: _userId);
    await tasks.createGoal(
      GoalDraft(title: title, classification: TaskClassification.regular),
    );
    await tasks.dispose();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    requestCounter = 0;
    database = PactaDatabase(NativeDatabase.memory());
    remote = _TrackingRemote();
    store = InMemoryCloudAutoUploadQueueStore();
    repository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: _userId,
      deviceId: 'device-a',
      deviceName: 'Device A（Windows）',
    );
    await seedGoal('默认目标');
  });

  tearDown(() async {
    await database.close();
  });

  CloudAutoUploadCoordinator coordinatorFor({
    bool Function()? accessible,
    CloudSnapshotRepository? target,
    Duration debounceDuration = Duration.zero,
  }) => CloudAutoUploadCoordinator(
    userId: _userId,
    repository: target ?? repository,
    preference: const CloudAutoUploadPreference(),
    queueStore: store,
    canAccess: () async => accessible?.call() ?? true,
    isAccessible: () async => accessible?.call() ?? true,
    debounceDuration: debounceDuration,
    requestIdFactory: () => 'request-${++requestCounter}',
  );

  Future<void> publishOtherDevice(int expectedRevision) => remote.upload(
    userId: _userId,
    expectedRevision: expectedRevision,
    payload: const {'schemaVersion': 7, 'userId': _userId, 'tables': {}},
    deviceId: 'other',
    deviceName: '另一台设备（Windows）',
    dataUpdatedAt: DateTime.utc(2026, 12, 13),
    rowCount: 0,
  );

  test('三条自动上传通道默认全部开启', () async {
    final coordinator = coordinatorFor();
    addTearDown(coordinator.dispose);
    await coordinator.load();
    expect(coordinator.enabledScopes, CloudAutoUploadScope.values.toSet());
    expect(coordinator.isEnabled(CloudAutoUploadScope.nationalFocus), isTrue);
  });

  test('计划变动上传一次，内容未变时不重复生成备份', () async {
    final coordinator = coordinatorFor();
    addTearDown(coordinator.dispose);

    await coordinator.enqueue(CloudAutoUploadScope.planScheduleNotes);
    expect(remote.uploadCalls, 1);
    expect(remote.sources, ['auto']);
    expect(remote.requestIds, ['request-1']);
    final saved = await repository.loadSyncResult();
    expect(saved!.cloudRevision, 1);
    expect((await store.load(_userId)).hasWork, isFalse);

    await coordinator.enqueue(CloudAutoUploadScope.planScheduleNotes);
    expect(remote.uploadCalls, 1);
  });

  test('每个通道独立开关：关闭计划不影响国策', () async {
    final coordinator = coordinatorFor();
    addTearDown(coordinator.dispose);
    await coordinator.setScopeEnabled(
      CloudAutoUploadScope.planScheduleNotes,
      false,
    );

    await coordinator.enqueue(CloudAutoUploadScope.planScheduleNotes);
    expect(remote.uploadCalls, 0);
    expect((await store.load(_userId)).hasWork, isFalse);

    await coordinator.enqueue(CloudAutoUploadScope.nationalFocus);
    expect(remote.uploadCalls, 1);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'pacta.device.cloud_auto_upload.planScheduleNotes.enabled.$_userId',
      ),
      isFalse,
    );
  });

  test('关闭全部通道取消待传标记与去抖定时器', () async {
    final coordinator = coordinatorFor(
      debounceDuration: const Duration(milliseconds: 50),
    );
    addTearDown(coordinator.dispose);
    await coordinator.enqueue(CloudAutoUploadScope.planScheduleNotes);
    expect((await store.load(_userId)).pending, isTrue);

    await coordinator.setScopeEnabled(
      CloudAutoUploadScope.planScheduleNotes,
      false,
    );
    await coordinator.setScopeEnabled(
      CloudAutoUploadScope.focusAppointmentSettlement,
      false,
    );
    await coordinator.setScopeEnabled(
      CloudAutoUploadScope.nationalFocus,
      false,
    );
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(remote.uploadCalls, 0);
    expect((await store.load(_userId)).hasWork, isFalse);
  });

  test('待传状态只写轻量标记，快照在真正上传时才采集', () async {
    final coordinator = CloudAutoUploadCoordinator(
      userId: _userId,
      repository: repository,
      preference: const CloudAutoUploadPreference(),
      queueStore: const SharedPreferencesCloudAutoUploadQueueStore(),
      canAccess: () async => true,
      isAccessible: () async => true,
      debounceDuration: const Duration(milliseconds: 50),
    );
    addTearDown(coordinator.dispose);
    await coordinator.enqueue(CloudAutoUploadScope.nationalFocus);

    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(
      'pacta.device.cloud_auto_upload.queue.$_userId',
    )!;
    expect(raw.contains('payload'), isFalse);
    expect(raw.contains('tables'), isFalse);
    expect(remote.uploadCalls, 0);

    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(remote.uploadCalls, 1);
    expect(remote.payloads.single['schemaVersion'], 7);
  });

  test('默认去抖为 25 秒，窗口内连续变动合并为一次上传', () async {
    final defaultCoordinator = CloudAutoUploadCoordinator(
      userId: _userId,
      repository: repository,
      preference: const CloudAutoUploadPreference(),
      queueStore: store,
      canAccess: () async => true,
      isAccessible: () async => true,
    );
    expect(defaultCoordinator.debounceDuration, const Duration(seconds: 25));
    defaultCoordinator.dispose();

    final debounced = coordinatorFor(
      debounceDuration: const Duration(milliseconds: 60),
    );
    addTearDown(debounced.dispose);
    await debounced.enqueue(CloudAutoUploadScope.planScheduleNotes);
    await Future<void>.delayed(const Duration(milliseconds: 25));
    await seedGoal('第二次');
    await debounced.enqueue(CloudAutoUploadScope.planScheduleNotes);
    await Future<void>.delayed(const Duration(milliseconds: 25));
    await seedGoal('第三次');
    await debounced.enqueue(CloudAutoUploadScope.planScheduleNotes);

    expect(remote.uploadCalls, 0);
    await Future<void>.delayed(const Duration(milliseconds: 110));
    expect(remote.uploadCalls, 1);
    final payload = (await remote.download(userId: _userId)).payload!;
    expect(payload['tables']['local_goals'], hasLength(3));
  });

  test('退到后台时跳过剩余去抖窗口立刻补传', () async {
    final coordinator = coordinatorFor(
      debounceDuration: const Duration(seconds: 25),
    );
    addTearDown(coordinator.dispose);
    await coordinator.enqueue(CloudAutoUploadScope.focusAppointmentSettlement);
    expect(remote.uploadCalls, 0);

    await coordinator.flushOnBackground();
    expect(remote.uploadCalls, 1);
    expect((await store.load(_userId)).hasWork, isFalse);
  });

  test('本机从未同步过而云端已有版本：暂停自动上传，不覆盖云端', () async {
    await publishOtherDevice(0);
    final coordinator = coordinatorFor();
    addTearDown(coordinator.dispose);

    await coordinator.enqueue(CloudAutoUploadScope.planScheduleNotes);

    expect(remote.uploadCalls, 1);
    expect(coordinator.blockedReason, cloudAutoUploadUnhandledCloudReason);
    expect((await remote.inspect(userId: _userId))!.revision, 1);
  });

  test('服务端 PT409：立即暂停并保留云端新版本', () async {
    final coordinator = coordinatorFor();
    addTearDown(coordinator.dispose);
    await coordinator.enqueue(CloudAutoUploadScope.planScheduleNotes);
    expect((await repository.loadSyncResult())!.cloudRevision, 1);

    await seedGoal('另一台设备之前的数据');
    remote.throwRevisionChangedOnNextUpload = true;
    await coordinator.enqueue(CloudAutoUploadScope.planScheduleNotes);

    expect(coordinator.blockedReason, cloudAutoUploadUnhandledCloudReason);
    final cloud = await remote.inspect(userId: _userId);
    expect(cloud!.revision, 1);
  });

  test('离线时保留轻量待传标记，恢复后补传', () async {
    var online = false;
    final coordinator = coordinatorFor(accessible: () => online);
    addTearDown(coordinator.dispose);
    await coordinator.enqueue(CloudAutoUploadScope.planScheduleNotes);
    expect(remote.uploadCalls, 0);
    expect((await store.load(_userId)).pending, isTrue);

    online = true;
    await coordinator.trigger();
    expect(remote.uploadCalls, 1);
    expect((await store.load(_userId)).hasWork, isFalse);
  });

  test('应答丢失且本机未变：用同一请求身份重试且不重复落档', () async {
    final first = coordinatorFor();
    addTearDown(first.dispose);
    remote.loseNextResponse = true;
    await first.enqueue(CloudAutoUploadScope.planScheduleNotes);
    expect(remote.uploadCalls, 1);
    expect((await store.load(_userId)).request, isNotNull);

    final second = coordinatorFor();
    addTearDown(second.dispose);
    await second.trigger();
    expect(remote.requestIds, ['request-1', 'request-1']);
    expect((await store.load(_userId)).hasWork, isFalse);
    expect(await remote.history(userId: _userId), hasLength(1));
  });

  test('上传失败且本机已变：不冒用旧请求身份，云端未动时按新内容上传', () async {
    final first = coordinatorFor();
    addTearDown(first.dispose);
    remote.failUploads = true;
    await first.enqueue(CloudAutoUploadScope.planScheduleNotes);
    expect((await store.load(_userId)).request, isNotNull);
    expect(await remote.inspect(userId: _userId), isNull);

    remote.failUploads = false;
    await seedGoal('失败后的新编辑');
    final second = coordinatorFor();
    addTearDown(second.dispose);
    await second.trigger();

    expect(remote.requestIds, ['request-1', 'request-2']);
    expect((await second.repository.loadSyncResult())!.cloudRevision, 1);
  });

  test('恢复备份或手动同步会取消已合并的待传意图', () async {
    final coordinator = coordinatorFor(
      debounceDuration: const Duration(milliseconds: 40),
    );
    addTearDown(coordinator.dispose);
    await coordinator.enqueue(CloudAutoUploadScope.nationalFocus);

    await coordinator.cancelPending();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(remote.uploadCalls, 0);
    expect((await store.load(_userId)).hasWork, isFalse);
  });

  test('服务端淘汰旧请求时暂停并给出提示，不再自动重试', () async {
    final coordinator = coordinatorFor();
    addTearDown(coordinator.dispose);
    remote.loseNextResponse = true;
    await coordinator.enqueue(CloudAutoUploadScope.planScheduleNotes);
    remote.rejectRequestIds = true;

    await coordinator.trigger();
    expect(coordinator.blockedReason, isNotNull);
    final calls = remote.uploadCalls;
    await coordinator.trigger();
    expect(remote.uploadCalls, calls);
  });
}

class _TrackingRemote extends InMemoryCloudSnapshotRemote {
  final List<String?> requestIds = [];
  final List<String?> sources = [];
  final List<Map<String, dynamic>> payloads = [];
  int uploadCalls = 0;
  bool failUploads = false;
  bool loseNextResponse = false;
  bool rejectRequestIds = false;
  bool throwRevisionChangedOnNextUpload = false;
  Completer<void>? uploadGate;
  final Completer<void> uploadStarted = Completer<void>();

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
    requestIds.add(requestId);
    sources.add(source);
    payloads.add(payload);
    if (rejectRequestIds && requestId != null) {
      throw CloudUploadRequestEvicted();
    }
    if (!uploadStarted.isCompleted) uploadStarted.complete();
    final gate = uploadGate;
    if (gate != null) await gate.future;
    if (failUploads) throw StateError('测试网络不可用');
    if (throwRevisionChangedOnNextUpload) {
      throwRevisionChangedOnNextUpload = false;
      throw CloudUploadRevisionChanged();
    }
    final saved = await super.upload(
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
    if (loseNextResponse) {
      loseNextResponse = false;
      throw StateError('响应丢失');
    }
    return saved;
  }
}
