import 'dart:async';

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
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_expressive_loading_indicator.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';
import 'package:pacta/src/ui/pacta_modal_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _statusCardKey = ValueKey('cloud-sync-status-card');
const _switchesCardKey = ValueKey('cloud-sync-auto-upload-card');
const _historyCardKey = ValueKey('cloud-sync-history-card');

void main() {
  testWidgets('云端与本机抽屉：三张主题底色卡片对齐 20dp 外基准线与 16dp 内边距', (tester) async {
    final fixture = await _pumpModal(tester, brightness: Brightness.light);
    try {
      final theme = Theme.of(tester.element(find.text('云端与本机')));
      final surfaces = PactaSurfaces.of(
        tester.element(find.byKey(_statusCardKey)),
      );

      // 顶栏标题与关闭图标共用 20dp 外基准线，并在同一行严格垂直居中。
      final titleRect = tester.getRect(find.text('云端与本机'));
      final closeRect = tester.getRect(find.byIcon(Icons.keyboard_arrow_down));
      expect(titleRect.left, moreOrLessEquals(20, epsilon: 0.01));
      expect(closeRect.right, moreOrLessEquals(393 - 20, epsilon: 0.01));
      expect(
        (titleRect.center.dy - closeRect.center.dy).abs(),
        lessThan(1),
        reason: '无副标题态标题与收回按钮垂直居中，不出现按钮下沉',
      );

      // 三张卡片外缘与顶栏同一条外边距，并各自使用主题画布底色。
      final statusRect = tester.getRect(find.byKey(_statusCardKey));
      final switchesRect = tester.getRect(find.byKey(_switchesCardKey));
      final historyRect = tester.getRect(find.byKey(_historyCardKey));
      for (final rect in [statusRect, switchesRect, historyRect]) {
        expect(rect.left, moreOrLessEquals(20, epsilon: 0.01));
        expect(rect.right, moreOrLessEquals(393 - 20, epsilon: 0.01));
      }
      expect(statusRect.bottom, lessThan(switchesRect.top));
      expect(switchesRect.bottom, lessThan(historyRect.top));
      expect(
        historyRect.top - switchesRect.bottom,
        moreOrLessEquals(24, epsilon: 0.01),
        reason: '无标题「历史备份」独立入口卡使用跨组大间距，不黏连开关组',
      );
      for (final key in [_statusCardKey, _switchesCardKey, _historyCardKey]) {
        final material = tester.widget<Material>(
          find
              .descendant(of: find.byKey(key), matching: find.byType(Material))
              .first,
        );
        expect(material.color, surfaces.page);
      }
      expect(surfaces.page, isNot(surfaces.card));

      // 顶部卡片：云端状态与上传/下载收进同一张卡片，双方向同为描边按钮。
      final cloudIcon = tester.getRect(find.byIcon(Icons.cloud_outlined));
      final sourceText = find.text('家里的电脑（Windows）');
      expect(sourceText, findsOneWidget);
      expect(find.textContaining('云端来源：'), findsNothing);
      final sourceRect = tester.getRect(sourceText);
      expect(
        cloudIcon.left,
        moreOrLessEquals(statusRect.left + 16, epsilon: 0.01),
      );
      expect(
        sourceRect.left,
        moreOrLessEquals(cloudIcon.right + 16, epsilon: 0.01),
      );
      expect(_lineCount(tester, sourceText), 1, reason: '设备名由云图标表达来源，单行显示不折行');
      final upload = find.widgetWithText(OutlinedButton, '上传');
      final download = find.widgetWithText(OutlinedButton, '下载');
      expect(upload, findsOneWidget);
      expect(download, findsOneWidget);
      final uploadRect = tester.getRect(upload);
      final downloadRect = tester.getRect(download);
      expect(
        uploadRect.left,
        moreOrLessEquals(statusRect.left + 16, epsilon: 0.01),
      );
      expect(
        downloadRect.right,
        moreOrLessEquals(statusRect.right - 16, epsilon: 0.01),
      );
      expect(
        uploadRect.width,
        moreOrLessEquals(downloadRect.width, epsilon: 0.5),
      );
      expect(uploadRect.top, moreOrLessEquals(downloadRect.top, epsilon: 0.5));
      expect(uploadRect.right, lessThan(downloadRect.left));
      final statusTexts = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(_statusCardKey),
              matching: find.byType(Text),
            ),
          )
          .where(
            (text) => !const {'家里的电脑（Windows）', '上传', '下载'}.contains(text.data),
          );
      final updatedText = statusTexts.single;
      expect(
        uploadRect.top - tester.getRect(find.byWidget(updatedText)).bottom,
        moreOrLessEquals(12, epsilon: 0.01),
        reason: '设备更新时间到操作按钮行使用 12dp 紧凑卡内节奏',
      );
      expect(
        find.descendant(
          of: find.byKey(_statusCardKey),
          matching: find.byType(FilledButton),
        ),
        findsNothing,
        reason: '有云端数据时两个方向都以描边次级按钮呈现',
      );

      // 自动上传：主题色分区标题贴齐卡片左缘，开关行使用应用主题的分段卡片。
      expect(find.byType(PactaSectionHeader), findsOneWidget);
      final sectionLabel = tester.widget<Text>(find.text('自动上传'));
      expect(sectionLabel.style?.color, theme.colorScheme.primary);
      expect(sectionLabel.style?.fontWeight, PactaFonts.medium);
      expect(
        sectionLabel.style?.fontSize,
        theme.textTheme.titleSmall?.fontSize,
      );
      expect(
        tester.getRect(find.text('自动上传')).left,
        moreOrLessEquals(statusRect.left, epsilon: 0.01),
      );
      expect(find.text('专注与预约结算完成'), findsOneWidget);
      expect(find.text('专注 / 预约结算完成'), findsNothing);
      final switchTitle = tester.getRect(find.text('计划、日程与随手记变动'));
      expect(
        switchTitle.left,
        moreOrLessEquals(switchesRect.left + 16, epsilon: 0.01),
      );
      expect(
        find.descendant(
          of: find.byKey(_switchesCardKey),
          matching: find.byType(Divider),
        ),
        findsNothing,
        reason: '应用主题的分组用 2dp 透明间隙分段，不用 Divider',
      );
      final segments = tester
          .widgetList<Material>(
            find.descendant(
              of: find.byKey(_switchesCardKey),
              matching: find.byType(Material),
            ),
          )
          .toList();
      expect(segments, hasLength(3), reason: '三条开关各自成段');
      for (final material in segments) {
        expect(material.color, surfaces.page);
        expect(material.clipBehavior, Clip.antiAlias);
        expect(material.shape, isA<RoundedRectangleBorder>());
      }
      final radii = [
        for (final material in segments)
          (material.shape! as RoundedRectangleBorder).borderRadius,
      ];
      expect(
        radii[0],
        const BorderRadius.vertical(
          top: Radius.circular(20),
          bottom: Radius.circular(4),
        ),
      );
      expect(
        radii[1],
        const BorderRadius.vertical(
          top: Radius.circular(4),
          bottom: Radius.circular(4),
        ),
      );
      expect(
        radii[2],
        const BorderRadius.vertical(
          top: Radius.circular(4),
          bottom: Radius.circular(20),
        ),
      );
      final segmentRects = [
        for (final material in segments)
          tester.getRect(find.byWidget(material)),
      ];
      for (var index = 1; index < segmentRects.length; index++) {
        expect(
          segmentRects[index].top,
          moreOrLessEquals(segmentRects[index - 1].bottom + 2, epsilon: 0.01),
          reason: '相邻段之间留 2dp 页底透出的透明间隙',
        );
      }

      // 历史备份：独立卡片，图标、文案与箭头共用 16dp 内边距。
      final historyIcon = tester.getRect(find.byIcon(Icons.history));
      final historyText = tester.getRect(find.text('历史备份'));
      final historyChevron = tester.getRect(find.byIcon(Icons.chevron_right));
      expect(
        historyIcon.left,
        moreOrLessEquals(historyRect.left + 16, epsilon: 0.01),
      );
      expect(
        historyText.left,
        moreOrLessEquals(historyIcon.right + 16, epsilon: 0.01),
      );
      expect(
        historyChevron.right,
        moreOrLessEquals(historyRect.right - 16, epsilon: 0.01),
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('暗色主题下三张卡片仍以主题画布底色与抽屉表面分层', (tester) async {
    final fixture = await _pumpModal(tester, brightness: Brightness.dark);
    try {
      final surfaces = PactaSurfaces.of(
        tester.element(find.byKey(_statusCardKey)),
      );
      expect(surfaces.page, isNot(surfaces.card));
      for (final key in [_statusCardKey, _switchesCardKey, _historyCardKey]) {
        final material = tester.widget<Material>(
          find
              .descendant(of: find.byKey(key), matching: find.byType(Material))
              .first,
        );
        expect(material.color, surfaces.page);
      }
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });
  testWidgets('360dp 窄屏下三张卡片、双向按钮与分区标题仍共用 20/16dp 基准线', (tester) async {
    const width = 360.0;
    final fixture = await _pumpModal(
      tester,
      brightness: Brightness.light,
      size: const Size(width, 800),
    );
    try {
      final titleRect = tester.getRect(find.text('云端与本机'));
      final closeRect = tester.getRect(find.byIcon(Icons.keyboard_arrow_down));
      expect(titleRect.left, moreOrLessEquals(20, epsilon: 0.01));
      expect(closeRect.right, moreOrLessEquals(width - 20, epsilon: 0.01));

      final statusRect = tester.getRect(find.byKey(_statusCardKey));
      for (final key in [_statusCardKey, _switchesCardKey, _historyCardKey]) {
        final rect = tester.getRect(find.byKey(key));
        expect(rect.left, moreOrLessEquals(20, epsilon: 0.01));
        expect(rect.right, moreOrLessEquals(width - 20, epsilon: 0.01));
      }
      expect(
        tester.getRect(find.text('自动上传')).left,
        moreOrLessEquals(statusRect.left, epsilon: 0.01),
      );
      expect(
        tester.getRect(find.text('计划、日程与随手记变动')).left,
        moreOrLessEquals(statusRect.left + 16, epsilon: 0.01),
      );
      final sourceText = find.text('家里的电脑（Windows）');
      expect(sourceText, findsOneWidget);
      expect(find.textContaining('云端来源：'), findsNothing);
      expect(_lineCount(tester, sourceText), 1, reason: '360dp 窄屏下设备名仍单行显示');

      final uploadRect = tester.getRect(
        find.widgetWithText(OutlinedButton, '上传'),
      );
      final downloadRect = tester.getRect(
        find.widgetWithText(OutlinedButton, '下载'),
      );
      expect(
        uploadRect.width,
        moreOrLessEquals(downloadRect.width, epsilon: 0.5),
      );
      expect(uploadRect.top, moreOrLessEquals(downloadRect.top, epsilon: 0.5));
      expect(
        downloadRect.right,
        moreOrLessEquals(statusRect.right - 16, epsilon: 0.01),
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('加载中状态收在顶部卡片内并对齐 20/16dp 基准线', (tester) async {
    final fixture = await _pumpModal(
      tester,
      brightness: Brightness.light,
      remote: _PendingInspectRemote(),
      initialReady: false,
      settleOnOpen: false,
    );
    try {
      const loadingText = '正在读取云端与本机状态…';
      expect(find.text(loadingText), findsNothing);
      final statusCard = find.byKey(_statusCardKey);
      final loadingIndicator = find.descendant(
        of: statusCard,
        matching: find.byType(PactaExpressiveLoadingIndicator),
      );
      expect(loadingIndicator, findsOneWidget);
      final statusRect = tester.getRect(statusCard);
      expect(statusRect.left, moreOrLessEquals(20, epsilon: 0.01));
      expect(statusRect.right, moreOrLessEquals(393 - 20, epsilon: 0.01));
      expect(
        tester.getCenter(loadingIndicator).dx,
        moreOrLessEquals(statusRect.center.dx, epsilon: 0.01),
      );
      expect(
        tester.getRect(find.byKey(_switchesCardKey)).left,
        moreOrLessEquals(statusRect.left, epsilon: 0.01),
      );
      expect(
        tester.getRect(find.byKey(_historyCardKey)).left,
        moreOrLessEquals(statusRect.left, epsilon: 0.01),
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });

  testWidgets('读取失败状态收在顶部卡片内并保留重试入口', (tester) async {
    final fixture = await _pumpModal(
      tester,
      brightness: Brightness.light,
      remote: _FailingInspectRemote(),
      initialReady: false,
    );
    try {
      final failureText = find.textContaining('同步未完成：');
      expect(failureText, findsOneWidget);
      expect(find.text('重试'), findsOneWidget);
      final statusRect = tester.getRect(find.byKey(_statusCardKey));
      expect(statusRect.left, moreOrLessEquals(20, epsilon: 0.01));
      expect(statusRect.right, moreOrLessEquals(393 - 20, epsilon: 0.01));
      expect(
        tester.getRect(failureText).left,
        moreOrLessEquals(statusRect.left + 16, epsilon: 0.01),
      );
      expect(
        tester.getRect(find.widgetWithText(TextButton, '重试')).left,
        moreOrLessEquals(statusRect.left + 16, epsilon: 0.01),
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await fixture.dispose();
    }
  });
}

int _lineCount(WidgetTester tester, Finder finder) {
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    maxLines: paragraph.maxLines,
    locale: paragraph.locale,
    textAlign: paragraph.textAlign,
  )..layout(maxWidth: paragraph.size.width);
  final count = painter.computeLineMetrics().length;
  painter.dispose();
  return count;
}

class _PendingInspectRemote extends InMemoryCloudSnapshotRemote {
  final Completer<CloudSnapshotMetadata?> _inspect =
      Completer<CloudSnapshotMetadata?>();

  @override
  Future<CloudSnapshotMetadata?> inspect({required String userId}) =>
      _inspect.future;
}

class _FailingInspectRemote extends InMemoryCloudSnapshotRemote {
  @override
  Future<CloudSnapshotMetadata?> inspect({required String userId}) async {
    throw StateError('offline');
  }
}

class _ModalFixture {
  const _ModalFixture({required this.database, required this.coordinator});

  final PactaDatabase database;
  final CloudAutoUploadCoordinator coordinator;

  Future<void> dispose() async {
    coordinator.dispose();
    await database.close();
  }
}

Future<_ModalFixture> _pumpModal(
  WidgetTester tester, {
  required Brightness brightness,
  Size size = const Size(393, 873),
  InMemoryCloudSnapshotRemote? remote,
  bool initialReady = true,
  bool settleOnOpen = true,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final database = PactaDatabase(NativeDatabase.memory());
  final repository = CloudSnapshotRepository(
    database: database,
    remote: remote ?? InMemoryCloudSnapshotRemote(),
    userId: 'layout-user',
    deviceId: 'phone-a',
    deviceName: '我的手机（Android）',
  );
  final coordinator = CloudAutoUploadCoordinator(
    userId: 'layout-user',
    repository: repository,
    preference: const CloudAutoUploadPreference(),
    queueStore: InMemoryCloudAutoUploadQueueStore(),
    canAccess: () async => true,
    isAccessible: () async => true,
  );
  await coordinator.load();
  final local = CloudSnapshotLocalState(
    fingerprint: 'v2:layout',
    payload: const <String, dynamic>{},
    rowCount: 3,
    dataUpdatedAt: DateTime.utc(2026, 12, 14, 9),
    hasUnfinishedFlow: false,
  );
  final cloud = CloudSnapshotMetadata(
    revision: 1,
    deviceId: 'desktop-a',
    deviceName: '家里的电脑（Windows）',
    dataUpdatedAt: DateTime.utc(2026, 12, 14, 8),
    uploadedAt: DateTime.utc(2026, 12, 14, 8),
    rowCount: 5,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: pactaTheme(brightness),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () {
                showPactaModalSheet<void>(
                  context: context,
                  builder: (_) => CloudSyncOperationsModal(
                    sheet: true,
                    repository: repository,
                    versionCheck: null,
                    autoUpload: coordinator,
                    resultError: null,
                    initialLocal: local,
                    initialCloud: cloud,
                    initialReady: initialReady,
                  ),
                );
              },
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('打开'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  if (settleOnOpen) await tester.pumpAndSettle();
  return _ModalFixture(database: database, coordinator: coordinator);
}
