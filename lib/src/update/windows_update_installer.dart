import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'update_installer.dart';

/// Windows 侧的安装交接。
///
/// 安装版（Inno Setup 注册过卸载项）走静默覆盖：`/VERYSILENT
/// /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS`，安装脚本负责在静默
/// 模式下自动重启新版本。探测不到安装记录（便携 `.zip` 运行）时拒绝静默
/// 安装，让上层改走「打开下载文件夹 / Release 页面」，避免装出第二份目录。
class WindowsUpdateInstaller implements IUpdateInstaller {
  WindowsUpdateInstaller({
    this._downloadsDirectory,
    this._registryProbe,
    this._processRunner,
    this._currentExecutable,
    this._launcher,
  });

  static const String uninstallKeySuffix =
      r'{8D9A2E47-6C3D-4F18-9E3A-7F12C6A5B401}_is1';
  static const List<String> silentArgs = <String>[
    '/VERYSILENT',
    '/SUPPRESSMSGBOXES',
    '/NORESTART',
    '/CLOSEAPPLICATIONS',
  ];

  final Future<Directory> Function()? _downloadsDirectory;
  final Future<bool> Function()? _registryProbe;
  final Future<ProcessResult> Function(
    String executable,
    List<String> arguments,
  )?
  _processRunner;
  final String Function()? _currentExecutable;
  final Future<bool> Function(String executable, List<String> arguments)?
  _launcher;

  @override
  Future<Directory> downloadsDirectory() async {
    final provided = _downloadsDirectory;
    if (provided != null) return provided();
    final downloads = await getDownloadsDirectory();
    return downloads ?? getApplicationSupportDirectory();
  }

  @override
  Future<UpdateInstallMode> detectInstallMode() async {
    final probe = _registryProbe;
    if (probe != null) {
      try {
        return await probe()
            ? UpdateInstallMode.installed
            : UpdateInstallMode.portable;
      } catch (_) {
        return UpdateInstallMode.unknown;
      }
    }
    // 在卸载注册表里找 Inno Setup 写入的 InstallLocation（当前用户或全机），
    // 并核对当前正在运行的程序确实落在该安装目录内，避免便携版误覆盖安装版。
    final runProcess = _processRunner ?? Process.run;
    final executablePath =
        (_currentExecutable ?? () => Platform.resolvedExecutable)();
    for (final root in const <String>['HKCU', 'HKLM']) {
      try {
        final result = await runProcess('reg', <String>[
          'query',
          '$root\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\$uninstallKeySuffix',
          '/v',
          'InstallLocation',
        ]);
        if (result.exitCode != 0) continue;
        final installDir = parseInstallLocation(result.stdout.toString());
        if (installDir != null &&
            matchesInstallLocation(installDir, executablePath)) {
          return UpdateInstallMode.installed;
        }
      } catch (_) {
        return UpdateInstallMode.unknown;
      }
    }
    return UpdateInstallMode.portable;
  }

  /// 从 `reg query .../v InstallLocation` 输出提取安装目录。
  static String? parseInstallLocation(String stdoutText) {
    final match = RegExp(
      r'^\s*InstallLocation\s+REG_\w+\s+(.+?)\s*$',
      multiLine: true,
      caseSensitive: false,
    ).firstMatch(stdoutText);
    final value = match?.group(1)?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  /// 判断当前可执行文件是否位于 [installDir] 目录树下。
  static bool matchesInstallLocation(String installDir, String executablePath) {
    String normalizeDir(String raw) {
      var normalized = raw.trim().replaceAll('/', '\\');
      while (normalized.length > 3 && normalized.endsWith('\\')) {
        normalized = normalized.substring(0, normalized.length - 1);
      }
      return normalized.toLowerCase();
    }

    final dirLower = normalizeDir(installDir);
    final exeLower = executablePath.trim().replaceAll('/', '\\').toLowerCase();
    if (dirLower.isEmpty || exeLower.isEmpty) return false;
    final prefix = dirLower.endsWith('\\') ? dirLower : '$dirLower\\';
    return exeLower.startsWith(prefix);
  }

  @override
  Future<bool> installVerified({
    required File file,
    required String expectedSha256,
  }) async {
    final mode = await detectInstallMode();
    if (mode != UpdateInstallMode.installed) return false;
    if (!await file.exists()) return false;
    try {
      final launched = await _launch(file.path, silentArgs);
      return launched;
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
  Future<bool> openDownloadFolder() async {
    try {
      final folder = await _downloadFolder();
      if (!await folder.exists()) return false;
      return await _launch('explorer.exe', <String>[folder.path]);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<PendingInstall?> takePendingInstall() async => null;

  Future<Directory> _downloadFolder() async {
    final base = await downloadsDirectory();
    return Directory(
      '${base.path}${Platform.pathSeparator}$kUpdateDownloadFolder',
    );
  }

  Future<bool> _launch(String executable, List<String> arguments) async {
    final launcher = _launcher;
    if (launcher != null) return launcher(executable, arguments);
    final process = await Process.start(
      executable,
      arguments,
      mode: ProcessStartMode.detached,
    );
    return process.pid > 0;
  }
}

/// Windows 下载进度/完成通知：复用现有托盘通知桥，低噪更新正文。
///
/// 完成通知携带 `update-ready` 负载；点击托盘气泡会把用户带回应用，那里
/// 保留「安装并重启」按钮。Windows 完成通知的点击直接触发静默安装属于
/// 原生桥增强项，列在设备验收清单里。
class WindowsUpdateNotifier implements IUpdateNotifier {
  WindowsUpdateNotifier({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.pacta/windows_notifications';

  final MethodChannel _channel;
  int _lastPercentBucket = -1;

  @override
  Future<void> showProgress({
    required String title,
    required String body,
    double? fraction,
    required String payload,
  }) async {
    if (fraction != null) {
      // 托盘气泡不适合逐秒刷新：只在跨过 25% 档位时更新一次。
      final bucket = (fraction * 4).floor();
      if (bucket == _lastPercentBucket) return;
      _lastPercentBucket = bucket;
    } else {
      _lastPercentBucket = -1;
    }
    await _show(title: title, body: body, payload: payload);
  }

  @override
  Future<void> showReadyToInstall({
    required String title,
    required String body,
    required String payload,
    String? installPath,
    String? sha256,
  }) async {
    _lastPercentBucket = -1;
    // 完成提示走系统 Toast：点击由 Windows App SDK 激活回应用，外壳据此
    // 直接安装已校验的包。进度仍走托盘气泡，避免每条通知都抢焦点。
    try {
      await _channel.invokeMethod<void>('schedule', <String, Object?>{
        'id': 2301,
        'title': title,
        'body': body,
        'dueUnixMs': DateTime.now()
            .add(const Duration(seconds: 1))
            .toUtc()
            .millisecondsSinceEpoch,
        'payload': payload,
      });
      return;
    } catch (_) {
      // 系统 Toast 注册不可用时退回托盘气泡：应用内「立即安装」仍可用。
    }
    await _show(title: title, body: body, payload: payload);
  }

  @override
  Future<void> showFailure({
    required String title,
    required String body,
  }) async {
    _lastPercentBucket = -1;
    await _show(title: title, body: body, payload: '');
  }

  @override
  Future<void> clear() async {
    _lastPercentBucket = -1;
  }

  Future<void> _show({
    required String title,
    required String body,
    required String payload,
  }) async {
    try {
      await _channel.invokeMethod<void>('showNotification', <String, Object?>{
        'title': title,
        'body': body,
        'payload': payload.isEmpty ? null : payload,
      });
    } catch (_) {
      // 托盘不可用时静默：应用内仍有完整进度与安装入口。
    }
  }
}
