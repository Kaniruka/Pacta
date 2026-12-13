import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/app_version.dart';
import 'package:pacta/src/update/compatibility_policy.dart';
import 'package:pacta/src/update/forced_update_gate.dart';
import 'package:pacta/src/update/update_controller.dart';
import 'package:pacta/src/update/update_download_service.dart';
import 'package:pacta/src/update/update_http_client.dart';
import 'package:pacta/src/update/update_installer.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _sha(List<int> bytes) => sha256.convert(bytes).toString();

class _FakeHttp implements UpdateHttpClient {
  _FakeHttp(this.responder);

  final Future<UpdateHttpResponse> Function(
    Uri url,
    Map<String, String>? headers,
  )
  responder;
  final List<Uri> urls = <Uri>[];

  @override
  Future<UpdateHttpResponse> get(Uri url, {Map<String, String>? headers}) {
    urls.add(url);
    return responder(url, headers);
  }
}

class _FakePolicySource implements CompatibilityPolicySource {
  _FakePolicySource(this.policy);

  CompatibilityPolicy? policy;
  int calls = 0;

  @override
  Future<CompatibilityPolicy?> fetch() async {
    calls++;
    return policy;
  }
}

class _FakeInstaller implements IUpdateInstaller {
  _FakeInstaller(this.directory);

  final Directory directory;
  bool installResult = true;
  bool installCalled = false;
  bool folderOpened = false;
  Uri? openedUrl;
  UpdateInstallMode mode = UpdateInstallMode.installed;
  PendingInstall? pending;

  @override
  Future<Directory> downloadsDirectory() async => directory;

  @override
  Future<UpdateInstallMode> detectInstallMode() async => mode;

  @override
  Future<bool> installVerified({
    required File file,
    required String expectedSha256,
  }) async {
    installCalled = true;
    return installResult;
  }

  @override
  Future<bool> openReleasePage(Uri url) async {
    openedUrl = url;
    return true;
  }

  @override
  Future<bool> openDownloadFolder() async {
    folderOpened = true;
    return true;
  }

  @override
  Future<PendingInstall?> takePendingInstall() async => pending;
}

class _FakeFetcher implements IUpdateAssetFetcher {
  _FakeFetcher(this.bytes);

  final List<int> bytes;

  @override
  Future<ActiveDownload?> open(Uri url, {Map<String, String>? headers}) async =>
      ActiveDownload(
        statusCode: 200,
        bytes: Stream<List<int>>.value(bytes),
        contentLength: bytes.length,
      );
}

Map<String, Object?> _release(
  String tag, {
  String? manifestUrl,
  String body = '',
}) => <String, Object?>{
  'tag_name': tag,
  'name': 'Pacta $tag',
  'body': body,
  'draft': false,
  'prerelease': true,
  'html_url': 'https://github.com/Kaniruka/Pacta/releases/tag/$tag',
  'assets': manifestUrl == null
      ? const <Object?>[]
      : <Object?>[
          <String, Object?>{
            'name': 'manifest.json',
            'browser_download_url': manifestUrl,
          },
        ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tempDir = await Directory.systemTemp.createTemp('pacta-update-ctl-');
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  UpdateController build({
    UpdateHttpClient? http,
    CompatibilityPolicySource? policySource,
    IUpdateInstaller? installer,
    UpdateDownloadService? downloader,
    String version = '0.6.1+8',
    int schema = 7,
    Duration interval = Duration.zero,
  }) => UpdateController(
    currentVersion: version,
    platformKey: 'android-arm64',
    localSnapshotSchemaVersion: schema,
    client: http == null ? null : GitHubReleaseClient(http: http),
    policySource: policySource,
    installer: installer ?? _FakeInstaller(tempDir),
    downloader: downloader,
    automaticInterval: interval,
  );

  Future<void> settle() async {
    for (var i = 0; i < 6; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  group('检查与 ETag', () {
    test('200 保存 ETag 与目录；304 服用缓存；无缓存才失败', () async {
      var calls = 0;
      late String etag;
      final http = _FakeHttp((url, headers) async {
        calls++;
        if (calls == 1) {
          etag = '"v1"';
          return UpdateHttpResponse(
            statusCode: 200,
            body: jsonEncode(<Object?>[_release('v0.7.0')]),
            headers: <String, String>{'etag': etag},
          );
        }
        expect(headers!['If-None-Match'], etag);
        return const UpdateHttpResponse(statusCode: 304, body: '');
      });
      final controller = build(http: http);
      await controller.check();
      expect(controller.checkPhase, UpdateCheckPhase.updateAvailable);
      expect(controller.candidate!.latest.short, '0.7.0');
      expect(await const UpdatePreferencesProbe().etag(), etag);

      await controller.check(manual: true);
      expect(calls, 2);
      expect(controller.checkPhase, UpdateCheckPhase.updateAvailable);
    });

    test('断网但已有缓存时继续使用上次的目录', () async {
      await const UpdatePreferencesProbe().seedCatalog(
        json: <Object?>[_release('v0.7.0')],
      );
      final controller = build(
        http: _FakeHttp((_, _) async => throw StateError('offline')),
      );
      await controller.check();
      expect(controller.checkPhase, UpdateCheckPhase.updateAvailable);
      expect(controller.candidate!.latest.short, '0.7.0');
    });

    test('无 client 或无缓存且请求失败时报可重试错误', () async {
      final noClient = build();
      await noClient.check();
      expect(noClient.checkPhase, UpdateCheckPhase.idle);

      final offline = build(
        http: _FakeHttp((_, _) async => throw StateError('offline')),
      );
      await offline.check();
      expect(offline.checkPhase, UpdateCheckPhase.failed);
      expect(offline.checkError, contains('稍后再试'));
    });

    test('自动检查受间隔节流，手动检查绕过', () async {
      var calls = 0;
      final controller = build(
        http: _FakeHttp((_, _) async {
          calls++;
          return UpdateHttpResponse(
            statusCode: 200,
            body: jsonEncode(<Object?>[_release('v0.7.0')]),
          );
        }),
        interval: const Duration(hours: 6),
      );
      await controller.check();
      expect(calls, 1);
      await controller.check();
      expect(calls, 1);
      await controller.check(manual: true);
      expect(calls, 2);
    });
  });

  group('更新说明与提示节奏', () {
    test('优先在线正文，离线回退内置内容', () async {
      final controller = build(
        http: _FakeHttp(
          (_, _) async => UpdateHttpResponse(
            statusCode: 200,
            body: jsonEncode(<Object?>[_release('v0.7.0', body: '真·更新说明')]),
          ),
        ),
      );
      await controller.check();
      expect(controller.changelogText, '真·更新说明');
      expect(controller.changelogFromNetwork, isTrue);

      final offline = build();
      expect(offline.changelogText, contains('随手记'));
      expect(offline.changelogFromNetwork, isFalse);
    });

    test('What\'s New 与当前更新日志按本机版本 Tag 匹配，不混入更高版说明', () async {
      final controller = build(
        version: '0.7.0+9',
        http: _FakeHttp(
          (_, _) async => UpdateHttpResponse(
            statusCode: 200,
            body: jsonEncode(<Object?>[
              _release('v0.7.1', body: '未来 0.7.1 说明'),
              _release('v0.7.0', body: '当前 0.7.0 说明'),
            ]),
          ),
        ),
      );
      await controller.check();
      expect(controller.candidate!.latest.short, '0.7.1');
      expect(controller.changelogText, '未来 0.7.1 说明');
      expect(controller.currentChangelogText, '当前 0.7.0 说明');
      expect(controller.currentChangelogFromNetwork, isTrue);

      final noMatch = build(
        version: '0.7.0+9',
        http: _FakeHttp(
          (_, _) async => UpdateHttpResponse(
            statusCode: 200,
            body: jsonEncode(<Object?>[
              _release('v0.7.1', body: '未来 0.7.1 说明'),
            ]),
          ),
        ),
      );
      await noMatch.check();
      expect(noMatch.currentChangelogFromNetwork, isFalse);
      expect(noMatch.currentChangelogText, contains('随手记'));
    });

    test('稍后只在本次使用期间抑制；忽略按版本持久化', () async {
      final http = _FakeHttp(
        (_, _) async => UpdateHttpResponse(
          statusCode: 200,
          body: jsonEncode(<Object?>[_release('v0.7.0')]),
        ),
      );
      final controller = build(http: http);
      await controller.check();
      expect(await controller.shouldPromptPreUpdate(), isTrue);
      controller.snoozePreUpdate();
      expect(await controller.shouldPromptPreUpdate(), isFalse);

      // 新进程（同版本仍被忽略）。
      await controller.ignorePreUpdate();
      final restarted = build(http: http);
      await restarted.check(manual: true);
      expect(await restarted.shouldPromptPreUpdate(), isFalse);

      // 更高版本恢复提示。
      final higher = build(
        http: _FakeHttp(
          (_, _) async => UpdateHttpResponse(
            statusCode: 200,
            body: jsonEncode(<Object?>[_release('v0.8.0')]),
          ),
        ),
      );
      await higher.check();
      expect(await higher.shouldPromptPreUpdate(), isTrue);
    });

    test('升级后首次冷启弹一次；首次安装与已阅版本不弹', () async {
      await const UpdatePreferencesProbe().seedLastSeen(null);
      final firstInstall = build(version: '0.7.0+9');
      await firstInstall.evaluateWhatsNew();
      expect(firstInstall.whatsNewVisible, isFalse);
      expect(await const UpdatePreferencesProbe().lastSeen(), '0.7.0+9');

      await const UpdatePreferencesProbe().seedLastSeen('0.6.1+8');
      final upgraded = build(version: '0.7.0+9');
      await upgraded.evaluateWhatsNew();
      expect(upgraded.whatsNewVisible, isTrue);
      await upgraded.dismissWhatsNew();
      expect(upgraded.whatsNewVisible, isFalse);

      // 再次冷启（同版本）不再弹。
      final secondLaunch = build(version: '0.7.0+9');
      await secondLaunch.evaluateWhatsNew();
      expect(secondLaunch.whatsNewVisible, isFalse);
    });
  });

  group('强制更新门', () {
    test('云端策略高于本机版本时锁定，并冻结同步/写入', () async {
      final controller = build(
        policySource: _FakePolicySource(
          const CompatibilityPolicy(
            source: CompatibilitySource.cloud,
            minAppVersion: AppVersion(0, 7, 0),
          ),
        ),
      );
      await controller.refreshCloudPolicy();
      expect(controller.isForcedLocked, isTrue);
      expect(controller.allowsCloudSync, isFalse);
      expect(controller.allowsBusinessWrites, isFalse);
    });

    test('清单兜底在无云端信号时生效', () async {
      const manifestUrl =
          'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/manifest.json';
      final manifest = jsonEncode(<String, Object?>{
        'version': '0.7.0',
        'min_required_version': '0.7.0',
        'snapshot_schema_version': 7,
        'update_reason': '请更新后继续同步。',
      });
      final controller = build(
        http: _FakeHttp(
          (url, _) async => url.path.endsWith('manifest.json')
              ? UpdateHttpResponse(statusCode: 200, body: manifest)
              : UpdateHttpResponse(
                  statusCode: 200,
                  body: jsonEncode(<Object?>[
                    _release('v0.7.0', manifestUrl: manifestUrl),
                  ]),
                ),
        ),
      );
      await controller.check();
      await settle();
      expect(controller.isForcedLocked, isTrue);
      expect(controller.compatibility.source, CompatibilitySource.manifest);
      expect(controller.compatibility.reasonText, '请更新后继续同步。');
    });

    test('离线冷启恢复上次清单的强制门与离线更新说明', () async {
      const manifestUrl =
          'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/manifest.json';
      final manifest = jsonEncode(<String, Object?>{
        'version': '0.7.0',
        'min_required_version': '0.7.0',
        'snapshot_schema_version': 7,
        'update_reason': '请更新后继续同步。',
        'changelog': '离线也能看到的更新说明。',
      });
      final online = build(
        http: _FakeHttp(
          (url, _) async => url.path.endsWith('manifest.json')
              ? UpdateHttpResponse(statusCode: 200, body: manifest)
              : UpdateHttpResponse(
                  statusCode: 200,
                  body: jsonEncode(<Object?>[
                    _release('v0.7.0', manifestUrl: manifestUrl),
                  ]),
                ),
        ),
      );
      await online.check();
      await settle();
      expect(online.isForcedLocked, isTrue);

      // 同一设备离线重启：不联网、拿不到云端策略，也要保留已收到的强制门。
      final offline = build();
      await offline.onColdStart();
      expect(offline.isForcedLocked, isTrue);
      expect(offline.compatibility.source, CompatibilitySource.manifest);
      expect(offline.compatibility.reasonText, '请更新后继续同步。');
      expect(offline.changelogText, '离线也能看到的更新说明。');
    });

    test('专注进行中只冻结同步，结算后锁定', () async {
      final controller = build();
      controller.setFocusActive(true);
      controller.applyCloudPolicy(
        const CompatibilityPolicy(
          source: CompatibilitySource.cloud,
          minSnapshotSchemaVersion: 8,
        ),
      );
      expect(controller.gate.phase, ForcedUpdatePhase.deferred);
      expect(controller.allowsCloudSync, isFalse);
      expect(controller.isForcedLocked, isFalse);

      controller.setFocusActive(false);
      expect(controller.isForcedLocked, isTrue);
    });

    test('离线（拿不到策略）绝不误锁', () async {
      final controller = build(policySource: _FakePolicySource(null));
      await controller.refreshCloudPolicy();
      expect(controller.gate.phase, ForcedUpdatePhase.inactive);
      expect(controller.allowsCloudSync, isTrue);
      expect(controller.allowsBusinessWrites, isTrue);
    });
  });

  group('下载与安装', () {
    late List<int> payload;
    late String manifestText;
    late String manifestUrl;

    setUp(() {
      payload = utf8.encode('verified installer bytes');
      manifestUrl = 'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/manifest.json';
      manifestText = jsonEncode(<String, Object?>{
        'version': '0.7.0',
        'assets': <Object?>[
          <String, Object?>{
            'platform': 'android-arm64',
            'url': 'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/a.apk',
            'sha256': _sha(payload),
          },
        ],
      });
    });

    UpdateHttpClient http() => _FakeHttp(
      (url, _) async => url.path.endsWith('manifest.json')
          ? UpdateHttpResponse(statusCode: 200, body: manifestText)
          : UpdateHttpResponse(
              statusCode: 200,
              body: jsonEncode(<Object?>[
                _release('v0.7.0', manifestUrl: manifestUrl),
              ]),
            ),
    );

    test('下载→校验→就绪→安装', () async {
      final installer = _FakeInstaller(tempDir);
      final controller = build(
        http: http(),
        installer: installer,
        downloader: UpdateDownloadService(
          fetcher: _FakeFetcher(payload),
          installer: installer,
        ),
      );
      await controller.check();
      expect(controller.canDownload, isTrue);

      await controller.startDownload();
      expect(controller.downloadPhase, UpdateDownloadPhase.ready);
      expect(controller.downloadFraction, 1.0);

      expect(await controller.installDownloaded(), isTrue);
      expect(installer.installCalled, isTrue);
    });

    test('安装被平台拒绝时回退打开 Release 页面；便携版先开下载目录', () async {
      final installer = _FakeInstaller(tempDir)..installResult = false;
      final controller = build(
        http: http(),
        installer: installer,
        downloader: UpdateDownloadService(
          fetcher: _FakeFetcher(payload),
          installer: installer,
        ),
      );
      await controller.check();
      await controller.startDownload();
      await controller.installDownloaded();
      expect(installer.openedUrl.toString(), contains('/releases/tag/v0.7.0'));

      installer.mode = UpdateInstallMode.portable;
      installer.folderOpened = false;
      await controller.installDownloaded();
      expect(installer.folderOpened, isTrue);
    });

    test('下载字节被篡改时失败并保留可重试状态', () async {
      manifestText = jsonEncode(<String, Object?>{
        'version': '0.7.0',
        'assets': <Object?>[
          <String, Object?>{
            'platform': 'android-arm64',
            'url': 'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/a.apk',
            'sha256': List<String>.filled(64, 'a').join(),
          },
        ],
      });
      final installer = _FakeInstaller(tempDir);
      final controller = build(
        http: http(),
        installer: installer,
        downloader: UpdateDownloadService(
          fetcher: _FakeFetcher(payload),
          installer: installer,
        ),
      );
      await controller.check();
      await controller.startDownload();
      expect(controller.downloadPhase, UpdateDownloadPhase.failed);
      expect(controller.downloadError, contains('校验'));
      expect(installer.installCalled, isFalse);
    });

    test('清单版本低于已发现版本时拒绝下载，避免旧包冒充新版', () async {
      manifestText = jsonEncode(<String, Object?>{
        'version': '0.6.0',
        'assets': <Object?>[
          <String, Object?>{
            'platform': 'android-arm64',
            'url': 'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/a.apk',
            'sha256': _sha(payload),
          },
        ],
      });
      final installer = _FakeInstaller(tempDir);
      final controller = build(
        http: http(),
        installer: installer,
        downloader: UpdateDownloadService(
          fetcher: _FakeFetcher(payload),
          installer: installer,
        ),
      );
      await controller.check();
      await controller.startDownload();
      expect(controller.downloadPhase, UpdateDownloadPhase.failed);
      expect(controller.downloadError, contains('安装信息'));
      expect(installer.installCalled, isFalse);
    });

    test('缺少清单时给出可读的失败提示', () async {
      final controller = build(
        http: _FakeHttp(
          (_, _) async => UpdateHttpResponse(
            statusCode: 200,
            body: jsonEncode(<Object?>[_release('v0.7.0')]),
          ),
        ),
        installer: _FakeInstaller(tempDir),
        downloader: UpdateDownloadService(
          fetcher: _FakeFetcher(payload),
          installer: _FakeInstaller(tempDir),
        ),
      );
      await controller.check();
      expect(controller.canDownload, isFalse);
      await controller.startDownload();
      expect(controller.downloadPhase, UpdateDownloadPhase.failed);
      expect(controller.downloadError, contains('下载页面'));
    });
  });
}

/// 直接读写 SharedPreferences 的小探针，避免把持久化细节抄进每个用例。
class UpdatePreferencesProbe {
  const UpdatePreferencesProbe();

  Future<String?> etag() async => (await SharedPreferences.getInstance())
      .getString('pacta.update.catalog_etag');

  Future<void> seedCatalog({required Object? json}) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('pacta.update.catalog_cache', jsonEncode(json));
  }

  Future<void> seedLastSeen(String? value) async {
    final preferences = await SharedPreferences.getInstance();
    if (value == null) {
      await preferences.remove('pacta.update.last_seen_version');
    } else {
      await preferences.setString('pacta.update.last_seen_version', value);
    }
  }

  Future<String?> lastSeen() async => (await SharedPreferences.getInstance())
      .getString('pacta.update.last_seen_version');
}
