import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/app/pacta_floating_nav_bar.dart';
import 'package:pacta/src/auth/user_lifecycle.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/open_capabilities/open_capabilities_access.dart';
import 'package:pacta/src/open_capabilities/open_capabilities_client_icons.dart';
import 'package:pacta/src/open_capabilities/open_capabilities_page.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../support/button_visual_geometry.dart';
import '../support/fake_auth_repository.dart';
import '../support/test_database.dart';

void main() {
  const mcpUrl = 'https://pacta.example/functions/v1/national-focus-mcp/mcp';
  String? copiedText;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String;
          }
          return null;
        });
  });

  tearDown(() {
    copiedText = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          null,
        );
  });

  testWidgets('创建只读与读写连接、切换多端配置格式并撤销单个与全部连接', (tester) async {
    final grants = _FakeNationalFocusAiGrantRepository();

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();

    final page = await _openMyAiPage(tester);
    expect(
      find.descendant(of: page, matching: find.text('外部工具接入')),
      findsOneWidget,
    );
    expect(find.text('尚未创建连接'), findsOneWidget);

    // 1. 创建默认 Antigravity 只读连接
    await tester.tap(find.byKey(const ValueKey('national-focus-ai-create')));
    await tester.pumpAndSettle();
    final submitButton = find.byKey(
      const ValueKey('national-focus-ai-submit-create'),
    );
    await tester.ensureVisible(submitButton);
    await tester.pumpAndSettle();
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('连接已创建'), findsOneWidget);
    expect(grants.createdCalls.length, 1);
    expect(grants.createdCalls.first.scope, NationalFocusAiScope.read);
    expect(grants.createdCalls.first.allowQueryToken, isFalse);
    // 请求头连接的结果页不提供切换到「URL 令牌」，避免复制出服务端必拒的地址。
    expect(find.widgetWithText(ChoiceChip, 'URL 令牌'), findsNothing);

    // 切换到 Claude Code 并复制配置
    await tester.tap(find.widgetWithText(ChoiceChip, 'Claude Code').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-copy-config')),
    );
    await tester.pumpAndSettle();
    expect(
      copiedText,
      contains('claude mcp add --transport http pacta-national-focus'),
    );
    expect(copiedText, contains('$mcpUrl/readonly'));
    expect(copiedText, contains('Bearer pacta_mcp_'));

    // 复制令牌
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-copy-token')),
    );
    await tester.pumpAndSettle();
    expect(copiedText, startsWith('pacta_mcp_'));

    final doneButton = find.byKey(
      const ValueKey('national-focus-ai-sheet-done'),
    );
    await tester.ensureVisible(doneButton);
    await tester.pumpAndSettle();
    await tester.tap(doneButton);
    await tester.pumpAndSettle();
    // 同名预设不再重复展示两次 Antigravity，标题行不再挂多余「只读 / 生效中」胶囊。
    expect(find.text('Antigravity'), findsOneWidget);
    expect(find.text('(Antigravity)'), findsNothing);
    expect(find.text('生效中'), findsNothing);
    expect(find.text('未开记忆'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('national-focus-ai-grant-grant-1')),
        matching: find.byIcon(Icons.chevron_right),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('到期'), findsOneWidget);
    expect(find.text('尚未使用'), findsOneWidget);
    expect(find.byType(NationalFocusClientIcon), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('national-focus-ai-grant-grant-1')),
        matching: find.byIcon(Icons.psychology_outlined),
      ),
      findsNothing,
    );

    // 点击顶卡「内置技能」按钮可查看内置技能清单弹窗。
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-builtin-skills')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('national-focus-ai-builtin-skills-dialog')),
      findsOneWidget,
    );
    expect(find.text('better-national-focus'), findsOneWidget);
    expect(find.text('personal-memory'), findsOneWidget);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();

    // 2. 创建第二个连接：Codex 读写 + 永不过期
    await tester.tap(find.byKey(const ValueKey('national-focus-ai-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Codex').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('读写'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, '永不过期'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '永不过期'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(submitButton);
    await tester.pumpAndSettle();
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-copy-config')),
    );
    await tester.pumpAndSettle();
    expect(copiedText, contains('[mcp_servers.pacta_national_focus]'));
    expect(copiedText, contains('$mcpUrl/readwrite'));

    await tester.ensureVisible(doneButton);
    await tester.pumpAndSettle();
    await tester.tap(doneButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('永不过期'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('national-focus-ai-revoke-all')),
      findsOneWidget,
    );

    // 3. 从「连接设置」撤销单个连接后立即从列表移除。
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-grant-grant-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        const ValueKey('national-focus-ai-connection-settings-revoke'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('撤销「Antigravity」？'), findsOneWidget);
    await tester.tap(find.text('确认撤销'));
    await tester.pumpAndSettle();
    expect(grants.revokeCalls, ['grant-1']);
    expect(find.text('Antigravity'), findsNothing);
    expect(find.text('已撤销'), findsNothing);

    // 4. 再创建一个带自定义有效期（12 小时）的连接并测试全部撤销
    await tester.tap(find.byKey(const ValueKey('national-focus-ai-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'DSH').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('national-focus-ai-ttl-custom')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-ttl-custom')),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('national-focus-ai-ttl-custom-value')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('national-focus-ai-ttl-custom-value')),
      '12',
    );
    await tester.tap(find.text('小时'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(submitButton);
    await tester.pumpAndSettle();
    await tester.tap(submitButton);
    await tester.pumpAndSettle();
    expect(grants.createdCalls.last.ttl, const Duration(hours: 12));
    await tester.ensureVisible(doneButton);
    await tester.pumpAndSettle();
    await tester.tap(doneButton);
    await tester.pumpAndSettle();

    final revokeAllButton = find.byKey(
      const ValueKey('national-focus-ai-revoke-all'),
    );
    await tester.ensureVisible(revokeAllButton);
    await tester.pumpAndSettle();
    await tester.tap(revokeAllButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '全部撤销'));
    await tester.pumpAndSettle();
    expect(grants.revokeAllCalls, 1);
    expect(find.text('尚未创建连接'), findsOneWidget);
  });

  testWidgets('创建连接默认不可访问个人记忆，只读主权限不能选择可读写记忆', (tester) async {
    final grants = _FakeNationalFocusAiGrantRepository();

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();
    await _openMyAiPage(tester);

    await tester.tap(find.byKey(const ValueKey('national-focus-ai-create')));
    await tester.pumpAndSettle();
    final memorySelector = find.byKey(
      const ValueKey('national-focus-ai-memory-access'),
    );
    await tester.ensureVisible(memorySelector);
    await tester.pumpAndSettle();

    // 默认主权限为只读：记忆权限默认不可访问，可读写段不可选。
    final initial = tester.widget<SegmentedButton<GrantMemoryAccess>>(
      memorySelector,
    );
    expect(initial.selected, {GrantMemoryAccess.none});
    final readWriteSegment = initial.segments
        .where((segment) => segment.value == GrantMemoryAccess.readWrite)
        .single;
    expect(readWriteSegment.enabled, isFalse);

    await tester.tap(find.text('可读写记忆'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SegmentedButton<GrantMemoryAccess>>(memorySelector)
          .selected,
      {GrantMemoryAccess.none},
    );

    // 切到可读写主权限后可以选可读写记忆；再切回只读时收敛为仅读。
    await tester.tap(find.text('读写'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('可读写记忆'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SegmentedButton<GrantMemoryAccess>>(memorySelector)
          .selected,
      {GrantMemoryAccess.readWrite},
    );
    await tester.tap(find.text('只读'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SegmentedButton<GrantMemoryAccess>>(memorySelector)
          .selected,
      {GrantMemoryAccess.read},
    );

    final submitButton = find.byKey(
      const ValueKey('national-focus-ai-submit-create'),
    );
    await tester.ensureVisible(submitButton);
    await tester.pumpAndSettle();
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(grants.createdCalls.length, 1);
    expect(grants.createdCalls.first.scope, NationalFocusAiScope.read);
    expect(grants.createdCalls.first.memoryAccess, GrantMemoryAccess.read);
  });

  testWidgets('生效中连接在「连接设置」里就地调整记忆权限并提示重连', (tester) async {
    final now = DateTime.now().toUtc();
    final grants = _FakeNationalFocusAiGrantRepository()
      ..grants.addAll([
        NationalFocusAiGrant(
          id: 'memory-none',
          label: '只读连接',
          agentPreset: 'codex',
          scope: NationalFocusAiScope.read,
          tokenPrefix: 'pacta_mcp_mn...',
          createdAt: now.subtract(const Duration(days: 1)),
          memoryAccess: GrantMemoryAccess.none,
        ),
        NationalFocusAiGrant(
          id: 'memory-read',
          label: '读写连接',
          agentPreset: 'dsh',
          scope: NationalFocusAiScope.readWrite,
          tokenPrefix: 'pacta_mcp_mr...',
          createdAt: now.subtract(const Duration(days: 2)),
          memoryAccess: GrantMemoryAccess.none,
        ),
      ]);

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();
    final page = await _openMyAiPage(tester);

    expect(find.byType(NationalFocusClientIcon), findsNWidgets(2));
    expect(find.text('未开记忆'), findsNothing);
    // 客户端已由专属图标区分，标题旁不再重复括号预设文案。
    expect(find.text('(Codex)'), findsNothing);
    expect(find.text('(DSH)'), findsNothing);

    // 只读连接只能提升到仅读记忆：可读写段被禁用。
    await _scrollUntilVisible(
      tester,
      page,
      find.byKey(const ValueKey('national-focus-ai-grant-memory-none')),
    );
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-grant-memory-none')),
    );
    await tester.pumpAndSettle();
    final memorySelector = find.byKey(
      const ValueKey('national-focus-ai-connection-settings-memory'),
    );
    final initial = tester.widget<SegmentedButton<GrantMemoryAccess>>(
      memorySelector,
    );
    expect(initial.selected, {GrantMemoryAccess.none});
    expect(
      initial.segments
          .where((segment) => segment.value == GrantMemoryAccess.readWrite)
          .single
          .enabled,
      isFalse,
    );
    await tester.tap(find.text('仅读记忆'));
    await tester.pumpAndSettle();
    expect(grants.setMemoryAccessCalls, [
      ('memory-none', GrantMemoryAccess.read),
    ]);
    expect(find.text('已更新个人记忆权限，外部客户端可能需要重连才能看到变化。'), findsOneWidget);
    final closeButton = find.byKey(
      const ValueKey('national-focus-ai-connection-settings-close'),
    );
    await tester.ensureVisible(closeButton);
    await tester.pumpAndSettle();
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('national-focus-ai-connection-settings')),
      findsNothing,
    );

    // 读写连接可以提升到可读写记忆；失败时不破坏当前值。
    await _scrollUntilVisible(tester, page, find.text('读写连接'));
    await tester.tap(find.text('读写连接'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('national-focus-ai-connection-settings')),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('可读写记忆'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('可读写记忆'));
    await tester.pumpAndSettle();
    expect(grants.setMemoryAccessCalls.last, (
      'memory-read',
      GrantMemoryAccess.readWrite,
    ));
    grants.setMemoryAccessError = NationalFocusAiAccessError('42501');
    final memoryNoneSegment = find.descendant(
      of: memorySelector,
      matching: find.text('不可访问'),
    );
    await tester.ensureVisible(memoryNoneSegment);
    await tester.pumpAndSettle();
    await tester.tap(memoryNoneSegment);
    await tester.pumpAndSettle();
    expect(find.text('当前账号状态不允许执行此操作，请重新登录后重试。'), findsOneWidget);
  });

  testWidgets('自然过期的连接默认折叠在底部，支持单条删除与一键清空', (tester) async {
    final now = DateTime.now().toUtc();
    final grants = _FakeNationalFocusAiGrantRepository()
      ..grants.addAll([
        NationalFocusAiGrant(
          id: 'active-1',
          label: '正在用的 Codex',
          agentPreset: 'codex',
          scope: NationalFocusAiScope.readWrite,
          tokenPrefix: 'pacta_mcp_act...',
          createdAt: now.subtract(const Duration(days: 1)),
          expiresAt: now.add(const Duration(days: 6)),
        ),
        NationalFocusAiGrant(
          id: 'exp-1',
          label: '过期旧连接 A',
          agentPreset: 'antigravity',
          scope: NationalFocusAiScope.read,
          tokenPrefix: 'pacta_mcp_ex1...',
          createdAt: now.subtract(const Duration(days: 10)),
          expiresAt: now.subtract(const Duration(hours: 3)),
        ),
        NationalFocusAiGrant(
          id: 'exp-2',
          label: '过期旧连接 B',
          agentPreset: 'dsh',
          scope: NationalFocusAiScope.read,
          tokenPrefix: 'pacta_mcp_ex2...',
          createdAt: now.subtract(const Duration(days: 8)),
          expiresAt: now.subtract(const Duration(hours: 1)),
        ),
      ]);

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();
    final page = await _openMyAiPage(tester);

    expect(find.text('正在用的 Codex'), findsOneWidget);
    expect(find.text('已过期连接（2）'), findsOneWidget);
    expect(find.text('过期旧连接 A'), findsNothing);

    await _scrollUntilVisible(tester, page, find.text('已过期连接（2）'));
    await tester.tap(find.text('已过期连接（2）'));
    await tester.pumpAndSettle();
    expect(find.text('过期旧连接 A'), findsOneWidget);
    expect(find.text('过期旧连接 B'), findsOneWidget);

    await _scrollUntilVisible(
      tester,
      page,
      find.byKey(const ValueKey('national-focus-ai-delete-exp-1')),
    );
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-delete-exp-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();
    expect(grants.deleteCalls, ['exp-1']);
    expect(find.text('过期旧连接 A'), findsNothing);
    expect(find.text('已过期连接（1）'), findsOneWidget);

    await _scrollUntilVisible(
      tester,
      page,
      find.byKey(const ValueKey('national-focus-ai-clear-expired')),
    );
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-clear-expired')),
    );
    await tester.pumpAndSettle();
    expect(grants.clearExpiredCalls, 1);
    expect(find.text('已过期连接（1）'), findsNothing);
    expect(find.text('正在用的 Codex'), findsOneWidget);
  });

  testWidgets('展示最近调用与写入记录并支持进入数据同步', (tester) async {
    final now = DateTime.utc(2026, 11, 25, 12, 0);
    final grants = _FakeNationalFocusAiGrantRepository()
      ..auditLogs.addAll([
        NationalFocusAiAuditLog(
          id: 'log-write',
          grantId: 'grant-1',
          grantLabel: 'Codex',
          toolName: 'create_national_focus_card',
          actionKind: 'write',
          summary: '创建国策卡「先发制人」',
          snapshotRevision: 9,
          createdAt: now,
        ),
        NationalFocusAiAuditLog(
          id: 'log-read',
          grantId: 'grant-1',
          grantLabel: 'Codex',
          toolName: 'list_national_focus_failures',
          actionKind: 'read',
          summary: '查询失败记录 2025-12-02..2026-12-01',
          snapshotRevision: 8,
          createdAt: now.subtract(const Duration(minutes: 5)),
        ),
      ]);
    final database = openTestDatabase();
    addTearDown(database.close);
    final cloud = CloudSnapshotRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: 'user@example.com',
      deviceId: 'device-a',
      deviceName: 'Device A',
    );

    final auth = FakeAuthRepository()..signedInUser = 'user@example.com';
    await tester.pumpWidget(
      PactaApp(
        authRepository: auth,
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
        cloudSnapshotRepositoryFactory: (_) => cloud,
        // 版本检查需要可用的账号状态：默认的不可用仓储会让检查一直失败，
        // 数据同步入口因此先走「重试检查」而不是直接打开面板。
        userLifecycleRepositoryFactory: (userId) => UserLifecycleRepository(
          authRepository: auth,
          localAccess: LocalUserLifecycleAccess(
            database: database,
            userId: userId,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final page = await _openMyAiPage(tester);

    await _scrollUntilVisible(tester, page, find.text('创建国策卡「先发制人」'));
    expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    expect(find.text('写入'), findsNothing);
    expect(find.text('读取'), findsNothing);
    expect(find.text('Codex  #9'), findsOneWidget);
    expect(find.text('r9'), findsNothing);
    expect(find.text('r8'), findsNothing);
    expect(find.text('Codex  #8'), findsOneWidget);
    expect(find.text('查询失败记录（2025-12-02 至 2026-12-01）'), findsOneWidget);

    await _scrollToTop(tester, page);
    // 数据同步直接打开同一个云同步操作面板，不再有推入式的「手动同步」页。
    final syncEntry = find.byKey(const ValueKey('national-focus-ai-open-sync'));
    expect(syncEntry, findsOneWidget);
    await tester.ensureVisible(syncEntry);
    await tester.pumpAndSettle();
    // 直接调用按钮回调：确保按到的是真正挂上的那个按钮。
    final syncButton = tester.widget<OutlinedButton>(syncEntry);
    expect(syncButton.onPressed, isNotNull);
    unawaited(Future<void>.sync(() => syncButton.onPressed!()));
    await tester.pumpAndSettle();
    final modalTitle = find.text('云端与本机');
    expect(modalTitle, findsOneWidget, reason: '点击数据同步应打开云同步操作面板');
    expect(find.text('手动同步'), findsNothing);
    expect(find.text('云端暂无数据，可首次上传。'), findsOneWidget);
  });

  testWidgets('长写入记录拆层显示计数微胶囊并原地展开干净明细', (tester) async {
    final now = DateTime.utc(2026, 11, 25, 12, 0);
    final grants = _FakeNationalFocusAiGrantRepository()
      ..auditLogs.addAll([
        NationalFocusAiAuditLog(
          id: 'memory-write',
          grantId: 'grant-1',
          grantLabel: 'Antigravity',
          toolName: 'mutate_personal_memory',
          actionKind: 'write',
          summary: '写入个人记忆（条目 3 条：低能量日；早晨精力最好；信息流灰区）',
          createdAt: now,
        ),
        NationalFocusAiAuditLog(
          id: 'batch-write',
          grantId: 'grant-1',
          grantLabel: 'Antigravity',
          toolName: 'batch_mutate_national_focus',
          actionKind: 'write',
          summary: '批量修改国策（3 项）：创建国策卡「频道净化」；更新国策卡「源头取关」；设为根节点「起身离场」',
          snapshotRevision: 43,
          createdAt: now.subtract(const Duration(minutes: 5)),
        ),
      ]);

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();
    final page = await _openMyAiPage(tester);

    await _scrollUntilVisible(tester, page, find.text('写入个人记忆'));
    expect(find.text('3 条'), findsOneWidget);
    expect(find.text('低能量日'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-audit-memory-write')),
    );
    await tester.pumpAndSettle();
    expect(find.text('低能量日'), findsOneWidget);
    expect(find.text('早晨精力最好'), findsOneWidget);
    expect(find.text('信息流灰区'), findsOneWidget);
    expect(find.text('1.'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-audit-memory-write')),
    );
    await tester.pumpAndSettle();
    expect(find.text('低能量日'), findsNothing);

    await _scrollUntilVisible(tester, page, find.text('批量修改国策'));
    expect(find.text('3 项'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-audit-batch-write')),
    );
    await tester.pumpAndSettle();
    expect(find.text('创建国策卡「频道净化」'), findsOneWidget);
    expect(find.text('更新国策卡「源头取关」'), findsOneWidget);
    expect(find.text('设为根节点「起身离场」'), findsOneWidget);
  });

  testWidgets('连接行到期与最近调用固定两行：行高一致且与右侧箭头留出安全间距', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now().toUtc();
    final grants = _FakeNationalFocusAiGrantRepository()
      ..grants.addAll([
        NationalFocusAiGrant(
          id: 'layout-1',
          label: 'Antigravity',
          agentPreset: 'antigravity',
          scope: NationalFocusAiScope.readWrite,
          tokenPrefix: 'pacta_mcp_l1...',
          createdAt: now.subtract(const Duration(days: 1)),
          expiresAt: now.add(const Duration(days: 11, hours: 6)),
        ),
        NationalFocusAiGrant(
          id: 'layout-2',
          label: 'Gemini',
          agentPreset: 'genericHttp',
          scope: NationalFocusAiScope.readWrite,
          tokenPrefix: 'pacta_mcp_l2...',
          createdAt: now.subtract(const Duration(days: 2)),
          expiresAt: now.add(const Duration(days: 22, hours: 15)),
          lastUsedAt: now.subtract(const Duration(days: 5)),
        ),
      ]);

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();
    await _openMyAiPage(tester);

    final firstRow = find.byKey(
      const ValueKey('national-focus-ai-grant-layout-1'),
    );
    final secondRow = find.byKey(
      const ValueKey('national-focus-ai-grant-layout-2'),
    );
    final iconRect = tester.getRect(
      find.descendant(
        of: firstRow,
        matching: find.byType(NationalFocusClientIcon),
      ),
    );
    final titleRect = tester.getRect(
      find.descendant(of: firstRow, matching: find.text('Antigravity')),
    );
    final metaRect = tester.getRect(
      find.descendant(of: firstRow, matching: find.textContaining('到期')),
    );
    final chevronRect = tester.getRect(
      find.descendant(of: firstRow, matching: find.byIcon(Icons.chevron_right)),
    );

    // 两列结构：图标 | 标题/元数据列 | 进入设置的箭头。
    expect(titleRect.left, greaterThan(iconRect.right));
    expect(metaRect.left, titleRect.left);
    expect(metaRect.top, greaterThan(titleRect.bottom));
    expect(chevronRect.left, greaterThanOrEqualTo(metaRect.right + 8));
    // 箭头居中于整行（与 36dp 图标同心），不随标题行下沉。
    expect((chevronRect.center.dy - iconRect.center.dy).abs(), lessThan(2));
    // 到期与最近调用固定两行：同类连接行高度一致。
    expect(tester.getSize(firstRow).height, tester.getSize(secondRow).height);
    expect(
      find.descendant(of: firstRow, matching: find.textContaining('到期')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: firstRow, matching: find.text('尚未使用')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: secondRow, matching: find.text('最近调用 5 天前')),
      findsOneWidget,
    );
    final secondMetaRect = tester.getRect(
      find.descendant(of: secondRow, matching: find.textContaining('到期')),
    );
    final secondChevronRect = tester.getRect(
      find.descendant(
        of: secondRow,
        matching: find.byIcon(Icons.chevron_right),
      ),
    );
    expect(
      secondChevronRect.left,
      greaterThanOrEqualTo(secondMetaRect.right + 8),
    );
  });

  testWidgets('到期与最近调用固定两行展示，文字不拆行也不贴住箭头', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.utc(2026, 12, 7, 12, 0);
    final grants = _FakeNationalFocusAiGrantRepository()
      ..grants.addAll([
        NationalFocusAiGrant(
          id: 'wrap-1',
          label: 'Gemini',
          agentPreset: 'genericHttp',
          scope: NationalFocusAiScope.readWrite,
          tokenPrefix: 'pacta_mcp_w1...',
          createdAt: now.subtract(const Duration(days: 1)),
          expiresAt: now.add(const Duration(days: 22, hours: 15)),
          lastUsedAt: now.subtract(const Duration(days: 5)),
          memoryAccess: GrantMemoryAccess.readWrite,
        ),
      ]);

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();
    await _openMyAiPage(tester);

    final row = find.byKey(const ValueKey('national-focus-ai-grant-wrap-1'));
    final timeFinder = find.descendant(
      of: row,
      matching: find.textContaining('到期'),
    );
    final lastUsedFinder = find.descendant(
      of: row,
      matching: find.textContaining('最近调用'),
    );
    expect(timeFinder, findsOneWidget);
    expect(lastUsedFinder, findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('尚未使用')), findsNothing);
    final timeRect = tester.getRect(timeFinder);
    final lastUsedRect = tester.getRect(lastUsedFinder);
    expect(lastUsedRect.left, timeRect.left);
    expect(lastUsedRect.top, greaterThan(timeRect.bottom));
    expect(tester.widget<Text>(timeFinder).maxLines, 1);
    expect(tester.widget<Text>(lastUsedFinder).maxLines, 1);
    final chevronRect = tester.getRect(
      find.descendant(of: row, matching: find.byIcon(Icons.chevron_right)),
    );
    expect(chevronRect.left, greaterThanOrEqualTo(timeRect.right + 8));
    expect(chevronRect.left, greaterThanOrEqualTo(lastUsedRect.right + 8));
  });

  testWidgets('展开 12 条明细不再显示序号前缀且全部可见', (tester) async {
    final now = DateTime.now().toUtc();
    final titles = [for (var i = 0; i < 12; i++) '主题$i'];
    final grants = _FakeNationalFocusAiGrantRepository()
      ..auditLogs.addAll([
        NationalFocusAiAuditLog(
          id: 'long-audit',
          grantId: 'grant-1',
          grantLabel: 'Antigravity',
          toolName: 'mutate_personal_memory',
          actionKind: 'write',
          summary: '写入个人记忆（条目 12 条：${titles.join('；')}）',
          createdAt: now,
        ),
      ]);

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();
    final page = await _openMyAiPage(tester);

    await _scrollUntilVisible(tester, page, find.text('写入个人记忆'));
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-audit-long-audit')),
    );
    await tester.pumpAndSettle();

    expect(find.text('12.'), findsNothing);
    for (var i = 0; i < 12; i++) {
      expect(find.text('主题$i'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('历史顿号分隔数据拆分数与声明数量不一致则不加错误编号', (tester) async {
    final now = DateTime.now().toUtc();
    final grants = _FakeNationalFocusAiGrantRepository()
      ..auditLogs.addAll([
        NationalFocusAiAuditLog(
          id: 'dunhao-audit',
          grantId: 'grant-1',
          grantLabel: 'Antigravity',
          toolName: 'mutate_personal_memory',
          actionKind: 'write',
          // 旧版 SQL 用顿号连接标题；标题自身也含顿号时无法可靠切分。
          summary: '写入个人记忆（条目 2 条：早晨、晚间作息、低能量、社交后恢复）',
          createdAt: now,
        ),
      ]);

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();
    final page = await _openMyAiPage(tester);

    await _scrollUntilVisible(tester, page, find.text('写入个人记忆'));
    expect(find.text('2 条'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-audit-dunhao-audit')),
    );
    await tester.pumpAndSettle();

    // 旧版顿号数据被拆成 4 段而声明只有 2 条：不编号，保留原文段落。
    expect(find.text('1.'), findsNothing);
    expect(find.text('早晨'), findsNothing);
    expect(find.text('早晨、晚间作息、低能量、社交后恢复'), findsOneWidget);
  });

  testWidgets('审计行版本号与相对时间同字号，标题与次行间距为 4dp', (tester) async {
    final now = DateTime.now().toUtc();
    final grants = _FakeNationalFocusAiGrantRepository()
      ..auditLogs.addAll([
        NationalFocusAiAuditLog(
          id: 'revision-audit',
          grantId: 'grant-1',
          grantLabel: 'Antigravity',
          toolName: 'batch_mutate_national_focus',
          actionKind: 'write',
          summary: '批量修改国策（2 项）：创建国策卡「A」；设为根节点「A」',
          snapshotRevision: 45,
          createdAt: now.subtract(const Duration(days: 6)),
        ),
      ]);

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();
    final page = await _openMyAiPage(tester);

    await _scrollUntilVisible(tester, page, find.text('批量修改国策'));
    final revision = tester.widget<Text>(
      find.text('Antigravity  #45', skipOffstage: false),
    );
    final time = tester.widget<Text>(find.text('6 天前', skipOffstage: false));
    expect(revision.style?.fontSize, greaterThan(0));
    expect(revision.style?.fontSize, time.style!.fontSize);
    expect(find.text('第 45 版'), findsNothing);

    final titleRect = tester.getRect(find.text('批量修改国策'));
    final sourceRect = tester.getRect(
      find.text('Antigravity  #45', skipOffstage: false),
    );
    expect(sourceRect.top - titleRect.bottom, 4);
  });

  testWidgets('创建 URL 令牌连接：展示风险提示、生成直连地址并以钥匙图标区分列表行', (tester) async {
    final grants = _FakeNationalFocusAiGrantRepository();

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();

    await _openMyAiPage(tester);

    // 1. 打开建连抽屉，默认请求头预设不显示 URL 令牌风险提示。
    await tester.tap(find.byKey(const ValueKey('national-focus-ai-create')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('national-focus-ai-url-token-warning')),
      findsNothing,
    );

    // 2. 选择「URL 令牌」预设并选「读写」，展示风险提示且自动填充连接名称。
    await tester.tap(find.widgetWithText(ChoiceChip, 'URL 令牌'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('national-focus-ai-url-token-warning')),
      findsOneWidget,
    );
    await tester.tap(find.text('读写'));
    await tester.pumpAndSettle();

    final submitButton = find.byKey(
      const ValueKey('national-focus-ai-submit-create'),
    );
    await tester.ensureVisible(submitButton);
    await tester.pumpAndSettle();
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(grants.createdCalls.length, 1);
    expect(grants.createdCalls.first.agentPreset, 'url_token');
    expect(grants.createdCalls.first.scope, NationalFocusAiScope.readWrite);
    expect(grants.createdCalls.first.allowQueryToken, isTrue);

    // 3. 结果页直接展示含 ?token= 的完整直连地址，不混入请求头预设切换芯片。
    expect(find.text('连接已创建'), findsOneWidget);
    expect(find.text('切换客户端配置格式'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Claude Code'), findsNothing);
    expect(find.text('复制连接地址'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-copy-config')),
    );
    await tester.pumpAndSettle();
    expect(copiedText, startsWith('$mcpUrl/readwrite?token=pacta_mcp_'));

    final doneButton = find.byKey(
      const ValueKey('national-focus-ai-sheet-done'),
    );
    await tester.ensureVisible(doneButton);
    await tester.pumpAndSettle();
    await tester.tap(doneButton);
    await tester.pumpAndSettle();

    // 4. 列表行仅以钥匙图标区分 URL 令牌，不在元信息前重复拼「URL 令牌，」；
    // 就地修改记忆权限后仍保留 allowQueryToken。
    expect(find.text('URL 令牌，'), findsNothing);
    final icon = tester.widget<NationalFocusClientIcon>(
      find.byKey(const ValueKey('national-focus-ai-client-icon-grant-1')),
    );
    expect(icon.preset, NationalFocusAgentPreset.urlToken);
    await tester.tap(
      find.byKey(const ValueKey('national-focus-ai-grant-grant-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('仅读记忆').last);
    await tester.pumpAndSettle();
    expect(grants.grants.single.allowQueryToken, isTrue);
    final closeSettings = find.byKey(
      const ValueKey('national-focus-ai-connection-settings-close'),
    );
    await tester.ensureVisible(closeSettings);
    await tester.pumpAndSettle();
    await tester.tap(closeSettings);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('national-focus-ai-connection-settings')),
      findsNothing,
    );
    expect(find.text('URL 令牌，'), findsNothing);
  });

  testWidgets('360dp 窄屏下 URL 令牌建连、结果页并排按钮与列表行均无溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final grants = _FakeNationalFocusAiGrantRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: NationalFocusAiAnalysisPage(mcpUrl: mcpUrl, repository: grants),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('national-focus-ai-create')));
    await tester.pumpAndSettle();

    final urlChip = find.widgetWithText(ChoiceChip, 'URL 令牌');
    await tester.ensureVisible(urlChip);
    await tester.pumpAndSettle();
    await tester.tap(urlChip);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('national-focus-ai-url-token-warning')),
      findsOneWidget,
    );

    final submit = find.byKey(
      const ValueKey('national-focus-ai-submit-create'),
    );
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('复制令牌'), findsOneWidget);
    expect(find.text('复制连接地址'), findsOneWidget);

    final done = find.byKey(const ValueKey('national-focus-ai-sheet-done'));
    await tester.ensureVisible(done);
    await tester.pumpAndSettle();
    await tester.tap(done);
    await tester.pumpAndSettle();

    expect(find.text('URL 令牌，'), findsNothing);
    final icon = tester.widget<NationalFocusClientIcon>(
      find.byKey(const ValueKey('national-focus-ai-client-icon-grant-1')),
    );
    expect(icon.preset, NationalFocusAgentPreset.urlToken);
    expect(tester.takeException(), isNull);
  });

  test('NationalFocusAiGrant.fromJson 解析 allow_query_token 并默认 false', () {
    final base = <String, dynamic>{
      'id': 'g-1',
      'label': 'URL 令牌',
      'agent_preset': 'url_token',
      'scope': 'national_focus:readwrite',
      'token_prefix': 'pacta_mcp_aaaa...',
      'created_at': '2026-12-08T00:00:00Z',
    };
    expect(NationalFocusAiGrant.fromJson(base).allowQueryToken, isFalse);
    expect(
      NationalFocusAiGrant.fromJson({...base, 'allow_query_token': true})
          .allowQueryToken,
      isTrue,
    );
  });

  testWidgets('七款客户端预设均能绘制专属矢量图标', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: Row(
            children: [
              for (final preset in NationalFocusAgentPreset.values)
                NationalFocusClientIcon(preset: preset),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(NationalFocusClientIcon), findsNWidgets(7));
    expect(tester.takeException(), isNull);
  });

  testWidgets('国策树不再提供开放能力入口，只保留我的页唯一入口', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    final grants = _FakeNationalFocusAiGrantRepository();

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
        nationalFocusRepositoryFactory: (_) => _EmptyNationalFocusRepository(),
      ),
    );
    await tester.pumpAndSettle();

    // 国策树是践行内部的视图：先落到践行，再点内部切换器。
    await tester.tap(
      find.descendant(
        of: find.byType(PactaFloatingNavBar).evaluate().isNotEmpty
            ? find.byType(PactaFloatingNavBar)
            : find.byType(NavigationRail),
        matching: find.text('践行'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('practice-switcher-tree')));
    await tester.pumpAndSettle();

    expect(find.byTooltip('开放能力'), findsNothing);
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    expect(find.text('开放能力'), findsNothing, reason: '画布工具坞不再提供开放能力入口');
  });

  testWidgets('320 窄屏、20:9 全面屏与深色主题下顶对齐且无溢出', (tester) async {
    tester.view.physicalSize = const Size(393, 873);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final grants = _FakeNationalFocusAiGrantRepository();

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();
    final page = await _openMyAiPage(tester);

    expect(Theme.of(tester.element(page)).brightness, Brightness.dark);
    final heroRect = tester.getRect(find.text('外部工具接入'));
    expect(heroRect.top, lessThan(180));
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(320, 800);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('未配置服务时禁用创建并展示提示', (tester) async {
    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
      ),
    );
    await tester.pumpAndSettle();
    await _openMyAiPage(tester);
    expect(find.text('服务地址或登录会话尚未配置，请联系应用维护者。'), findsOneWidget);
    final createButton = tester.widget<FilledButton>(
      find.byKey(const ValueKey('national-focus-ai-create')),
    );
    expect(createButton.onPressed, isNull);
  });

  testWidgets('加载失败可重试，恢复后展示连接列表', (tester) async {
    final grants = _FakeNationalFocusAiGrantRepository()
      ..listError = StateError('temporary outage');
    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
      ),
    );
    await tester.pumpAndSettle();
    await _openMyAiPage(tester);
    expect(find.text('重试'), findsOneWidget);
    grants.listError = null;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(grants.listCalls, 2);
    expect(find.text('尚未创建连接'), findsOneWidget);
  });

  testWidgets('下拉刷新期间正文由居中刷新动画替代，完成后恢复内容', (tester) async {
    final grants = _FakeNationalFocusAiGrantRepository()
      ..grants.add(
        NationalFocusAiGrant(
          id: 'g-refresh',
          label: 'Antigravity',
          tokenPrefix: 'pacta_mcp_ref1',
          scope: NationalFocusAiScope.read,
          createdAt: DateTime.utc(2026, 12, 1),
          expiresAt: DateTime.utc(2099, 1, 1),
          agentPreset: 'antigravity',
        ),
      );
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: NationalFocusAiAnalysisPage(mcpUrl: mcpUrl, repository: grants),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Antigravity'), findsOneWidget);

    final gate = Completer<void>();
    grants.listGate = gate;
    await tester.fling(
      find.byKey(const ValueKey('national-focus-ai-analysis-page')),
      const Offset(0, 320),
      800,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.byKey(const ValueKey('pacta-refresh-overlay')),
      findsOneWidget,
      reason: '刷新期间正文由居中刷新动画替代',
    );

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pacta-refresh-overlay')), findsNothing);
    expect(grants.listCalls, greaterThanOrEqualTo(2));
    expect(find.text('Antigravity'), findsOneWidget);
  });

  testWidgets('下拉后反向向上拖回不松手：先收回指示器，再同手势滚页且不触发刷新', (tester) async {
    final grants = _FakeNationalFocusAiGrantRepository();
    for (var index = 0; index < 12; index++) {
      grants.grants.add(
        NationalFocusAiGrant(
          id: 'g-$index',
          label: 'Agent $index',
          tokenPrefix: 'pacta_mcp_$index',
          scope: NationalFocusAiScope.read,
          createdAt: DateTime.utc(2026, 12, 1),
          expiresAt: DateTime.utc(2099, 1, 1),
          agentPreset: 'genericHttp',
        ),
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: NationalFocusAiAnalysisPage(mcpUrl: mcpUrl, repository: grants),
      ),
    );
    await tester.pumpAndSettle();
    final loadsBefore = grants.listCalls;

    final page = find.byKey(const ValueKey('national-focus-ai-analysis-page'));
    final controller = tester.widget<ListView>(page).controller!;
    expect(controller.offset, 0);
    expect(
      controller.position.maxScrollExtent,
      greaterThan(0),
      reason: '内容需超过一屏，锁定断言才有意义',
    );

    final gesture = await tester.startGesture(tester.getCenter(page));
    for (var i = 0; i < 16; i++) {
      await gesture.moveBy(const Offset(0, 5));
      await tester.pump();
    }
    expect(controller.offset, 0, reason: '下拉只累积指示器，不移动列表');
    expect(grants.listCalls, loadsBefore, reason: '未松手不刷新');

    for (var i = 0; i < 15; i++) {
      await gesture.moveBy(const Offset(0, -5));
      await tester.pump();
      expect(controller.offset, 0, reason: '指示器未收回前列表保持顶部');
    }
    await gesture.moveBy(const Offset(0, -5));
    await tester.pump();
    expect(controller.offset, 0, reason: '恰好收回时页面仍未滚动');
    expect(grants.listCalls, loadsBefore);

    // 同一次手势继续上滑，页面才开始滚动。
    await gesture.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(controller.offset, greaterThan(0), reason: '归零后剩余位移交还列表');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(grants.listCalls, loadsBefore, reason: '回拉到阈值以下松手不触发刷新');
  });

  testWidgets('外部工具接入顶卡：标题与内置技能同排，副标题独占宽度且按钮间距紧凑', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now().toUtc();
    final grants = _FakeNationalFocusAiGrantRepository()
      ..grants.addAll([
        NationalFocusAiGrant(
          id: 'hero-1',
          label: 'Gemini',
          agentPreset: 'genericHttp',
          scope: NationalFocusAiScope.readWrite,
          tokenPrefix: 'pacta_mcp_h1...',
          createdAt: now.subtract(const Duration(days: 2)),
          expiresAt: now.add(const Duration(days: 22, hours: 15)),
          lastUsedAt: now.subtract(const Duration(days: 5)),
        ),
        NationalFocusAiGrant(
          id: 'hero-2',
          label: 'Antigravity',
          agentPreset: 'antigravity',
          scope: NationalFocusAiScope.readWrite,
          tokenPrefix: 'pacta_mcp_h2...',
          createdAt: now.subtract(const Duration(days: 1)),
          expiresAt: now.add(const Duration(days: 11, hours: 6)),
          lastUsedAt: now.subtract(const Duration(days: 7)),
        ),
      ]);

    final database = openTestDatabase();
    addTearDown(database.close);
    final cloud = CloudSnapshotRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: 'user@example.com',
      deviceId: 'device-a',
      deviceName: 'Device A',
    );

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        nationalFocusMcpUrl: mcpUrl,
        nationalFocusAiGrantRepositoryFactory: (_) => grants,
        cloudSnapshotRepositoryFactory: (_) => cloud,
      ),
    );
    await tester.pumpAndSettle();
    await _openMyAiPage(tester);

    final hero = find.byKey(const ValueKey('national-focus-ai-hero-card'));
    final titleRect = tester.getRect(
      find.descendant(of: hero, matching: find.text('外部工具接入')),
    );
    final builtinRect = tester.getRect(
      find.byKey(const ValueKey('national-focus-ai-builtin-skills')),
    );
    final statusFinder = find.descendant(
      of: hero,
      matching: find.text('已有 2 个连接生效，支持只读分析与受限编辑'),
    );
    final statusRect = tester.getRect(statusFinder.first);
    final createFinder = find.byKey(const ValueKey('national-focus-ai-create'));
    final syncFinder = find.byKey(
      const ValueKey('national-focus-ai-open-sync'),
    );
    final createVisualRect = buttonVisualRect(tester, createFinder);
    final syncVisualRect = buttonVisualRect(tester, syncFinder);
    final createTapRect = buttonTapTargetRect(tester, createFinder);
    final syncTapRect = buttonTapTargetRect(tester, syncFinder);

    expect((titleRect.center.dy - builtinRect.center.dy).abs(), lessThan(1));
    expect(
      statusRect.left,
      moreOrLessEquals(tester.getRect(hero).left + 16, epsilon: 0.01),
    );
    expect(
      _lineCount(tester, statusFinder.first),
      1,
      reason: '副标题独占卡片全宽，不出现两字孤行',
    );
    expect(
      createVisualRect.top - statusRect.bottom,
      moreOrLessEquals(
        PactaSpacing.cardInfoActionGap + defaultButtonTapTargetInset,
        epsilon: 0.01,
      ),
      reason: '信息区到按钮组实际视觉 16dp，仍在 12–16dp 目标内',
    );
    expect(
      syncVisualRect.top - createVisualRect.bottom,
      moreOrLessEquals(PactaSpacing.verticalButtonGroupGap, epsilon: 0.01),
      reason: '创建连接与数据同步是同一组，真实视觉空白为 8dp',
    );
    expect(
      syncTapRect.top - createTapRect.bottom,
      moreOrLessEquals(0, epsilon: 0.01),
      reason: '两组 48dp 命中盒紧邻相接，不重叠也不额外撑开视觉空白',
    );
    expectDefaultButtonGeometry(tester, createFinder);
    expectDefaultButtonGeometry(tester, syncFinder);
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

class _CreatedArgs {
  const _CreatedArgs(
    this.label,
    this.scope,
    this.ttl,
    this.agentPreset,
    this.memoryAccess,
    this.allowQueryToken,
  );
  final String label;
  final NationalFocusAiScope scope;
  final Duration? ttl;
  final String? agentPreset;
  final GrantMemoryAccess memoryAccess;
  final bool allowQueryToken;
}

class _FakeNationalFocusAiGrantRepository
    implements NationalFocusAiGrantRepository {
  final grants = <NationalFocusAiGrant>[];
  final auditLogs = <NationalFocusAiAuditLog>[];
  final createdCalls = <_CreatedArgs>[];
  final revokeCalls = <String>[];
  final deleteCalls = <String>[];
  final setMemoryAccessCalls = <(String, GrantMemoryAccess)>[];
  int revokeAllCalls = 0;
  int clearExpiredCalls = 0;
  Object? listError;
  Object? setMemoryAccessError;
  Completer<void>? listGate;
  int listCalls = 0;

  @override
  Future<List<NationalFocusAiGrant>> listMyGrants() async {
    listCalls++;
    final gate = listGate;
    if (gate != null && !gate.isCompleted) await gate.future;
    final error = listError;
    if (error != null) throw error;
    return List.unmodifiable(grants);
  }

  @override
  Future<CreatedNationalFocusAiGrant> createGrant({
    required String label,
    required NationalFocusAiScope scope,
    Duration? ttl,
    String? agentPreset,
    GrantMemoryAccess memoryAccess = GrantMemoryAccess.none,
    bool allowQueryToken = false,
  }) async {
    createdCalls.add(
      _CreatedArgs(
        label,
        scope,
        ttl,
        agentPreset,
        memoryAccess,
        allowQueryToken,
      ),
    );
    final now = DateTime.now().toUtc();
    final id = 'grant-${grants.length + 1}';
    final token = 'pacta_mcp_${id.padRight(64, 'a').substring(0, 64)}';
    final grant = NationalFocusAiGrant(
      id: id,
      label: label,
      agentPreset: agentPreset,
      scope: scope,
      tokenPrefix: '${token.substring(0, 14)}...',
      createdAt: now,
      expiresAt: ttl == null ? null : now.add(ttl),
      memoryAccess: memoryAccess,
      allowQueryToken: allowQueryToken,
    );
    grants.insert(0, grant);
    return CreatedNationalFocusAiGrant(grant: grant, token: token);
  }

  @override
  Future<NationalFocusAiGrant> setMemoryAccess(
    String grantId,
    GrantMemoryAccess access,
  ) async {
    setMemoryAccessCalls.add((grantId, access));
    final error = setMemoryAccessError;
    if (error != null) throw error;
    final index = grants.indexWhere((grant) => grant.id == grantId);
    if (index < 0) throw StateError('grant unavailable');
    grants[index] = grants[index].copyWith(memoryAccess: access);
    return grants[index];
  }

  @override
  Future<NationalFocusAiGrant> renameGrant(String grantId, String label) async {
    final index = grants.indexWhere((grant) => grant.id == grantId);
    if (index < 0) throw StateError('grant unavailable');
    grants[index] = grants[index].copyWith(label: label.trim());
    return grants[index];
  }

  @override
  Future<NationalFocusAiGrant> extendLease(
    String grantId,
    GrantLeaseExtension extension,
  ) async {
    final index = grants.indexWhere((grant) => grant.id == grantId);
    if (index < 0) throw StateError('grant unavailable');
    final grant = grants[index];
    final expiresAt = switch (extension) {
      GrantLeaseExtension.sevenDays =>
        (grant.expiresAt ?? DateTime.now().toUtc()).add(
          const Duration(days: 7),
        ),
      GrantLeaseExtension.thirtyDays =>
        (grant.expiresAt ?? DateTime.now().toUtc()).add(
          const Duration(days: 30),
        ),
      GrantLeaseExtension.never => null,
    };
    grants[index] = NationalFocusAiGrant(
      id: grant.id,
      label: grant.label,
      agentPreset: grant.agentPreset,
      scope: grant.scope,
      tokenPrefix: grant.tokenPrefix,
      createdAt: grant.createdAt,
      expiresAt: expiresAt,
      lastUsedAt: grant.lastUsedAt,
      revokedAt: grant.revokedAt,
      memoryAccess: grant.memoryAccess,
      scheduleAccess: grant.scheduleAccess,
      allowQueryToken: grant.allowQueryToken,
    );
    return grants[index];
  }

  @override
  Future<NationalFocusAiGrant> setScheduleAccess(
    String grantId,
    GrantScheduleAccess access,
  ) async {
    final index = grants.indexWhere((grant) => grant.id == grantId);
    if (index < 0) throw StateError('grant unavailable');
    grants[index] = grants[index].copyWith(scheduleAccess: access);
    return grants[index];
  }

  @override
  Future<void> revokeGrant(String grantId) async {
    revokeCalls.add(grantId);
    grants.removeWhere((g) => g.id == grantId);
  }

  @override
  Future<void> deleteGrant(String grantId) async {
    deleteCalls.add(grantId);
    grants.removeWhere((g) => g.id == grantId);
  }

  @override
  Future<int> revokeAllGrants() async {
    revokeAllCalls++;
    final now = DateTime.now().toUtc();
    final activeIds = grants
        .where((g) => g.isActiveAt(now))
        .map((g) => g.id)
        .toSet();
    grants.removeWhere((g) => activeIds.contains(g.id));
    return activeIds.length;
  }

  @override
  Future<int> clearExpiredGrants() async {
    clearExpiredCalls++;
    final now = DateTime.now().toUtc();
    final before = grants.length;
    grants.removeWhere((g) => !g.isActiveAt(now));
    return before - grants.length;
  }

  @override
  Future<List<NationalFocusAiAuditLog>> listRecentAuditLogs({
    int limit = 20,
  }) async => List.unmodifiable(auditLogs.take(limit));
}

class _EmptyNationalFocusRepository implements NationalFocusRepository {
  @override
  Stream<List<NationalFocusCard>> watchTreeCards() => Stream.value(const []);

  @override
  Stream<List<NationalFocusCard>> watchLibraryCards() => Stream.value(const []);

  // 国策树页现在同时订阅树卡片、树国策组与卡片库：三个流都要有实现，
  // 否则 noSuchMethod 会在首帧直接抛出。
  @override
  Stream<List<NationalFocusGroup>> watchTreeGroups() =>
      Stream.value(const <NationalFocusGroup>[]);

  @override
  Stream<List<NationalFocusFailure>> watchFailures() => Stream.value(const []);

  @override
  Future<void> settleDueCheckpoints() async {}

  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Finder _scrollableFor(Finder container) {
  if (container.evaluate().any((e) => e.widget is ListView)) {
    return container;
  }
  return find.descendant(of: container, matching: find.byType(ListView));
}

Future<void> _scrollUntilVisible(
  WidgetTester tester,
  Finder page,
  Finder target,
) async {
  final listView = _scrollableFor(page);
  for (var attempt = 0; attempt < 24; attempt++) {
    if (target.evaluate().isNotEmpty) {
      final targetRect = tester.getRect(target.first);
      final listRect = tester.getRect(listView.first);
      if (targetRect.top >= listRect.top &&
          targetRect.bottom <= listRect.bottom) {
        return;
      }
      await tester.drag(
        listView.first,
        Offset(0, targetRect.bottom > listRect.bottom ? -280 : 280),
      );
    } else {
      await tester.drag(listView.first, const Offset(0, -280));
    }
    await tester.pumpAndSettle();
  }
  expect(target, findsOneWidget);
}

Future<void> _scrollToTop(WidgetTester tester, Finder page) async {
  final listView = _scrollableFor(page);
  await tester.drag(listView.first, const Offset(0, 6000));
  await tester.pumpAndSettle();
}

Future<Finder> _openMyAiPage(
  WidgetTester tester, {
  bool selectMyTab = true,
}) async {
  if (selectMyTab) {
    final floating = find.byType(PactaFloatingNavBar);
    final rail = find.byType(NavigationRail);
    if (floating.evaluate().isNotEmpty) {
      await tester.tap(
        find.descendant(of: floating, matching: find.text('我的')),
      );
    } else if (rail.evaluate().isNotEmpty) {
      await tester.tap(find.descendant(of: rail, matching: find.text('我的')));
    }
    await tester.pumpAndSettle();
  }
  final entry = find.byKey(const ValueKey('national-focus-ai-entry'));
  await _scrollUntilVisible(tester, find.byType(MyPage), entry);
  await tester.tap(entry);
  await tester.pumpAndSettle();
  return find.byKey(const ValueKey('national-focus-ai-analysis-page'));
}
