import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/open_capabilities/open_capabilities_access.dart';
import 'package:pacta/src/open_capabilities/open_capabilities_page.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

import '../support/pacta_headless_screenshot.dart';
import '../support/test_database.dart';

/// T08 无头截图：开放能力页、连接设置抽屉与最近记录在 360×800 下
/// 的浅色 / 深色呈现。默认跳过，运行：
///
/// ```
/// flutter test test/tool/t08_open_capabilities_screenshots_test.dart \
///   --dart-define=PACTA_SCREENSHOTS=true
/// ```
///
/// 输出到 `.scratch/t08/`，由多模态读图复核。
const _enabled = bool.fromEnvironment('PACTA_SCREENSHOTS', defaultValue: false);
const _outDir = '.scratch/t08';
const _mcpUrl =
    'https://pacta.example/functions/v1/national-focus-mcp/mcp/readwrite';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!_enabled) return;

  testWidgets('capture', (tester) async {
    await loadPactaTestFonts();

    final repository = _ScreenshotRepository();
    final database = openTestDatabase();
    addTearDown(database.close);
    final cloud = CloudSnapshotRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: 'screenshot@example.com',
      deviceId: 'device-a',
      deviceName: 'Device A',
    );

    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    Future<void> capture(
      Size size,
      String name, {
      Brightness brightness = Brightness.light,
      TargetPlatform? platform,
      Future<void> Function(WidgetTester tester)? interact,
    }) async {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = platform;
      try {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: pactaTheme(brightness),
              home: NationalFocusAiAnalysisPage(
                mcpUrl: _mcpUrl,
                repository: repository,
                cloudSyncRepository: cloud,
              ),
            ),
          ),
        );
        await settle(tester);
        if (interact != null) {
          await interact(tester);
          await settle(tester);
        }
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          Directory(_outDir).createSync(recursive: true);
          File('$_outDir/$name.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
        debugPrint('captured $_outDir/$name.png');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 1));
      } finally {
        debugDefaultTargetPlatformOverride = previousPlatform;
      }
    }

    Future<void> openSettings(WidgetTester tester) async {
      final row = find.byKey(const ValueKey('national-focus-ai-grant-grant-1'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    Future<void> expandLongAudit(WidgetTester tester) async {
      final row = find.byKey(
        const ValueKey('national-focus-ai-audit-log-batch'),
      );
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    await capture(const Size(360, 800), '360-page-light');
    await capture(
      const Size(360, 800),
      '360-audit-light',
      interact: expandLongAudit,
    );
    await capture(
      const Size(360, 800),
      '360-settings-light',
      interact: openSettings,
    );
    await capture(
      const Size(360, 800),
      '360-page-dark',
      brightness: Brightness.dark,
    );
    await capture(
      const Size(360, 800),
      '360-audit-dark',
      brightness: Brightness.dark,
      interact: expandLongAudit,
    );
    await capture(
      const Size(360, 800),
      '360-settings-dark',
      brightness: Brightness.dark,
      interact: openSettings,
    );
    await capture(const Size(320, 800), '320-page-light');
    await capture(
      const Size(320, 800),
      '320-settings-light',
      interact: openSettings,
    );
    await capture(
      const Size(360, 800),
      '360-page-windows-light',
      platform: TargetPlatform.windows,
    );
    await capture(
      const Size(360, 800),
      '360-page-windows-dark',
      brightness: Brightness.dark,
      platform: TargetPlatform.windows,
    );
  });
}

class _ScreenshotRepository implements NationalFocusAiGrantRepository {
  _ScreenshotRepository() {
    final now = DateTime.now().toUtc();
    grants.addAll([
      NationalFocusAiGrant(
        id: 'grant-1',
        label: 'MacBook Codex',
        agentPreset: 'codex',
        scope: NationalFocusAiScope.readWrite,
        tokenPrefix: 'pacta_mcp_codex...',
        createdAt: now.subtract(const Duration(days: 12)),
        expiresAt: now.add(const Duration(days: 6)),
        lastUsedAt: now.subtract(const Duration(minutes: 4)),
        memoryAccess: GrantMemoryAccess.readWrite,
        scheduleAccess: GrantScheduleAccess.fullRead,
      ),
      NationalFocusAiGrant(
        id: 'grant-2',
        label: 'Antigravity',
        agentPreset: 'antigravity',
        scope: NationalFocusAiScope.read,
        tokenPrefix: 'pacta_mcp_anti...',
        createdAt: now.subtract(const Duration(days: 3)),
        expiresAt: now.add(const Duration(days: 27)),
        lastUsedAt: now.subtract(const Duration(hours: 5)),
        memoryAccess: GrantMemoryAccess.read,
      ),
      NationalFocusAiGrant(
        id: 'grant-3',
        label: '旧版 DSH',
        agentPreset: 'dsh',
        scope: NationalFocusAiScope.read,
        tokenPrefix: 'pacta_mcp_old...',
        createdAt: now.subtract(const Duration(days: 40)),
        expiresAt: now.subtract(const Duration(days: 2)),
      ),
    ]);
    auditLogs.addAll([
      NationalFocusAiAuditLog(
        id: 'log-batch',
        grantId: 'grant-1',
        grantLabel: 'MacBook Codex',
        toolName: 'write_national_focus_snapshot',
        actionKind: 'write',
        summary:
            '批量修改国策（12 项）：主题0；主题1；主题2；主题3；主题4；主题5；'
            '主题6；主题7；主题8；主题9；主题10；主题11',
        snapshotRevision: 45,
        createdAt: now.subtract(const Duration(days: 6)),
      ),
      NationalFocusAiAuditLog(
        id: 'log-memory',
        grantId: 'grant-1',
        grantLabel: 'MacBook Codex',
        toolName: 'write_personal_memory',
        actionKind: 'write',
        summary: '写入个人记忆（条目 3 条：低能量日；早晨精力最好；信息流灰区）',
        snapshotRevision: 44,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      NationalFocusAiAuditLog(
        id: 'log-read',
        grantId: 'grant-2',
        grantLabel: 'Antigravity',
        toolName: 'read_personal_memory',
        actionKind: 'read',
        summary: '读取个人记忆条目（按需 2 条：偏好安静；晚间效率高）',
        snapshotRevision: 44,
        createdAt: now.subtract(const Duration(hours: 6)),
      ),
      NationalFocusAiAuditLog(
        id: 'log-simple',
        grantId: 'grant-2',
        grantLabel: 'Antigravity',
        toolName: 'read_national_focus_snapshot',
        actionKind: 'read',
        summary: '读取国策快照',
        snapshotRevision: 43,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ]);
  }

  final grants = <NationalFocusAiGrant>[];
  final auditLogs = <NationalFocusAiAuditLog>[];

  @override
  Future<List<NationalFocusAiGrant>> listMyGrants() async =>
      List.unmodifiable(grants);

  @override
  Future<List<NationalFocusAiAuditLog>> listRecentAuditLogs({
    int limit = 20,
  }) async => List.unmodifiable(auditLogs.take(limit));

  @override
  Future<NationalFocusAiGrant> renameGrant(String grantId, String label) async {
    final index = grants.indexWhere((grant) => grant.id == grantId);
    return grants[index] = grants[index].copyWith(label: label.trim());
  }

  @override
  Future<NationalFocusAiGrant> extendLease(
    String grantId,
    GrantLeaseExtension extension,
  ) async {
    final index = grants.indexWhere((grant) => grant.id == grantId);
    final grant = grants[index];
    final expiresAt = switch (extension) {
      GrantLeaseExtension.sevenDays => DateTime.now().toUtc().add(
        const Duration(days: 7),
      ),
      GrantLeaseExtension.thirtyDays => DateTime.now().toUtc().add(
        const Duration(days: 30),
      ),
      GrantLeaseExtension.never => null,
    };
    return grants[index] = NationalFocusAiGrant(
      id: grant.id,
      label: grant.label,
      agentPreset: grant.agentPreset,
      scope: grant.scope,
      tokenPrefix: grant.tokenPrefix,
      createdAt: grant.createdAt,
      expiresAt: expiresAt,
      memoryAccess: grant.memoryAccess,
      scheduleAccess: grant.scheduleAccess,
    );
  }

  @override
  Future<NationalFocusAiGrant> setMemoryAccess(
    String grantId,
    GrantMemoryAccess access,
  ) async {
    final index = grants.indexWhere((grant) => grant.id == grantId);
    return grants[index] = grants[index].copyWith(memoryAccess: access);
  }

  @override
  Future<NationalFocusAiGrant> setScheduleAccess(
    String grantId,
    GrantScheduleAccess access,
  ) async {
    final index = grants.indexWhere((grant) => grant.id == grantId);
    return grants[index] = grants[index].copyWith(scheduleAccess: access);
  }

  @override
  Future<void> revokeGrant(String grantId) async {
    grants.removeWhere((grant) => grant.id == grantId);
  }

  @override
  Future<void> deleteGrant(String grantId) async {
    grants.removeWhere((grant) => grant.id == grantId);
  }

  @override
  Future<int> revokeAllGrants() async {
    final count = grants.where((grant) => grant.revokedAt == null).length;
    grants.clear();
    return count;
  }

  @override
  Future<int> clearExpiredGrants() async {
    final now = DateTime.now().toUtc();
    final expired = grants.where((grant) => grant.isExpiredAt(now)).length;
    grants.removeWhere((grant) => grant.isExpiredAt(now));
    return expired;
  }

  @override
  Future<CreatedNationalFocusAiGrant> createGrant({
    required String label,
    required NationalFocusAiScope scope,
    Duration? ttl,
    String? agentPreset,
    GrantMemoryAccess memoryAccess = GrantMemoryAccess.none,
    bool allowQueryToken = false,
  }) => throw UnimplementedError();
}
