import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'update_installer.dart';

/// Android 侧的安装交接与下载通知，走 MainActivity 里的原生通道。
///
/// 原生侧负责三件 Dart 做不到的事：把私有缓存里的 APK 通过 FileProvider
/// 暴露给系统安装器、检查「安装未知应用」权限、以及发独立低打扰的进度通知
/// 并在校验完成后换成可点击安装的高优先级通知。任何一步被系统拒绝都返回
/// false，调用方据此回退到 Release 页面，而不是假装已经开始安装。
class AndroidUpdateInstaller implements IUpdateInstaller {
  AndroidUpdateInstaller({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.pacta/update_installer';

  final MethodChannel _channel;

  @override
  Future<Directory> downloadsDirectory() => getTemporaryDirectory();

  @override
  Future<UpdateInstallMode> detectInstallMode() async {
    // Android 只有安装版一种形态：永远可以走系统安装器。
    return UpdateInstallMode.installed;
  }

  @override
  Future<bool> installVerified({
    required File file,
    required String expectedSha256,
  }) async {
    try {
      final reply = await _channel.invokeMapMethod<Object?, Object?>(
        'startInstall',
        <String, Object?>{'path': file.path, 'sha256': expectedSha256},
      );
      return reply?['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openReleasePage(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openDownloadFolder() async => false;

  /// 点击完成通知后待安装的包（含摘要）；由原生侧一次性交付。
  @override
  Future<PendingInstall?> takePendingInstall() async {
    try {
      final reply = await _channel.invokeMapMethod<Object?, Object?>(
        'takePendingInstall',
      );
      final path = reply?['path'] as String?;
      final sha = reply?['sha256'] as String?;
      if (path == null || path.isEmpty || sha == null || sha.isEmpty) {
        return null;
      }
      return PendingInstall(path: path, sha256: sha);
    } catch (_) {
      return null;
    }
  }
}

/// Android 下载进度/完成通知。
class AndroidUpdateNotifier implements IUpdateNotifier {
  AndroidUpdateNotifier({MethodChannel? channel})
    : _channel =
          channel ?? const MethodChannel(AndroidUpdateInstaller.channelName);

  final MethodChannel _channel;

  @override
  Future<void> showProgress({
    required String title,
    required String body,
    double? fraction,
    required String payload,
  }) async {
    try {
      await _channel.invokeMethod<void>('notifyProgress', <String, Object?>{
        'title': title,
        'body': body,
        'progress': fraction == null ? null : (fraction * 100).round(),
      });
    } catch (_) {
      // 无通知权限或渠道不可用时静默降级为应用内进度。
    }
  }

  @override
  Future<void> showReadyToInstall({
    required String title,
    required String body,
    required String payload,
    String? installPath,
    String? sha256,
  }) async {
    // 原生侧在收到完成通知时会记下待安装路径与摘要；点击通知即回到本应用。
    try {
      await _channel.invokeMethod<void>('notifyReady', <String, Object?>{
        'title': title,
        'body': body,
        'path': ?installPath,
        'sha256': ?sha256,
      });
    } catch (_) {
      // 同上：通知是加分项，不能影响已完成的下载。
    }
  }

  @override
  Future<void> showFailure({
    required String title,
    required String body,
  }) async {
    try {
      await _channel.invokeMethod<void>('notifyProgress', <String, Object?>{
        'title': title,
        'body': body,
        'progress': null,
      });
    } catch (_) {
      // 失败提示留在应用内即可。
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _channel.invokeMethod<void>('clearUpdateNotification');
    } catch (_) {
      // 清不掉就等用户手动划掉，不影响任何业务。
    }
  }
}
