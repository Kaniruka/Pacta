import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/app/app_providers.dart';
import 'package:pacta/src/profile/my_page.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/sync/cloud_sync_result.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/disabled_notifications.dart';
import '../support/fake_auth_repository.dart';
import '../support/test_database.dart';

const _userId = 'my-zone-user';

void main() {
  late PactaDatabase database;
  late CloudSnapshotRepository cloud;
  late RecordingNotificationLifecycleService notifications;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    database = openTestDatabase();
    cloud = CloudSnapshotRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: _userId,
      deviceId: 'device-a',
      deviceName: 'Phone A',
      now: () => DateTime.utc(2026, 11, 20, 4),
    );
    notifications = RecordingNotificationLifecycleService();
    await database
        .into(database.localProfileAccounts)
        .insertOnConflictUpdate(
          LocalProfileAccountsCompanion.insert(
            userId: _userId,
            displayName: const Value('时区用户'),
            timeZoneId: const Value('Pacific/Kiritimati'),
            timeZoneRevision: const Value(1),
            updatedAt: DateTime.utc(2026, 11, 1),
          ),
        );
    // 40 天前的一次成功同步：超过「N 天前」的阈值，摘要改按账号时区
    // 呈现月日。UTC 2026-10-10 12:00 在 UTC+14 已是 10 月 11 日，在
    // 设备常用的 UTC+8 则仍是 10 月 10 日，足以区分两个时区。
    await const CloudSyncResultStore().save(
      _userId,
      CloudSyncResult(
        succeededAt: DateTime.utc(2026, 10, 10, 12),
        localFingerprint: null,
        cloudRevision: 1,
      ),
    );
  });

  tearDown(() => database.close());

  testWidgets('我的页同步摘要按账号显示时区换算，而不是设备时区', (tester) async {
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = FakeAuthRepository()..signedInUser = _userId;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          profileRepositoryFactoryProvider.overrideWithValue(
            (userId) =>
                LocalProfileRepository(database: database, userId: userId),
          ),
          cloudSnapshotRepositoryFactoryProvider.overrideWithValue(
            (_) => cloud,
          ),
          focusNotificationServiceProvider.overrideWithValue(notifications),
          displayClockProvider.overrideWithValue(
            () => DateTime.utc(2026, 11, 20, 4),
          ),
        ],
        child: MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: const Scaffold(body: MyPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 账号时区是 UTC+14：10-10 12:00 UTC 落在当地 10 月 11 日；若仍按
    // 设备时区（UTC+8/UTC）呈现会得到 10 月 10 日。
    expect(find.text('10月11日'), findsOneWidget);
    expect(find.text('10月10日'), findsNothing);
  });
}
