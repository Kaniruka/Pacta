import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/sync/cloud_auto_upload.dart';
import 'package:pacta/src/sync/cloud_auto_upload_preference.dart';
import 'package:pacta/src/sync/cloud_auto_upload_queue.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/sync/cloud_sync_operations_modal.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pacta_headless_screenshot.dart';

/// 无头截图：云同步操作面板的三条自动上传开关（360dp 窄屏，亮/暗）。
///
/// 默认跳过，运行：
///
/// ```
/// flutter test test/tool/v07_t07_sync_modal_screenshots_test.dart \
///   --dart-define=PACTA_SCREENSHOTS=true
/// ```
///
/// 输出到 `.scratch/v07-t07/`，由多模态读图复核。
const _enabled = bool.fromEnvironment('PACTA_SCREENSHOTS', defaultValue: false);
const _outDir = '.scratch/v07-t07';
const _user = 'shot-user';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!_enabled) return;

  late PactaDatabase database;
  late CloudAutoUploadCoordinator coordinator;
  late CloudSnapshotRepository repository;
  late CloudSnapshotLocalState initialLocal;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    database = PactaDatabase(NativeDatabase.memory());
    repository = CloudSnapshotRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: _user,
      deviceId: 'shot-device',
      deviceName: '验收电脑（Windows）',
    );
    coordinator = CloudAutoUploadCoordinator(
      userId: _user,
      repository: repository,
      preference: const CloudAutoUploadPreference(),
      queueStore: InMemoryCloudAutoUploadQueueStore(),
      canAccess: () async => true,
      isAccessible: () async => true,
    );
    final tasks = LocalTaskRepository(database: database, userId: _user);
    await tasks.createGoal(
      const GoalDraft(
        title: '把季度复盘写完',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.dispose();
    initialLocal = await repository.captureLocalState();
  });

  tearDown(() async {
    coordinator.dispose();
    await database.close();
  });

  Future<void> capture(WidgetTester tester, Brightness brightness) async {
    final boundaryKey = GlobalKey();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(brightness),
        home: RepaintBoundary(
          key: boundaryKey,
          child: Scaffold(
            body: Center(
              child: CloudSyncOperationsModal(
                sheet: false,
                repository: repository,
                versionCheck: null,
                autoUpload: coordinator,
                resultError: null,
                initialLocal: initialLocal,
                initialCloud: null,
                initialReady: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('计划、日程与随手记变动'), findsOneWidget);
    expect(find.text('专注与预约结算完成'), findsOneWidget);
    expect(find.text('国策变动'), findsOneWidget);

    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final directory = Directory(_outDir);
      await directory.create(recursive: true);
      final name = brightness == Brightness.light ? 'light' : 'dark';
      await File('$_outDir/cloud_sync_modal_$name.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('云同步操作面板自动上传开关截图', (tester) async {
    await loadPactaTestFonts();
    await capture(tester, Brightness.light);
    await capture(tester, Brightness.dark);
  });
}
