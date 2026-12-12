import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/sync/cloud_snapshot_fallback_remotes.dart';
import 'package:pacta/src/sync/cloud_snapshot_history.dart';

const _userId = 'folding-user';

void main() {
  late DateTime now;
  late InMemoryCloudSnapshotRemote remote;

  setUp(() {
    now = DateTime.utc(2026, 12, 13, 9);
    remote = InMemoryCloudSnapshotRemote(now: () => now);
  });

  Future<int> upload({required String? source}) async {
    final history = await remote.history(userId: _userId);
    final current = await remote.inspect(userId: _userId);
    final saved = await remote.upload(
      userId: _userId,
      expectedRevision: current?.revision ?? 0,
      payload: {'schemaVersion': 7, 'userId': _userId, 'tables': {}},
      deviceId: 'device-a',
      deviceName: '设备（Windows）',
      dataUpdatedAt: now,
      rowCount: 0,
      source: source,
    );
    expect(saved.revision, greaterThan(current?.revision ?? 0));
    expect(history.length, lessThanOrEqualTo(cloudSnapshotHistoryLimit));
    return saved.revision;
  }

  test('窗口内的连续自动上传原地折叠为一个历史槽位', () async {
    final manual = await upload(source: 'manual');
    final firstAuto = await upload(source: 'auto');
    now = now.add(const Duration(minutes: 5));
    final secondAuto = await upload(source: 'auto');
    now = now.add(const Duration(minutes: 5));
    final thirdAuto = await upload(source: 'auto');

    final history = await remote.history(userId: _userId);
    expect(history.map((entry) => entry.revision), [thirdAuto, manual]);
    expect(history.any((entry) => entry.revision == firstAuto), isFalse);
    expect(history.any((entry) => entry.revision == secondAuto), isFalse);

    // 被折叠掉的旧自动版本不再可单独恢复。
    await expectLater(
      remote.downloadRevision(userId: _userId, revision: firstAuto),
      throwsStateError,
    );
  });

  test('手动上传始终占独立槽位，不被自动折叠覆盖', () async {
    final firstManual = await upload(source: 'manual');
    now = now.add(const Duration(minutes: 2));
    final auto = await upload(source: 'auto');
    now = now.add(const Duration(minutes: 2));
    final secondManual = await upload(source: 'manual');
    now = now.add(const Duration(minutes: 2));
    final foldedAuto = await upload(source: 'auto');

    final history = await remote.history(userId: _userId);
    expect(history.map((entry) => entry.revision), [
      foldedAuto,
      secondManual,
      firstManual,
    ]);
    expect(history.any((entry) => entry.revision == auto), isFalse);
  });

  test('超出折叠窗口的自动上传开启新的自动槽位', () async {
    final manual = await upload(source: 'manual');
    final firstAuto = await upload(source: 'auto');
    now = now.add(
      cloudSnapshotAutoUploadFoldingWindow + const Duration(minutes: 1),
    );
    final laterAuto = await upload(source: 'auto');

    final history = await remote.history(userId: _userId);
    expect(history.map((entry) => entry.revision), [
      laterAuto,
      firstAuto,
      manual,
    ]);
  });

  test('15 份上限仍然生效，折叠保护跨日备份', () async {
    final manual = await upload(source: 'manual');
    for (var index = 0; index < 20; index++) {
      now = now.add(const Duration(minutes: 1));
      await upload(source: 'auto');
    }

    final history = await remote.history(userId: _userId);
    expect(history, hasLength(2));
    expect(
      history.any((entry) => entry.revision == manual),
      isTrue,
      reason: '自动上传折叠后不挤掉手动备份',
    );
  });
}
