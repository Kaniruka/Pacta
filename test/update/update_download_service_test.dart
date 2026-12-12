import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/release_manifest.dart';
import 'package:pacta/src/update/update_download_service.dart';
import 'package:pacta/src/update/update_installer.dart';
import 'package:pacta/src/update/update_mirror.dart';

class _MapFetcher implements IUpdateAssetFetcher {
  _MapFetcher(this.responses);

  /// URL 前缀 -> (状态码, 字节)。
  final Map<String, (int, List<int>)> responses;
  final List<Uri> requested = <Uri>[];
  bool cancelledMidway = false;

  @override
  Future<ActiveDownload?> open(Uri url, {Map<String, String>? headers}) async {
    requested.add(url);
    final source = url.toString();
    for (final entry in responses.entries) {
      if (source.startsWith(entry.key)) {
        final (status, bytes) = entry.value;
        return ActiveDownload(
          statusCode: status,
          bytes: Stream<List<int>>.fromIterable(<List<int>>[
            bytes.sublist(0, bytes.length ~/ 2),
            bytes.sublist(bytes.length ~/ 2),
          ]),
          contentLength: bytes.length,
        );
      }
    }
    throw StateError('unexpected url $url');
  }
}

class _RecordingInstaller implements IUpdateInstaller {
  _RecordingInstaller(this.directory);

  final Directory directory;
  File? installedFile;
  String? installedSha;
  UpdateInstallMode mode = UpdateInstallMode.installed;
  bool installCalled = false;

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
    installedFile = file;
    installedSha = expectedSha256;
    return true;
  }

  @override
  Future<bool> openReleasePage(Uri url) async => true;

  @override
  Future<bool> openDownloadFolder() async => true;

  @override
  Future<PendingInstall?> takePendingInstall() async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  final payload = utf8.encode('signed apk payload');
  final digest = sha256.convert(payload).toString();
  final originUrl = Uri.parse(
    'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/pacta.apk',
  );

  ReleaseAsset asset({String? sha}) => ReleaseAsset(
    platform: 'android-arm64',
    url: originUrl.toString(),
    sha256: sha ?? digest,
  );

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pacta-update-dl-');
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('直连下载、校验通过、落盘到下载目录', () async {
    final fetcher = _MapFetcher(<String, (int, List<int>)>{
      'https://github.com/': (200, payload),
    });
    final installer = _RecordingInstaller(tempDir);
    final service = UpdateDownloadService(
      fetcher: fetcher,
      installer: installer,
    );
    final progress = <int>[];

    final outcome = await service.download(
      asset(),
      primary: UpdateMirror.direct,
      onProgress: (received, total) => progress.add(received),
    );

    expect(outcome.success, isTrue);
    expect(outcome.file, isNotNull);
    expect(await outcome.file!.readAsBytes(), payload);
    expect(outcome.file!.path, contains(kUpdateDownloadFolder));
    expect(outcome.sha256, digest);
    expect(progress.last, payload.length);
    expect(outcome.attempts, 1);
  });

  test('摘要不匹配的字节被丢弃，换下一个源；全部失败时报错', () async {
    final tampered = utf8.encode('tampered bytes');
    final fetcher = _MapFetcher(<String, (int, List<int>)>{
      'https://github.com/': (200, tampered),
      UpdateMirror.builtin[0].prefix: (200, tampered),
    });
    final service = UpdateDownloadService(
      fetcher: fetcher,
      installer: _RecordingInstaller(tempDir),
    );

    final outcome = await service.download(
      asset(),
      primary: UpdateMirror.direct,
      fallbacks: <UpdateMirror>[UpdateMirror.builtin[0]],
    );

    expect(outcome.success, isFalse);
    expect(outcome.file, isNull);
    expect(outcome.error, contains('校验'));
    expect(outcome.attempts, 2);
    // 临时文件与目标文件都不留：损坏的安装包绝不落盘。
    final folder = Directory(
      '${tempDir.path}${Platform.pathSeparator}$kUpdateDownloadFolder',
    );
    if (await folder.exists()) {
      expect(await folder.list().isEmpty, isTrue);
    }
  });

  test('直连失败后镜像提供正确字节则成功', () async {
    final fetcher = _MapFetcher(<String, (int, List<int>)>{
      'https://github.com/': (502, const <int>[]),
      UpdateMirror.builtin[1].prefix: (200, payload),
    });
    final service = UpdateDownloadService(
      fetcher: fetcher,
      installer: _RecordingInstaller(tempDir),
    );
    final outcome = await service.download(
      asset(),
      primary: UpdateMirror.direct,
      fallbacks: <UpdateMirror>[
        UpdateMirror.builtin[0],
        UpdateMirror.builtin[1],
      ],
    );
    expect(outcome.success, isTrue);
    expect(outcome.attempts, 3);
    expect(await outcome.file!.readAsBytes(), payload);
  });

  test('缺失摘要时拒绝下载结果（不落盘可用文件）', () async {
    final fetcher = _MapFetcher(<String, (int, List<int>)>{
      'https://github.com/': (200, payload),
    });
    final service = UpdateDownloadService(
      fetcher: fetcher,
      installer: _RecordingInstaller(tempDir),
    );
    final outcome = await service.download(
      asset(sha: ''),
      primary: UpdateMirror.direct,
    );
    expect(outcome.success, isFalse);
  });

  test('取消后中止并清理临时文件', () async {
    final fetcher = _MapFetcher(<String, (int, List<int>)>{
      'https://github.com/': (200, payload),
    });
    final service = UpdateDownloadService(
      fetcher: fetcher,
      installer: _RecordingInstaller(tempDir),
    );
    final outcome = await service.download(
      asset(),
      primary: UpdateMirror.direct,
      isCancelled: () => true,
    );
    expect(outcome.success, isFalse);
    expect(fetcher.requested, isEmpty);
  });

  test('安装前再次校验；文件被替换时拒绝交给安装器', () async {
    final fetcher = _MapFetcher(<String, (int, List<int>)>{
      'https://github.com/': (200, payload),
    });
    final installer = _RecordingInstaller(tempDir);
    final service = UpdateDownloadService(
      fetcher: fetcher,
      installer: installer,
    );
    final outcome = await service.download(
      asset(),
      primary: UpdateMirror.direct,
    );
    expect(outcome.success, isTrue);

    // 模拟下载后被篡改。
    await outcome.file!.writeAsBytes(utf8.encode('swapped'));
    expect(await service.install(outcome), isFalse);
    expect(installer.installCalled, isFalse);

    // 恢复正确字节后可以安装。
    await outcome.file!.writeAsBytes(payload);
    expect(await service.install(outcome), isTrue);
    expect(installer.installCalled, isTrue);
    expect(installer.installedSha, digest);
  });
}
