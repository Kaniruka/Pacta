import 'dart:async';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/auth/user_lifecycle.dart';
import 'package:pacta/src/calendar/calendar_provider.dart';
import 'package:pacta/src/calendar/calendar_repository.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repeat.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/sync/cloud_sync_result.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';

const _userId = 'manual-cloud-device-user';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(() {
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

  for (final delayInitialResult in [false, true]) {
    testWidgets(
      'AI manual sync refreshes the existing summary and local baseline '
      '(delayed initial result: $delayInitialResult)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1000, 1800));
        final database = PactaDatabase(NativeDatabase.memory());
        final auth = _StreamingAuthRepository()..signedInUser = _userId;
        final cloudRemote = _TrackingCloudSnapshotRemote();
        final resultStore = _DelayedInitialResultStore(delayInitialResult);
        var syncTime = DateTime(2026, 10, 26, 10, 0, 0);
        final cloudRepository = CloudSnapshotRepository(
          database: database,
          remote: cloudRemote,
          syncResultStore: resultStore,
          userId: _userId,
          deviceId: 'device-a',
          deviceName: 'Device A',
          now: () => syncTime,
        );
        try {
          await tester.pumpWidget(
            PactaApp(
              authRepository: auth,
              taskRepositoryFactory: (userId) => LocalTaskRepository(
                database: database,
                userId: userId,
                remote: InMemoryTaskRemote(),
                cloudSyncEnabled: false,
              ),
              focusRepositoryFactory: (userId) => LocalFocusRepository(
                database: database,
                userId: userId,
                remote: InMemoryFocusRemote(),
                cloudSyncEnabled: false,
              ),
              nationalFocusRepositoryFactory: (userId) =>
                  LocalNationalFocusRepository(
                    database: database,
                    userId: userId,
                    cloudSyncEnabled: false,
                  ),
              calendarRepositoryFactory: (userId) => LocalCalendarRepository(
                database: database,
                userId: userId,
                provider: const UnsupportedCalendarProvider(),
                remote: InMemoryCalendarRemote(),
                cloudSyncEnabled: false,
              ),
              userLifecycleRepositoryFactory: (id) => UserLifecycleRepository(
                authRepository: auth,
                localAccess: LocalUserLifecycleAccess(
                  database: database,
                  userId: id,
                ),
              ),
              cloudSnapshotRepositoryFactory: (_) => cloudRepository,
              displayClock: () => DateTime(2026, 10, 26, 12, 0, 0),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('我的'));
          await tester.pumpAndSettle();
          expect(find.text('尚未同步'), findsOneWidget);
          await tester.tap(find.text('开放能力'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('前往数据同步'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('查看云同步'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('上传'));
          await tester.tap(find.text('上传'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('确认上传'));
          await tester.pumpAndSettle();
          expect(find.text('上传完成，已覆盖云端数据。'), findsOneWidget);
          resultStore.release();
          await tester.pumpAndSettle();
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.text('尚未同步'), findsNothing);
          expect(find.text('2 小时前'), findsOneWidget);

          // A second successful upload must replace an already visible summary
          // and the baseline used by this still-mounted card's next preview.
          await tester.tap(find.text('计划'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('新建目标'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.widgetWithText(TextField, '目标名称'),
            'Changed between successful uploads',
          );
          await tester.tap(find.text('保存'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('我的'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('查看云同步'));
          await tester.pumpAndSettle();
          // 基线与覆盖后果只出现在所选方向的确认里。
          await tester.ensureVisible(find.text('下载'));
          await tester.tap(find.text('下载'));
          await tester.pumpAndSettle();
          expect(find.text('本机有尚未同步的修改，覆盖后无法恢复。'), findsOneWidget);
          await tester.tap(find.text('取消'));
          await tester.pumpAndSettle();
          syncTime = DateTime(2026, 10, 26, 11, 30, 0);
          await tester.tap(find.text('开放能力'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('前往数据同步'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('查看云同步'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('上传'));
          await tester.tap(find.text('上传'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('覆盖云端'));
          await tester.pumpAndSettle();
          expect(find.text('上传完成，已覆盖云端数据。'), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.text('30 分钟前'), findsOneWidget);
          expect(find.text('2 小时前'), findsNothing);
          await tester.tap(find.byTooltip('查看云同步'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('下载'));
          await tester.tap(find.text('下载'));
          await tester.pumpAndSettle();
          expect(find.text('本机自上次成功同步后没有修改；云端快照较新，可安全更新。'), findsOneWidget);
          expect(find.textContaining('本机有尚未同步的修改'), findsNothing);
          await tester.tap(find.text('取消'));
          await tester.pumpAndSettle();
          expect(find.text('30 分钟前'), findsOneWidget);
        } finally {
          resultStore.release();
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          await auth.changes.close();
          await database.close();
          await tester.binding.setSurfaceSize(null);
        }
      },
    );
  }

  testWidgets(
    'signing out during upload suppresses stale completion feedback',
    (tester) async {
      final database = PactaDatabase(NativeDatabase.memory());
      final auth = _StreamingAuthRepository()..signedInUser = _userId;
      final cloudRemote = _TrackingCloudSnapshotRemote()
        ..uploadGate = Completer<void>();
      final cloudRepository = CloudSnapshotRepository(
        database: database,
        remote: cloudRemote,
        userId: _userId,
        deviceId: 'device-a',
        deviceName: 'Device A',
      );
      try {
        await tester.pumpWidget(
          PactaApp(
            authRepository: auth,
            taskRepositoryFactory: (userId) => LocalTaskRepository(
              database: database,
              userId: userId,
              remote: InMemoryTaskRemote(),
              cloudSyncEnabled: false,
            ),
            focusRepositoryFactory: (userId) => LocalFocusRepository(
              database: database,
              userId: userId,
              remote: InMemoryFocusRemote(),
              cloudSyncEnabled: false,
            ),
            nationalFocusRepositoryFactory: (userId) =>
                LocalNationalFocusRepository(
                  database: database,
                  userId: userId,
                  cloudSyncEnabled: false,
                ),
            calendarRepositoryFactory: (userId) => LocalCalendarRepository(
              database: database,
              userId: userId,
              provider: const UnsupportedCalendarProvider(),
              remote: InMemoryCalendarRemote(),
              cloudSyncEnabled: false,
            ),
            userLifecycleRepositoryFactory: (id) => UserLifecycleRepository(
              authRepository: auth,
              localAccess: LocalUserLifecycleAccess(
                database: database,
                userId: id,
              ),
            ),
            cloudSnapshotRepositoryFactory: (_) => cloudRepository,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('我的'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('查看云同步'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('上传'));
        await tester.tap(find.text('上传'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('确认上传'));
        await tester.pumpAndSettle();
        // 进行中的同步不再占用常驻摘要；摘要保持上一次成功结果或尚未同步。
        expect(find.text('处理中…'), findsNothing);
        expect(find.text('尚未同步'), findsOneWidget);
        // 退出登录已移入《编辑资料》的「账号安全」分组；这个用例只关心上传
        // 进行中登出后的反馈抑制，因此直接调用「退出登录」按钮背后的同一个
        // 仓储动作（编辑页入口由 profile_card_test 覆盖）。
        expect(find.text('退出登录'), findsNothing, reason: '我的页不再常驻退出按钮');
        await auth.signOut();
        await tester.pumpAndSettle();
        expect(find.byType(AuthScreen), findsOneWidget);
        cloudRemote.uploadGate!.complete();
        await tester.pumpAndSettle();
        expect((await cloudRemote.inspect(userId: _userId))!.revision, 1);
        expect(find.text('上传完成，已覆盖云端数据。'), findsNothing);
        expect(find.textContaining('数据已上传，但本机同步记录未保存'), findsNothing);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await auth.changes.close();
        await database.close();
      }
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '$platform $brightness: explicit sync and persisted summary through AppShell',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1;
          addTearDown(() {
            debugDefaultTargetPlatformOverride = null;
            tester.platformDispatcher.clearPlatformBrightnessTestValue();
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });
          final database = PactaDatabase(NativeDatabase.memory());
          final cloudRemote = _TrackingCloudSnapshotRemote();
          final resultStore = _FailingResultStore();
          final cloudRepository = CloudSnapshotRepository(
            database: database,
            remote: cloudRemote,
            syncResultStore: resultStore,
            userId: _userId,
            deviceId: 'android-emulator-device',
            deviceName: 'Android emulator test mirror',
            deviceManufacturer: platform == TargetPlatform.android
                ? 'google'
                : 'ASUSTeK COMPUTER INC.',
            deviceModel: platform == TargetPlatform.android
                ? 'Pixel 8'
                : 'ASUS TUF Gaming A15 FA507UV_FA507UV',
            now: () => DateTime(2026, 10, 23, 12, 34, 56),
          );
          final taskSeeder = LocalTaskRepository(
            database: database,
            userId: _userId,
            remote: InMemoryTaskRemote(),
            cloudSyncEnabled: false,
          );
          final goal = await taskSeeder.createGoal(
            const GoalDraft(
              title: 'Device snapshot before upload',
              classification: TaskClassification.regular,
            ),
          );
          final task = await taskSeeder.createTask(
            goal.id,
            const TaskDraft(title: 'Local business row', classification: null),
          );
          await taskSeeder.dispose();

          Future<void> closeApp() async {
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await database.close();
          }

          final auth = FakeAuthRepository()..signedInUser = _userId;
          try {
            await tester.pumpWidget(
              PactaApp(
                authRepository: auth,
                taskRepositoryFactory: (userId) => LocalTaskRepository(
                  database: database,
                  userId: userId,
                  remote: InMemoryTaskRemote(),
                  cloudSyncEnabled: false,
                ),
                focusRepositoryFactory: (userId) => LocalFocusRepository(
                  database: database,
                  userId: userId,
                  remote: InMemoryFocusRemote(),
                  cloudSyncEnabled: false,
                ),
                nationalFocusRepositoryFactory: (userId) =>
                    LocalNationalFocusRepository(
                      database: database,
                      userId: userId,
                      cloudSyncEnabled: false,
                    ),
                calendarRepositoryFactory: (userId) => LocalCalendarRepository(
                  database: database,
                  userId: userId,
                  provider: const UnsupportedCalendarProvider(),
                  remote: InMemoryCalendarRemote(),
                  cloudSyncEnabled: false,
                ),
                userLifecycleRepositoryFactory: (id) => UserLifecycleRepository(
                  authRepository: auth,
                  localAccess: LocalUserLifecycleAccess(
                    database: database,
                    userId: id,
                  ),
                ),
                cloudSnapshotRepositoryFactory: (_) => cloudRepository,
                displayClock: () => DateTime(2026, 10, 23, 14, 34, 56),
              ),
            );
            await tester.pumpAndSettle();
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(seconds: 1)),
            );
            await tester.pumpAndSettle();
            expect(find.byType(AppShell), findsOneWidget);
            expect(cloudRemote.inspectCalls, 1);

            final localBeforeUpload = await cloudRepository.captureLocalState();
            expect(localBeforeUpload.rowCount, greaterThanOrEqualTo(2));

            await tester.tap(find.text('我的'));
            await tester.pumpAndSettle();
            expect(find.text('尚未同步'), findsOneWidget);
            await tester.ensureVisible(find.byTooltip('查看云同步'));
            await tester.pumpAndSettle();
            await tester.tap(find.byTooltip('查看云同步'));
            await tester.pumpAndSettle();
            expect(cloudRemote.inspectCalls, 2);
            expect(
              find.byType(BottomSheet),
              platform == TargetPlatform.android
                  ? findsOneWidget
                  : findsNothing,
            );
            // 操作面板只报来源；两端数据与首份快照的含义放在上传确认里。
            expect(find.text('云端暂无数据，可首次上传。'), findsOneWidget);
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('cloud-sync-compare-local')),
                matching: find.text('${localBeforeUpload.rowCount} 条记录'),
              ),
              findsNothing,
            );

            await tester.ensureVisible(find.text('上传'));
            await tester.tap(find.text('上传'));
            await tester.pumpAndSettle();
            expect(find.text('上传并覆盖云端？'), findsOneWidget);
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('cloud-sync-compare-local')),
                matching: find.text('${localBeforeUpload.rowCount} 条记录'),
              ),
              findsOneWidget,
            );
            expect(find.text('本机数据将作为首份云端快照。'), findsOneWidget);
            await tester.tap(find.text('确认上传'));
            await tester.pumpAndSettle();
            expect(cloudRemote.uploadCalls, 1);
            expect(find.text('上传完成，已覆盖云端数据。'), findsOneWidget);
            expect(find.text('2 小时前'), findsOneWidget);
            final successfulTime =
                (await cloudRepository.loadSyncResult())!.succeededAt;

            await (database.update(
              database.localGoals,
            )..where((row) => row.userId.equals(_userId))).write(
              const LocalGoalsCompanion(
                title: Value('Local-only edit to replace'),
              ),
            );
            await tester.tap(find.byTooltip('查看云同步'));
            await tester.pumpAndSettle();
            expect(
              find.text('云端来源：Android emulator test mirror'),
              findsOneWidget,
            );
            // 来源只显示名称与平台；厂商型号不再单列。
            expect(find.textContaining('设备标识'), findsNothing);
            expect(find.textContaining('google · Pixel 8'), findsNothing);
            expect(find.text('本机有尚未同步的修改，覆盖后无法恢复。'), findsNothing);
            expect(
              (await cloudRepository.loadSyncResult())!.succeededAt,
              successfulTime,
            );
            await tester.ensureVisible(find.text('下载'));
            await tester.tap(find.text('下载'));
            await tester.pumpAndSettle();
            expect(find.text('下载并覆盖本机？'), findsOneWidget);
            expect(find.text('本机有尚未同步的修改，覆盖后无法恢复。'), findsOneWidget);
            final failResultSave =
                platform == TargetPlatform.windows &&
                brightness == Brightness.dark;
            resultStore.failSave = failResultSave;
            await tester.tap(find.text('覆盖本机'));
            await tester.pumpAndSettle();
            expect(cloudRemote.downloadCalls, 1);
            if (failResultSave) {
              expect(find.textContaining('数据已下载，但本机同步记录未保存'), findsWidgets);
              expect(find.textContaining('同步未完成'), findsNothing);
              expect(resultStore.successfulSaves, 1);
              await tester.tap(find.text('关闭'));
              await tester.pumpAndSettle();
              // 目标/任务的完整列表在计划页；看板只保留摘要。
              await tester.tap(find.text('计划'));
              await tester.pumpAndSettle();
              expect(
                find.text('Device snapshot before upload'),
                findsOneWidget,
              );
              expect(find.text('Local-only edit to replace'), findsNothing);
              expect(
                (await cloudRepository.loadSyncResult())!.succeededAt,
                successfulTime,
              );
              return;
            }
            expect(find.text('下载完成，已覆盖本机数据。'), findsOneWidget);

            final restoredGoal = await (database.select(
              database.localGoals,
            )..where((row) => row.userId.equals(_userId))).getSingle();
            expect(restoredGoal.title, 'Device snapshot before upload');
            await tester.tap(find.text('看板'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('我的'));
            await tester.pumpAndSettle();
            expect(find.text('2 小时前'), findsOneWidget);
            await cloudRemote.publishOtherDevice();
            await tester.tap(find.byTooltip('查看云同步'));
            await tester.pumpAndSettle();
            expect(find.textContaining('设备标识'), findsNothing);
            await tester.tap(find.text('关闭'));
            await tester.pumpAndSettle();
            // 待处理版本不再占用常驻摘要；摘要仍是上次成功同步相对时间。
            expect(find.text('2 小时前'), findsOneWidget);
            expect(find.textContaining('有待处理'), findsNothing);
            expect(
              (await cloudRepository.loadSyncResult())!.succeededAt,
              successfulTime,
            );
            final focusSeeder = LocalFocusRepository(
              database: database,
              userId: _userId,
              remote: InMemoryFocusRemote(),
              cloudSyncEnabled: false,
            );
            await focusSeeder.startAppointment(
              taskId: task.id,
              mode: FocusChainMode.regular,
              duration: const Duration(minutes: 25),
            );
            await tester.tap(find.byTooltip('查看云同步'));
            await tester.pumpAndSettle();
            expect(find.text('本机有未结束的专注或预约，请先处理后再下载。'), findsOneWidget);
            expect(
              tester
                  .widget<FilledButton>(find.widgetWithText(FilledButton, '下载'))
                  .onPressed,
              isNull,
            );
            await tester.ensureVisible(find.text('上传'));
            await tester.tap(find.text('上传'));
            await tester.pumpAndSettle();
            expect(find.text('上传并覆盖云端？'), findsOneWidget);
            await tester.tap(find.text('取消'));
            await tester.pumpAndSettle();
            await focusSeeder.dispose();
            await tester.tap(find.byTooltip('查看云同步'));
            await tester.pumpAndSettle();
            await tester.ensureVisible(find.text('上传'));
            await tester.tap(find.text('上传'));
            await tester.pumpAndSettle();
            await (database.update(
              database.localGoals,
            )..where((row) => row.userId.equals(_userId))).write(
              const LocalGoalsCompanion(title: Value('Changed after preview')),
            );
            await tester.tap(find.text('覆盖云端'));
            await tester.pumpAndSettle();
            expect(find.textContaining('请重新查看云端数据后再选择方向'), findsOneWidget);
            await tester.tap(find.text('关闭'));
            await tester.pumpAndSettle();
            expect(cloudRemote.uploadCalls, 1);
            expect(
              (await cloudRepository.loadSyncResult())!.succeededAt,
              successfulTime,
            );
            cloudRemote.failInspect = true;
            await tester.tap(find.byTooltip('查看云同步'));
            await tester.pumpAndSettle();
            expect(find.textContaining('同步未完成'), findsOneWidget);
            expect(
              (await cloudRepository.loadSyncResult())!.succeededAt,
              successfulTime,
            );
            expect(tester.takeException(), isNull);
          } finally {
            await closeApp();
            debugDefaultTargetPlatformOverride = null;
          }
        },
      );
    }
  }

  testWidgets('重复日程的例外与截断经 AppShell 手动云同步完整往返', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final deviceA = PactaDatabase(NativeDatabase.memory());
    final deviceB = PactaDatabase(NativeDatabase.memory());
    final remote = _TrackingCloudSnapshotRemote();
    final auth = FakeAuthRepository()..signedInUser = _userId;

    // A 机：真实仓储造出"仅本次例外 + 本次及以后截断"的重复日程。
    final schedulesA = LocalScheduleRepository(
      database: deviceA,
      userId: _userId,
      now: () => DateTime.utc(2026, 11, 15, 1),
    );
    final series = await schedulesA.createRecurringSchedule(
      draft: ScheduleDraft(
        title: '周会',
        window: ScheduleWindow.timed(
          startsAt: DateTime.utc(2026, 11, 16, 1),
          endsAt: DateTime.utc(2026, 11, 16, 2),
        ),
      ),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.daily,
        endDate: '2026-11-20',
      ),
      timeZoneId: 'Asia/Shanghai',
    );
    await schedulesA.editRecurringSchedule(
      series.occurrences[1].id,
      draft: ScheduleDraft(
        title: '一对一',
        window: ScheduleWindow.timed(
          startsAt: DateTime.utc(2026, 11, 17, 2),
          endsAt: DateTime.utc(2026, 11, 17, 2, 30),
        ),
      ),
      scope: ScheduleRepeatScope.onlyThis,
    );
    await schedulesA.editRecurringSchedule(
      series.occurrences[2].id,
      draft: ScheduleDraft(
        title: '新周会',
        window: ScheduleWindow.timed(
          startsAt: DateTime.utc(2026, 11, 18, 3),
          endsAt: DateTime.utc(2026, 11, 18, 4),
        ),
      ),
      scope: ScheduleRepeatScope.thisAndFuture,
    );
    await schedulesA.dispose();

    Future<void> pumpApp(
      PactaDatabase database,
      CloudSnapshotRepository cloudRepository,
    ) async {
      await tester.pumpWidget(
        PactaApp(
          authRepository: auth,
          taskRepositoryFactory: (userId) => LocalTaskRepository(
            database: database,
            userId: userId,
            remote: InMemoryTaskRemote(),
            cloudSyncEnabled: false,
          ),
          focusRepositoryFactory: (userId) => LocalFocusRepository(
            database: database,
            userId: userId,
            remote: InMemoryFocusRemote(),
            cloudSyncEnabled: false,
          ),
          nationalFocusRepositoryFactory: (userId) =>
              LocalNationalFocusRepository(
                database: database,
                userId: userId,
                cloudSyncEnabled: false,
              ),
          calendarRepositoryFactory: (userId) => LocalCalendarRepository(
            database: database,
            userId: userId,
            provider: const UnsupportedCalendarProvider(),
            remote: InMemoryCalendarRemote(),
            cloudSyncEnabled: false,
          ),
          userLifecycleRepositoryFactory: (id) => UserLifecycleRepository(
            authRepository: auth,
            localAccess: LocalUserLifecycleAccess(
              database: database,
              userId: id,
            ),
          ),
          cloudSnapshotRepositoryFactory: (_) => cloudRepository,
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    Future<void> closeApp() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }

    final cloudA = CloudSnapshotRepository(
      database: deviceA,
      remote: remote,
      userId: _userId,
      deviceId: 'device-a',
      deviceName: 'Device A',
      now: () => DateTime(2026, 11, 15, 7),
    );
    try {
      await pumpApp(deviceA, cloudA);
      expect(find.byType(AppShell), findsOneWidget);
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('上传'));
      await tester.tap(find.text('上传'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认上传'));
      await tester.pumpAndSettle();
      expect(find.text('上传完成，已覆盖云端数据。'), findsOneWidget);
      await closeApp();

      final cloudB = CloudSnapshotRepository(
        database: deviceB,
        remote: remote,
        userId: _userId,
        deviceId: 'device-b',
        deviceName: 'Device B',
        now: () => DateTime(2026, 11, 15, 9),
      );
      await pumpApp(deviceB, cloudB);
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('查看云同步'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('下载'));
      await tester.tap(find.text('下载'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('覆盖本机'));
      await tester.pumpAndSettle();
      expect(find.text('下载完成，已覆盖本机数据。'), findsOneWidget);

      // B 机上真正的往返结果：规则分区、例外与截断后的实例。
      final schedulesB = LocalScheduleRepository(
        database: deviceB,
        userId: _userId,
        now: () => DateTime.utc(2026, 11, 15, 9),
      );
      addTearDown(schedulesB.dispose);
      final rules = await schedulesB.getRecurrenceRules();
      expect(rules, hasLength(2));
      final ordered = [...rules]
        ..sort((left, right) => left.firstDate.compareTo(right.firstDate));
      expect(ordered.first.endDate, '2026-11-17');
      expect(ordered.last.firstDate, '2026-11-18');
      expect(ordered.last.endDate, '2026-11-20');

      final restored = await schedulesB.getSchedules(
        from: DateTime.utc(2026, 11, 15),
        to: DateTime.utc(2026, 11, 21),
      );
      String label(Schedule schedule) =>
          '${schedule.recurrenceDate}:${schedule.title}';
      expect(restored.map(label), [
        '2026-11-16:周会',
        '2026-11-17:一对一',
        '2026-11-18:新周会',
        '2026-11-19:新周会',
        '2026-11-20:新周会',
      ]);
      expect(restored[1].isRecurrenceException, isTrue);
      expect(restored[1].isRecurring, isTrue);
      expect(restored[2].isRecurrenceException, isFalse);
    } finally {
      await closeApp();
      await deviceA.close();
      await deviceB.close();
    }
  });
}

class _TrackingCloudSnapshotRemote extends InMemoryCloudSnapshotRemote {
  Completer<void>? uploadGate;
  bool failInspect = false;
  Future<void> publishOtherDevice() async {
    final snapshot = await super.download(userId: _userId);
    await super.upload(
      userId: _userId,
      expectedRevision: snapshot.revision,
      payload: snapshot.payload!,
      deviceId: 'other-device',
      deviceName: '另一台设备',
      dataUpdatedAt: snapshot.dataUpdatedAt,
      rowCount: snapshot.rowCount,
    );
  }

  int inspectCalls = 0;
  int uploadCalls = 0;
  int downloadCalls = 0;

  @override
  Future<CloudSnapshotMetadata?> inspect({required String userId}) {
    inspectCalls++;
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
  }) async {
    uploadCalls++;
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
    );
  }

  @override
  Future<CloudSnapshotMetadata> download({required String userId}) {
    downloadCalls++;
    return super.download(userId: userId);
  }
}

class _FailingResultStore extends CloudSyncResultStore {
  bool failSave = false;
  int successfulSaves = 0;
  @override
  Future<void> save(String userId, CloudSyncResult result) async {
    if (failSave) throw StateError('disk full');
    await super.save(userId, result);
    successfulSaves++;
  }
}

class _StreamingAuthRepository extends FakeAuthRepository {
  final changes = StreamController<String?>.broadcast();
  @override
  Stream<String?> get authState => changes.stream;
  @override
  Future<void> signOut() async {
    await super.signOut();
    changes.add(null);
  }
}

/// Models an older disk read finishing after another entry saved a new result.
class _DelayedInitialResultStore extends CloudSyncResultStore {
  _DelayedInitialResultStore(this.delayInitialResult);

  final bool delayInitialResult;
  final _release = Completer<void>();
  bool _firstRead = true;

  void release() {
    if (!_release.isCompleted) _release.complete();
  }

  @override
  Future<CloudSyncResult?> load(String userId) async {
    final delay = _firstRead && delayInitialResult;
    _firstRead = false;
    final result = await super.load(userId);
    if (delay) await _release.future;
    return result;
  }
}
