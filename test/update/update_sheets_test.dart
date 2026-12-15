import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/profile/about_pacta_page.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';
import 'package:pacta/src/update/app_version.dart';
import 'package:pacta/src/update/compatibility_policy.dart';
import 'package:pacta/src/update/update_controller.dart';
import 'package:pacta/src/update/update_download_service.dart';
import 'package:pacta/src/update/update_forced_overlay.dart';
import 'package:pacta/src/update/update_http_client.dart';
import 'package:pacta/src/update/update_installer.dart';
import 'package:pacta/src/update/update_mirror.dart';
import 'package:pacta/src/update/update_mirror_speed.dart';
import 'package:pacta/src/update/update_sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/button_visual_geometry.dart';

class _StaticHttp implements UpdateHttpClient {
  _StaticHttp(this.body);

  final String body;

  @override
  Future<UpdateHttpResponse> get(
    Uri url, {
    Map<String, String>? headers,
  }) async => UpdateHttpResponse(statusCode: 200, body: body);
}

class _NoopFetcher implements IUpdateAssetFetcher {
  @override
  Future<ActiveDownload?> open(Uri url, {Map<String, String>? headers}) async =>
      null;
}

Map<String, Object?> _release({
  String tag = 'v0.7.0',
  bool withManifest = true,
}) => <String, Object?>{
  'tag_name': tag,
  'name': 'Pacta $tag',
  'body': '真·更新说明：新增随手记与数据页。',
  'draft': false,
  'prerelease': true,
  'html_url': 'https://github.com/Kaniruka/Pacta/releases/tag/$tag',
  'assets': withManifest
      ? <Object?>[
          <String, Object?>{
            'name': 'manifest.json',
            'browser_download_url':
                'https://github.com/Kaniruka/Pacta/releases/download/$tag/manifest.json',
          },
        ]
      : const <Object?>[],
};

class _FakeSpeedTester extends UpdateMirrorSpeedTester {
  _FakeSpeedTester(this.results) : super(http: _StaticHttp(''));

  final Map<String, UpdateMirrorProbeResult> results;

  @override
  Future<UpdateMirrorProbeResult> probe(UpdateMirror mirror) async =>
      results[mirror.storageKey] ?? const UpdateMirrorProbeResult.unavailable();
}

UpdateController _controller({
  String version = '0.6.1+8',
  bool withManifest = true,
  UpdateHttpClient? http,
  UpdateMirrorSpeedTester? speedTester,
}) => UpdateController(
  currentVersion: version,
  platformKey: 'android-arm64',
  localSnapshotSchemaVersion: 7,
  mirrorSpeedTester: speedTester,
  client: GitHubReleaseClient(
    http:
        http ??
        _StaticHttp(
          jsonEncode(<Object?>[_release(withManifest: withManifest)]),
        ),
  ),
  installer: const UnsupportedUpdateInstaller(),
  downloader: UpdateDownloadService(
    fetcher: _NoopFetcher(),
    installer: const UnsupportedUpdateInstaller(),
  ),
);

Future<void> _pumpHost(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(420, 900),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(theme: pactaTheme(Brightness.light), home: child),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('升级前弹层展示更新说明，稍后关闭后同进程不再提示', (tester) async {
    final controller = _controller();
    await tester.runAsync(() => controller.check());
    await _pumpHost(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showUpdatePromptSheet(context, controller),
          child: const Text('打开'),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    expect(find.text('发现新版本 0.7.0'), findsOneWidget);
    expect(find.textContaining('真·更新说明'), findsOneWidget);
    expect(find.byKey(const ValueKey('update-later')), findsOneWidget);
    expect(find.byKey(const ValueKey('update-ignore-version')), findsOneWidget);
    expect(find.byKey(const ValueKey('update-download')), findsOneWidget);
    // 面向用户文案不出现技术机制。
    expect(find.textContaining('SHA-256'), findsNothing);
    expect(find.textContaining('Changelog'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('update-later')));
    await tester.pumpAndSettle();
    expect(find.text('发现新版本 0.7.0'), findsNothing);
    await tester.runAsync(() async {
      expect(await controller.shouldPromptPreUpdate(), isFalse);
    });
  });

  testWidgets('忽略此版本后重启同版本不再提示', (tester) async {
    final first = _controller();
    await tester.runAsync(() => first.check());
    await tester.runAsync(() => first.ignorePreUpdate());

    final restarted = _controller();
    await tester.runAsync(() => restarted.check(manual: true));
    await tester.runAsync(() async {
      expect(await restarted.shouldPromptPreUpdate(), isFalse);
    });
  });

  testWidgets('本次更新内容只在升级后首启显示一次', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'pacta.update.last_seen_version': '0.6.1+8',
    });
    final controller = _controller(version: '0.7.0+9');
    await tester.runAsync(() => controller.evaluateWhatsNew());
    expect(controller.whatsNewVisible, isTrue);

    await _pumpHost(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showWhatsNewSheet(context, controller),
          child: const Text('打开'),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('本次更新内容'), findsOneWidget);
    expect(find.text('Pacta 0.7.0'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('whats-new-dismiss')));
    await tester.pumpAndSettle();
    expect(find.text('本次更新内容'), findsNothing);
    expect(controller.whatsNewVisible, isFalse);

    final relaunch = _controller(version: '0.7.0+9');
    await tester.runAsync(() => relaunch.evaluateWhatsNew());
    expect(relaunch.whatsNewVisible, isFalse);
  });

  testWidgets('本次更新内容被遮罩关闭后仍只出现一次', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'pacta.update.last_seen_version': '0.6.1+8',
    });
    final controller = _controller(version: '0.7.0+9');
    await tester.runAsync(() => controller.evaluateWhatsNew());
    expect(controller.whatsNewVisible, isTrue);

    await _pumpHost(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showWhatsNewSheet(context, controller),
          child: const Text('打开'),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('本次更新内容'), findsOneWidget);

    // 不点「知道了」，直接点遮罩关闭（与滑动关闭走同一段路由结束逻辑）。
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('本次更新内容'), findsNothing);
    expect(controller.whatsNewVisible, isFalse);

    final relaunch = _controller(version: '0.7.0+9');
    await tester.runAsync(() => relaunch.evaluateWhatsNew());
    expect(relaunch.whatsNewVisible, isFalse);
  });

  testWidgets('强制更新锁屏没有稍后/忽略，只保留升级动作', (tester) async {
    final controller = _controller();
    await tester.runAsync(() => controller.check());
    controller.applyCloudPolicy(
      const CompatibilityPolicy(
        source: CompatibilitySource.cloud,
        minAppVersion: AppVersion(0, 7, 0),
        updateReason: '云端数据格式已升级，请更新后继续同步。',
      ),
    );
    await _pumpHost(
      tester,
      ForcedUpdateOverlay(
        controller: controller,
        onOpenReleasePage: () async {},
      ),
    );

    expect(find.text('需要更新后继续使用'), findsOneWidget);
    expect(find.text('云端数据格式已升级，请更新后继续同步。'), findsOneWidget);
    expect(find.textContaining('云端同步与新的记录已暂停'), findsOneWidget);
    expect(find.byKey(const ValueKey('forced-download')), findsOneWidget);
    expect(find.text('稍后'), findsNothing);
    expect(find.text('忽略此版本'), findsNothing);
  });

  testWidgets('强制更新失败态：组内真实 8dp，视觉 40dp，命中区 48dp', (tester) async {
    final controller = _controller();
    await tester.runAsync(() async {
      await controller.check();
      await controller.startDownload();
    });
    expect(controller.downloadPhase, UpdateDownloadPhase.failed);

    await _pumpHost(
      tester,
      ForcedUpdateOverlay(
        controller: controller,
        onOpenReleasePage: () async {},
      ),
    );

    final retryFinder = find.widgetWithText(FilledButton, '重试');
    final webFinder = find.widgetWithText(OutlinedButton, '前往网页下载');
    final retryVisualRect = buttonVisualRect(tester, retryFinder);
    final webVisualRect = buttonVisualRect(tester, webFinder);
    final retryTapRect = buttonTapTargetRect(tester, retryFinder);
    final webTapRect = buttonTapTargetRect(tester, webFinder);
    expect(
      webVisualRect.top - retryVisualRect.bottom,
      moreOrLessEquals(PactaSpacing.verticalButtonGroupGap, epsilon: 0.01),
      reason: '失败提示下的两颗动作按钮是同一竖排组，真实视觉空白为 8dp',
    );
    expect(
      webTapRect.top - retryTapRect.bottom,
      moreOrLessEquals(0, epsilon: 0.01),
      reason: '48dp 命中盒紧邻相接，不重叠',
    );
    expectDefaultButtonGeometry(tester, retryFinder);
    expectDefaultButtonGeometry(tester, webFinder);
  });

  testWidgets('等待专注结束的提示是非打断横幅', (tester) async {
    final controller = _controller();
    controller.setFocusActive(true);
    controller.applyCloudPolicy(
      const CompatibilityPolicy(
        source: CompatibilitySource.cloud,
        minSnapshotSchemaVersion: 8,
      ),
    );
    expect(controller.isForcedDeferred, isTrue);
    await _pumpHost(tester, DeferredUpdateBanner(controller: controller));
    expect(
      find.byKey(const ValueKey('deferred-update-banner')),
      findsOneWidget,
    );
    expect(find.textContaining('当前专注或预约结束后'), findsOneWidget);
  });

  testWidgets('下载源弹层保存加速镜像', (tester) async {
    final controller = _controller();
    await _pumpHost(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showUpdateMirrorSheet(context, controller),
          child: const Text('打开'),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(UpdateMirror.builtin.first.label));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      expect(await controller.readMirror(), UpdateMirror.builtin.first);
    });
  });

  testWidgets('下载源测速显示毫秒胶囊且切自定义不误填内置地址', (tester) async {
    final speedTester = _FakeSpeedTester({
      UpdateMirror.direct.storageKey: UpdateMirrorProbeResult.success(120),
      UpdateMirror.builtin[0].storageKey: UpdateMirrorProbeResult.success(800),
      UpdateMirror.builtin[1].storageKey: UpdateMirrorProbeResult.success(2200),
      UpdateMirror.builtin[2].storageKey:
          const UpdateMirrorProbeResult.timeout(),
    });
    final controller = _controller(speedTester: speedTester);
    await tester.runAsync(
      () => controller.saveMirror(UpdateMirror.builtin.first),
    );
    await _pumpHost(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showUpdateMirrorSheet(context, controller),
          child: const Text('打开'),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    expect(find.text('github.com'), findsOneWidget);
    expect(find.text('ghfast.top'), findsOneWidget);
    // 已保存的是内置镜像；切到自定义时输入框必须保持为空。
    await tester.ensureVisible(find.text('自定义镜像'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('自定义镜像'));
    await tester.pumpAndSettle();
    final prefixField = tester.widget<TextField>(
      find.byKey(const ValueKey('update-mirror-custom-prefix')),
    );
    expect(prefixField.controller!.text, isEmpty);

    await tester.tap(find.byKey(const ValueKey('update-mirror-speed-test')));
    await tester.pumpAndSettle();

    PactaStatusBadge badgeFor(String key) => tester.widget<PactaStatusBadge>(
      find.byKey(ValueKey('update-mirror-speed-badge-$key')),
    );
    expect(find.text('120 ms'), findsOneWidget);
    expect(
      badgeFor(UpdateMirror.direct.storageKey).tone,
      PactaStatusBadgeTone.success,
    );
    expect(find.text('800 ms'), findsOneWidget);
    expect(
      badgeFor(UpdateMirror.builtin[0].storageKey).tone,
      PactaStatusBadgeTone.warning,
    );
    expect(find.text('2200 ms'), findsOneWidget);
    expect(
      badgeFor(UpdateMirror.builtin[1].storageKey).tone,
      PactaStatusBadgeTone.error,
    );
    expect(find.text('超时'), findsOneWidget);
    expect(
      find.byKey(
        ValueKey(
          'update-mirror-speed-badge-${UpdateMirror.builtin[2].storageKey}',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('update-mirror-speed-badge-custom')),
      findsNothing,
      reason: '空自定义源不参与测速',
    );
  });

  testWidgets('关于页常驻检查更新与更新日志，有新版时展示摘要', (tester) async {
    final controller = _controller();
    await tester.runAsync(() => controller.check());
    await _pumpHost(
      tester,
      AboutPactaPage(updateController: controller),
      size: const Size(420, 1600),
    );

    expect(find.text('检查更新'), findsOneWidget);
    expect(find.text('更新日志'), findsOneWidget);
    expect(find.text('下载源'), findsOneWidget);
    expect(find.text('有新版本 0.7.0'), findsOneWidget);
    expect(find.textContaining('SHA-256'), findsNothing);
    expect(find.textContaining('Changelog'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('about-check-update-entry')));
    await tester.pumpAndSettle();
    expect(find.text('发现新版本 0.7.0'), findsOneWidget);
  });
}
