import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/open_capabilities/open_capabilities_access.dart';
import 'package:pacta/src/open_capabilities/open_capabilities_connection_settings_sheet.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

const _sheetKey = ValueKey('national-focus-ai-connection-settings');
const _memoryKey = ValueKey('national-focus-ai-connection-settings-memory');
const _scheduleKey = ValueKey('national-focus-ai-connection-settings-schedule');
const _closeKey = ValueKey('national-focus-ai-connection-settings-close');
const _revokeKey = ValueKey('national-focus-ai-connection-settings-revoke');

void main() {
  testWidgets('重命名会去掉首尾空白并提示成功', (tester) async {
    final harness = _SheetHarness();
    await _pumpSheet(tester, harness);

    await tester.enterText(
      find.byKey(const ValueKey('national-focus-ai-connection-settings-label')),
      '  夜间 Codex  ',
    );
    await tester.tap(
      find.byKey(
        const ValueKey('national-focus-ai-connection-settings-save-label'),
      ),
    );
    await tester.pumpAndSettle();

    expect(harness.renameCalls, ['夜间 Codex']);
    expect(find.text('已重命名连接。'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.byKey(
              const ValueKey('national-focus-ai-connection-settings-label'),
            ),
          )
          .controller!
          .text,
      '夜间 Codex',
    );
  });

  testWidgets('空名称与未变化名称不会调用服务端', (tester) async {
    final harness = _SheetHarness();
    await _pumpSheet(tester, harness);
    final labelField = find.byKey(
      const ValueKey('national-focus-ai-connection-settings-label'),
    );
    final saveButton = find.byKey(
      const ValueKey('national-focus-ai-connection-settings-save-label'),
    );

    await tester.enterText(labelField, '   ');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.text('请输入连接名称。'), findsOneWidget);
    expect(harness.renameCalls, isEmpty);

    await tester.enterText(labelField, harness.grant.label);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.text('连接名称未变化。'), findsOneWidget);
    expect(harness.renameCalls, isEmpty);
  });

  testWidgets('延长租期按档位调用并提示', (tester) async {
    final harness = _SheetHarness();
    await _pumpSheet(tester, harness);

    for (final extension in [
      GrantLeaseExtension.sevenDays,
      GrantLeaseExtension.thirtyDays,
      GrantLeaseExtension.never,
    ]) {
      final button = find.byKey(
        ValueKey(
          'national-focus-ai-connection-settings-extend-${extension.name}',
        ),
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(harness.extendCalls.last, extension);
      expect(find.text('已延长连接有效期（${extension.label}）。'), findsOneWidget);
    }
    expect(harness.extendCalls, GrantLeaseExtension.values);
  });

  testWidgets('日程权限与记忆权限分别独立更新', (tester) async {
    final harness = _SheetHarness(scope: NationalFocusAiScope.readWrite);
    await _pumpSheet(tester, harness);

    final busySegment = find.descendant(
      of: find.byKey(_scheduleKey),
      matching: find.text('忙闲只读'),
    );
    await tester.ensureVisible(busySegment);
    await tester.pumpAndSettle();
    await tester.tap(busySegment);
    await tester.pumpAndSettle();

    expect(harness.scheduleCalls, [GrantScheduleAccess.busy]);
    expect(find.text(GrantScheduleAccess.busy.description), findsOneWidget);
    expect(find.text('已更新日程权限，外部客户端可能需要重连才能看到新工具。'), findsOneWidget);
    expect(harness.memoryCalls, isEmpty);

    final readWriteSegment = find.descendant(
      of: find.byKey(_memoryKey),
      matching: find.text('可读写记忆'),
    );
    await tester.ensureVisible(readWriteSegment);
    await tester.pumpAndSettle();
    await tester.tap(readWriteSegment);
    await tester.pumpAndSettle();

    expect(harness.memoryCalls, [GrantMemoryAccess.readWrite]);
    expect(harness.scheduleCalls, [GrantScheduleAccess.busy]);
  });

  testWidgets('只读连接的可读写记忆段不可选', (tester) async {
    final harness = _SheetHarness(scope: NationalFocusAiScope.read);
    await _pumpSheet(tester, harness);

    final memory = tester.widget<SegmentedButton<GrantMemoryAccess>>(
      find.byKey(_memoryKey),
    );
    expect(memory.selected, {GrantMemoryAccess.none});
    expect(
      memory.segments
          .where((segment) => segment.value == GrantMemoryAccess.readWrite)
          .single
          .enabled,
      isFalse,
    );
  });

  testWidgets('服务端失败时展示中文错误且保留原选择', (tester) async {
    final harness = _SheetHarness(scope: NationalFocusAiScope.readWrite);
    await _pumpSheet(tester, harness);

    final busySegment = find.descendant(
      of: find.byKey(_scheduleKey),
      matching: find.text('忙闲只读'),
    );
    await tester.ensureVisible(busySegment);
    await tester.pumpAndSettle();
    await tester.tap(busySegment);
    await tester.pumpAndSettle();

    harness.scheduleError = const NationalFocusAiAccessError('42501');
    final fullReadSegment = find.descendant(
      of: find.byKey(_scheduleKey),
      matching: find.text('完整只读'),
    );
    await tester.ensureVisible(fullReadSegment);
    await tester.pumpAndSettle();
    await tester.tap(fullReadSegment);
    await tester.pumpAndSettle();

    expect(find.text('当前账号状态不允许执行此操作，请重新登录后重试。'), findsOneWidget);
    final schedule = tester.widget<SegmentedButton<GrantScheduleAccess>>(
      find.byKey(_scheduleKey),
    );
    expect(schedule.selected, {GrantScheduleAccess.busy});
  });

  testWidgets('撤销成功时关闭抽屉并回传 true', (tester) async {
    final harness = _SheetHarness();
    await _pumpSheet(tester, harness);

    final revoke = find.byKey(_revokeKey);
    await tester.ensureVisible(revoke);
    await tester.pumpAndSettle();
    await tester.tap(revoke);
    await tester.pumpAndSettle();

    expect(harness.revokeCalls, 1);
    expect(find.byKey(_sheetKey), findsNothing);
    expect(harness.result, isTrue);
  });

  testWidgets('关闭按钮回传 false 且不触发撤销', (tester) async {
    final harness = _SheetHarness();
    await _pumpSheet(tester, harness);

    final close = find.byKey(_closeKey);
    await tester.ensureVisible(close);
    await tester.pumpAndSettle();
    await tester.tap(close);
    await tester.pumpAndSettle();

    expect(find.byKey(_sheetKey), findsNothing);
    expect(harness.result, isFalse);
    expect(harness.revokeCalls, 0);
  });
}

class _SheetHarness {
  _SheetHarness({this.scope = NationalFocusAiScope.readWrite})
    : grant = NationalFocusAiGrant(
        id: 'grant-1',
        label: 'Antigravity',
        agentPreset: 'antigravity',
        scope: scope,
        tokenPrefix: 'pacta_mcp_ab...',
        createdAt: DateTime.utc(2026, 12, 1),
        expiresAt: DateTime.utc(2026, 12, 20),
      );

  final NationalFocusAiScope scope;
  NationalFocusAiGrant grant;
  final renameCalls = <String>[];
  final extendCalls = <GrantLeaseExtension>[];
  final memoryCalls = <GrantMemoryAccess>[];
  final scheduleCalls = <GrantScheduleAccess>[];
  int revokeCalls = 0;
  bool? result;
  Object? renameError;
  Object? scheduleError;

  Future<NationalFocusAiGrant> rename(String label) async {
    renameCalls.add(label);
    final error = renameError;
    if (error != null) throw error;
    return grant = grant.copyWith(label: label);
  }

  Future<NationalFocusAiGrant> extend(GrantLeaseExtension extension) async {
    extendCalls.add(extension);
    final expiresAt = switch (extension) {
      GrantLeaseExtension.sevenDays => DateTime.utc(2026, 12, 27),
      GrantLeaseExtension.thirtyDays => DateTime.utc(2027, 1, 19),
      GrantLeaseExtension.never => null,
    };
    return grant = NationalFocusAiGrant(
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

  Future<NationalFocusAiGrant> setMemory(GrantMemoryAccess access) async {
    memoryCalls.add(access);
    return grant = grant.copyWith(memoryAccess: access);
  }

  Future<NationalFocusAiGrant> setSchedule(GrantScheduleAccess access) async {
    scheduleCalls.add(access);
    final error = scheduleError;
    if (error != null) throw error;
    return grant = grant.copyWith(scheduleAccess: access);
  }

  Future<bool> revoke() async {
    revokeCalls++;
    return true;
  }
}

Future<void> _pumpSheet(WidgetTester tester, _SheetHarness harness) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: pactaTheme(Brightness.light),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              key: const ValueKey('open-settings'),
              onPressed: () async {
                harness.result = await showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => NationalFocusAiConnectionSettingsSheet(
                    grant: harness.grant,
                    onRename: harness.rename,
                    onExtendLease: harness.extend,
                    onSetMemoryAccess: harness.setMemory,
                    onSetScheduleAccess: harness.setSchedule,
                    onRevoke: harness.revoke,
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
  await tester.tap(find.byKey(const ValueKey('open-settings')));
  await tester.pumpAndSettle();
  expect(find.byKey(_sheetKey), findsOneWidget);
}
