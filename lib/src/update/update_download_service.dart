import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'release_manifest.dart';
import 'update_installer.dart';
import 'update_integrity.dart';
import 'update_mirror.dart';

/// 一个已经打开、可以边读边写的下载响应。
class ActiveDownload {
  const ActiveDownload({
    required this.statusCode,
    required this.bytes,
    this.contentLength,
  });

  final int statusCode;
  final Stream<List<int>> bytes;
  final int? contentLength;
}

/// 下载字节的来源边界：生产走 `package:http` 的流式响应，测试注入内存流。
abstract interface class IUpdateAssetFetcher {
  Future<ActiveDownload?> open(Uri url, {Map<String, String>? headers});
}

/// 真实网络下载：`http.Client.send` 返回的流直接落到磁盘。
class HttpUpdateAssetFetcher implements IUpdateAssetFetcher {
  HttpUpdateAssetFetcher({
    http.Client? client,
    this.timeout = const Duration(seconds: 60),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  @override
  Future<ActiveDownload?> open(Uri url, {Map<String, String>? headers}) async {
    try {
      final request = http.Request('GET', url);
      if (headers != null) request.headers.addAll(headers);
      final response = await _client.send(request).timeout(timeout);
      return ActiveDownload(
        statusCode: response.statusCode,
        bytes: response.stream,
        contentLength: response.contentLength,
      );
    } catch (_) {
      return null;
    }
  }

  void close() => _client.close();
}

/// 一次下载的结果。
class UpdateDownloadOutcome {
  const UpdateDownloadOutcome._({
    required this.success,
    this.file,
    this.sha256,
    this.error,
    this.attempts = 0,
  });

  factory UpdateDownloadOutcome.ready({
    required File file,
    required String sha256,
    required int attempts,
  }) => UpdateDownloadOutcome._(
    success: true,
    file: file,
    sha256: sha256,
    attempts: attempts,
  );

  factory UpdateDownloadOutcome.failed(String error, {int attempts = 0}) =>
      UpdateDownloadOutcome._(success: false, error: error, attempts: attempts);

  final bool success;
  final File? file;
  final String? sha256;

  /// 面向用户的一句话失败原因；成功时为 null。
  final String? error;

  /// 实际尝试过的下载源数量。
  final int attempts;
}

/// 下载、强制校验、落盘。
///
/// 直连与每个镜像拿到的是同一个原始地址、同一个摘要：直连失败就换镜像，
/// 镜像返回的内容摘要不匹配同样丢弃并换下一个源。所有源都失败才报错，
/// 且在任何情况下都不会把未通过校验的文件交给安装器。
class UpdateDownloadService {
  UpdateDownloadService({
    required this._fetcher,
    required this._installer,
    this.verifier = const UpdateIntegrityVerifier(),
  });

  final IUpdateAssetFetcher _fetcher;
  final IUpdateInstaller _installer;
  final UpdateIntegrityVerifier verifier;

  /// 下载 [asset] 并校验。
  ///
  /// [onProgress] 报告已写字节与总字节（总字节未知时为 null）。
  /// [isCancelled] 返回 true 时中止，调用方据此把界面恢复为未下载。
  Future<UpdateDownloadOutcome> download(
    ReleaseAsset asset, {
    required UpdateMirror primary,
    List<UpdateMirror> fallbacks = const <UpdateMirror>[],
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final origin = Uri.tryParse(asset.url);
    if (origin == null || !origin.hasScheme) {
      return UpdateDownloadOutcome.failed('下载地址无效，请前往 Release 页面手动下载。');
    }
    final directory = await _prepareDirectory();
    final fileName = updateFileName(asset.platform);
    final part = File(
      '${directory.path}${Platform.pathSeparator}$fileName.part',
    );
    final target = File('${directory.path}${Platform.pathSeparator}$fileName');

    final sources = <UpdateMirror>{
      primary,
      ...fallbacks,
    }.toList(growable: false);
    var attempts = 0;
    IntegrityCheck? lastIntegrityFailure;
    for (final mirror in sources) {
      if (isCancelled?.call() == true) {
        await _deleteQuietly(part);
        return UpdateDownloadOutcome.failed('已取消下载。', attempts: attempts);
      }
      attempts++;
      final url = mirror.resolve(origin);
      ActiveDownload? opened;
      try {
        opened = await _fetcher.open(url);
      } catch (_) {
        // 镜像抛错与镜像拒绝连接等价：换下一个源。
        continue;
      }
      if (opened == null || opened.statusCode != 200) {
        continue;
      }
      final sink = part.openWrite();
      var received = 0;
      try {
        await for (final chunk in opened.bytes) {
          if (isCancelled?.call() == true) {
            await sink.close();
            await _deleteQuietly(part);
            return UpdateDownloadOutcome.failed('已取消下载。', attempts: attempts);
          }
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call(received, opened.contentLength);
        }
        await sink.flush();
      } catch (_) {
        await sink.close();
        await _deleteQuietly(part);
        continue;
      }
      await sink.close();

      final integrity = await verifier.verifyStream(
        part.openRead(),
        asset.sha256,
      );
      if (integrity.isAcceptable) {
        if (await target.exists()) {
          await _deleteQuietly(target);
        }
        await part.rename(target.path);
        return UpdateDownloadOutcome.ready(
          file: target,
          sha256: integrity.actual!,
          attempts: attempts,
        );
      }
      lastIntegrityFailure = integrity;
      await _deleteQuietly(part);
    }

    if (lastIntegrityFailure != null) {
      return UpdateDownloadOutcome.failed(
        '安装包校验未通过，已丢弃这份文件。请换一个下载源重试，或前往 Release 页面手动下载。',
        attempts: attempts,
      );
    }
    return UpdateDownloadOutcome.failed(
      '下载失败，请检查网络后重试，或前往 Release 页面手动下载。',
      attempts: attempts,
    );
  }

  /// 把已校验的文件交给安装器；返回是否成功唤起安装。
  Future<bool> install(UpdateDownloadOutcome outcome) async {
    final file = outcome.file;
    final sha = outcome.sha256;
    if (file == null || sha == null || !await file.exists()) return false;
    // 落盘后再次校验：防止磁盘损坏或并发替换绕过下载阶段的检查。
    final recheck = await verifier.verifyStream(file.openRead(), sha);
    if (!recheck.isAcceptable) return false;
    return _installer.installVerified(file: file, expectedSha256: sha);
  }

  Future<Directory> _prepareDirectory() async {
    final base = await _installer.downloadsDirectory();
    final folder = Directory(
      '${base.path}${Platform.pathSeparator}$kUpdateDownloadFolder',
    );
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    return folder;
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // 残留的临时文件下次会被覆盖，清理失败不影响结果。
    }
  }
}
