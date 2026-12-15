import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/profile/about_pacta_page.dart';
import 'package:pacta/src/update/app_version.dart';
import 'package:pacta/src/update/compatibility_policy.dart';
import 'package:pacta/src/update/update_controller.dart';
import 'package:pacta/src/update/update_download_service.dart';
import 'package:pacta/src/update/update_forced_overlay.dart';
import 'package:pacta/src/update/update_http_client.dart';
import 'package:pacta/src/update/update_installer.dart';
import 'package:pacta/src/update/update_sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pacta_headless_screenshot.dart';

/// 无头截图：`关于 Pacta` 的更新入口、升级前弹层、本次更新内容与强制锁屏，
/// 亮/暗主题 + 360dp 窄屏。默认跳过，运行：
///
/// ```
/// flutter test test/tool/v07_t09_update_screenshots_test.dart \
///   --dart-define=PACTA_SCREENSHOTS=true
/// ```
///
/// 输出到 `.scratch/v07-t09/`，由多模态读图复核。
const _enabled = bool.fromEnvironment('PACTA_SCREENSHOTS', defaultValue: false);
const _outDir = '.scratch/v07-t09';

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

Map<String, Object?> _release() => <String, Object?>{
  'tag_name': 'v0.7.0',
  'name': 'Pacta v0.7.0',
  'body': '新增随手记与独立数据页。\n国策树改为全屏画布，单指即可平移。',
  'draft': false,
  'prerelease': true,
  'html_url': 'https://github.com/Kaniruka/Pacta/releases/tag/v0.7.0',
  'assets': <Object?>[
    <String, Object?>{
      'name': 'manifest.json',
      'browser_download_url': 'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/manifest.json',
    },
  ],
};

UpdateController _controller() => UpdateController(
  currentVersion: '0.6.1+8',
  platformKey: 'android-arm64',
  localSnapshotSchemaVersion: 7,
  client: GitHubReleaseClient(
    http: _StaticHttp(jsonEncode(<Object?>[_release()])),
  ),
  installer: const UnsupportedUpdateInstaller(),
  downloader: UpdateDownloadService(
    fetcher: _NoopFetcher(),
    installer: const UnsupportedUpdateInstaller(),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!_enabled) return;

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<void> capture(
    WidgetTester tester,
    Widget child,
    Brightness brightness,
    String name,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: pactaTheme(brightness),
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(_outDir).createSync(recursive: true);
      File('$_outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    debugPrint('captured $_outDir/$name.png');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('capture update surfaces', (tester) async {
    await loadPactaTestFonts();

    final controller = _controller();
    await tester.runAsync(() => controller.check());
    expect(controller.updateAvailable, isTrue);

    await capture(
      tester,
      AboutPactaPage(updateController: controller),
      Brightness.light,
      '360-about-light',
    );
    await capture(
      tester,
      AboutPactaPage(updateController: controller),
      Brightness.dark,
      '360-about-dark',
    );

    // 升级前弹层：亮/暗各一张。
    for (final brightness in Brightness.values) {
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: pactaTheme(brightness),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => showUpdatePromptSheet(context, controller),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory(_outDir).createSync(recursive: true);
        File('$_outDir/360-pre-update-${brightness.name}.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    }

    // 强制锁屏：空闲立即锁定。
    final forced = _controller();
    await tester.runAsync(() => forced.check());
    forced.applyCloudPolicy(
      const CompatibilityPolicy(
        source: CompatibilitySource.cloud,
        minAppVersion: AppVersion(0, 7, 0),
        updateReason: '云端数据格式已升级，请更新 Pacta 后继续同步。',
      ),
    );
    expect(forced.isForcedLocked, isTrue);
    await capture(
      tester,
      ForcedUpdateOverlay(controller: forced, onOpenReleasePage: () async {}),
      Brightness.light,
      '360-forced-light',
    );
    await capture(
      tester,
      ForcedUpdateOverlay(controller: forced, onOpenReleasePage: () async {}),
      Brightness.dark,
      '360-forced-dark',
    );

    // 强制锁屏下载失败态：错误信息下的「重试 / 前往网页下载」竖排组。
    final failed = _controller();
    await tester.runAsync(() => failed.check());
    await tester.runAsync(() => failed.startDownload());
    expect(failed.downloadPhase, UpdateDownloadPhase.failed);
    failed.applyCloudPolicy(
      const CompatibilityPolicy(
        source: CompatibilitySource.cloud,
        minAppVersion: AppVersion(0, 7, 0),
        updateReason: '云端数据格式已升级，请更新 Pacta 后继续同步。',
      ),
    );
    await capture(
      tester,
      ForcedUpdateOverlay(controller: failed, onOpenReleasePage: () async {}),
      Brightness.light,
      '360-forced-failed-light',
    );

    // 专注进行中的非打断提示。
    final deferred = _controller();
    deferred.setFocusActive(true);
    deferred.applyCloudPolicy(
      const CompatibilityPolicy(
        source: CompatibilitySource.cloud,
        minSnapshotSchemaVersion: 8,
      ),
    );
    await capture(
      tester,
      Scaffold(
        body: Column(
          children: [
            DeferredUpdateBanner(controller: deferred),
            const Expanded(child: SizedBox.shrink()),
          ],
        ),
      ),
      Brightness.light,
      '360-deferred-light',
    );
  });
}
