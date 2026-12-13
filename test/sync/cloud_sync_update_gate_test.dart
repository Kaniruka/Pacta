import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/sync/cloud_sync_flow.dart';

void main() {
  testWidgets('强制更新锁定期同步入口只提示，不进入传输', (tester) async {
    final flow = CloudSyncFlow(
      repository: null,
      onDownloaded: () async {},
      canSync: () => false,
    );
    addTearDown(flow.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => flow.open(context),
              child: const Text('同步'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('同步'));
    await tester.pumpAndSettle();
    expect(find.text('需要更新 Pacta 后才能继续同步。'), findsOneWidget);
  });

  testWidgets('允许同步时不会出现锁定提示', (tester) async {
    final flow = CloudSyncFlow(
      repository: null,
      onDownloaded: () async {},
      canSync: () => true,
    );
    addTearDown(flow.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => flow.open(context),
              child: const Text('同步'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('同步'));
    await tester.pumpAndSettle();
    expect(find.text('需要更新 Pacta 后才能继续同步。'), findsNothing);
  });

  testWidgets('同步前先重新读取云端策略，再按新判定拦截', (tester) async {
    var refreshed = false;
    var allowed = true;
    final flow = CloudSyncFlow(
      repository: null,
      onDownloaded: () async {},
      canSync: () => allowed,
      refreshPolicyBeforeSync: () async {
        refreshed = true;
        allowed = false;
      },
    );
    addTearDown(flow.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => flow.open(context),
              child: const Text('同步'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('同步'));
    await tester.pumpAndSettle();
    expect(refreshed, isTrue);
    expect(find.text('需要更新 Pacta 后才能继续同步。'), findsOneWidget);
  });
}
