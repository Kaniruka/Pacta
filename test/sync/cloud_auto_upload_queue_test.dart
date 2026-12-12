import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/sync/cloud_auto_upload_queue.dart';
import 'package:pacta/src/sync/cloud_auto_upload_signal.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _userA = 'user-a';
const _userB = 'user-b';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('待上传状态只保存轻量标记与请求身份，不保存任何业务载荷', () async {
    const store = SharedPreferencesCloudAutoUploadQueueStore();
    final intentAt = DateTime.utc(2026, 11, 13, 12);
    await store.save(
      _userA,
      const CloudAutoUploadQueue()
          .recordIntent(CloudAutoUploadScope.planScheduleNotes, intentAt)
          .recordIntent(CloudAutoUploadScope.nationalFocus, intentAt),
    );

    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(
      'pacta.device.cloud_auto_upload.queue.$_userA',
    )!;
    expect(raw.contains('payload'), isFalse);
    expect(raw.contains('"tables"'), isFalse);
    expect(raw.length, lessThan(512));

    final queue = await store.load(_userA);
    expect(queue.pending, isTrue);
    expect(queue.dirtyScopes, {
      CloudAutoUploadScope.planScheduleNotes,
      CloudAutoUploadScope.nationalFocus,
    });
    expect(queue.requestedAt, intentAt);
    expect(queue.request, isNull);

    final attempt = CloudAutoUploadAttempt(
      requestId: 'request-1',
      fingerprint: 'v7:0000000000000001',
      expectedRevision: 4,
      startedAt: DateTime.utc(2026, 11, 13, 12, 1),
      attempted: true,
    );
    await store.save(
      _userA,
      queue.startRequest(attempt, servedThrough: queue.pendingSequence),
    );
    final reloaded = const SharedPreferencesCloudAutoUploadQueueStore();
    final started = await reloaded.load(_userA);
    expect(started.pending, isFalse);
    expect(started.request!.requestId, 'request-1');
    expect(started.request!.fingerprint, attempt.fingerprint);
    expect(started.request!.expectedRevision, 4);
    expect(started.request!.attempted, isTrue);
    expect((await reloaded.load(_userB)).hasWork, isFalse);
  });

  test('重复意图按通道合并，阻塞原因保留到明确清除', () {
    var queue = const CloudAutoUploadQueue()
        .recordIntent(
          CloudAutoUploadScope.planScheduleNotes,
          DateTime.utc(2026, 11, 13, 8),
        )
        .recordIntent(
          CloudAutoUploadScope.planScheduleNotes,
          DateTime.utc(2026, 11, 13, 9),
        )
        .recordIntent(
          CloudAutoUploadScope.focusAppointmentSettlement,
          DateTime.utc(2026, 11, 13, 9, 5),
        );
    expect(queue.pending, isTrue);
    expect(queue.requestedAt, DateTime.utc(2026, 11, 13, 8));
    expect(queue.pendingSequence, 3);

    queue = queue.block('云端有新版本');
    expect(queue.hasWork, isTrue);
    expect(queue.blockedReason, '云端有新版本');

    final attempt = CloudAutoUploadAttempt(
      requestId: 'request-2',
      fingerprint: 'v7:0000000000000002',
      expectedRevision: 0,
      startedAt: DateTime.utc(2026, 11, 13, 9, 6),
      attempted: true,
    );
    final started = queue.startRequest(
      attempt,
      servedThrough: queue.pendingSequence,
    );
    expect(started.request, attempt);
    expect(started.pending, isFalse);
    expect(started.blockedReason, '云端有新版本');
    expect(queue.clearRequest().request, isNull);
    expect(queue.clearRequest().pending, isTrue);
    expect(queue.reset().hasWork, isFalse);
    expect(queue.reset().blockedReason, isNull);
  });

  test('关闭单个通道只移除它自己的待传标记', () {
    final queue = const CloudAutoUploadQueue()
        .recordIntent(
          CloudAutoUploadScope.planScheduleNotes,
          DateTime.utc(2026, 11, 13, 8),
        )
        .recordIntent(
          CloudAutoUploadScope.nationalFocus,
          DateTime.utc(2026, 11, 13, 8),
        );
    final withoutPlan = queue.withoutScope(
      CloudAutoUploadScope.planScheduleNotes,
    );
    expect(withoutPlan.dirtyScopes, {CloudAutoUploadScope.nationalFocus});
    expect(withoutPlan.pending, isTrue);
    expect(
      withoutPlan.withoutScope(CloudAutoUploadScope.nationalFocus).hasWork,
      isFalse,
    );
  });

  test('开始请求与清除只消费自己负责的意图，不吞掉更晚的确认', () {
    final first = const CloudAutoUploadQueue().recordIntent(
      CloudAutoUploadScope.planScheduleNotes,
      DateTime.utc(2026, 11, 13, 8),
    );
    final servedThrough = first.pendingSequence;
    final second = first.recordIntent(
      CloudAutoUploadScope.planScheduleNotes,
      DateTime.utc(2026, 11, 13, 8, 5),
    );
    expect(second.pendingSequence, servedThrough + 1);

    final attempt = CloudAutoUploadAttempt(
      requestId: 'request-3',
      fingerprint: 'v7:0000000000000003',
      expectedRevision: 2,
      startedAt: DateTime.utc(2026, 11, 13, 8, 6),
      attempted: true,
    );
    final started = second.startRequest(attempt, servedThrough: servedThrough);
    expect(started.pending, isTrue);
    expect(started.requestedAt, DateTime.utc(2026, 11, 13, 8));

    final cleared = second.clearPending(through: servedThrough);
    expect(cleared.pending, isTrue);

    final ownOnly = first.startRequest(attempt, servedThrough: servedThrough);
    expect(ownOnly.pending, isFalse);
    expect(ownOnly.requestedAt, isNull);
    expect(
      second.clearPending(through: second.pendingSequence).pending,
      isFalse,
    );
  });

  test('意图序号跨实例保留，重置后归零', () async {
    const store = SharedPreferencesCloudAutoUploadQueueStore();
    await store.save(
      _userA,
      const CloudAutoUploadQueue()
          .recordIntent(
            CloudAutoUploadScope.planScheduleNotes,
            DateTime.utc(2026, 11, 13, 8),
          )
          .recordIntent(
            CloudAutoUploadScope.nationalFocus,
            DateTime.utc(2026, 11, 13, 9),
          ),
    );
    final reloaded = await const SharedPreferencesCloudAutoUploadQueueStore()
        .load(_userA);
    expect(reloaded.pendingSequence, 2);
    expect(reloaded.reset().pendingSequence, 0);
  });

  test('损坏或非对象内容按空队列处理，不抛类型错误', () async {
    SharedPreferences.setMockInitialValues({
      'pacta.device.cloud_auto_upload.queue.$_userA': '{"dirtyScopes": "yes"}',
      'pacta.device.cloud_auto_upload.queue.$_userB': '[1,2,3]',
    });
    const store = SharedPreferencesCloudAutoUploadQueueStore();
    expect((await store.load(_userA)).hasWork, isFalse);
    expect((await store.load(_userB)).hasWork, isFalse);
  });

  test('旧版带载荷的队列按空队列处理，不恢复整份载荷', () async {
    SharedPreferences.setMockInitialValues({
      'pacta.device.cloud_auto_upload.queue.$_userA':
          '{"pending":true,"request":{"payload":{"tables":{}}}}',
    });
    const store = SharedPreferencesCloudAutoUploadQueueStore();
    final queue = await store.load(_userA);
    expect(queue.hasWork, isFalse);
  });

  test('清空后不再保留该用户的键', () async {
    const store = SharedPreferencesCloudAutoUploadQueueStore();
    await store.save(
      _userA,
      const CloudAutoUploadQueue().recordIntent(
        CloudAutoUploadScope.planScheduleNotes,
        DateTime.utc(2026, 11, 13),
      ),
    );
    await store.clear(_userA);
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString('pacta.device.cloud_auto_upload.queue.$_userA'),
      isNull,
    );
  });

  test('按用户枚举队列所有者', () async {
    const store = SharedPreferencesCloudAutoUploadQueueStore();
    await store.save(
      _userA,
      const CloudAutoUploadQueue().recordIntent(
        CloudAutoUploadScope.planScheduleNotes,
        DateTime.utc(2026, 11, 13),
      ),
    );
    expect(await store.userIds(), [_userA]);
  });
}
