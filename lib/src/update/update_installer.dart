import 'dart:io';

/// 当前运行形态：安装版、便携版或未知。
///
/// 便携版（解压 `.zip` 直接运行）没有安装目录记录，静默覆盖会装出第二份
/// 程序；更新器据此改走「打开下载目录 / Release 页面」的安全回退。
enum UpdateInstallMode { installed, portable, unknown }

/// 系统性通知出口：进度、完成、失败。失败时静默——更新是加分项，通知不可用
/// 不能影响下载本身。
abstract interface class IUpdateNotifier {
  /// 下载进度；[fraction] 为 null 表示大小未知（不确定进度）。
  Future<void> showProgress({
    required String title,
    required String body,
    double? fraction,
    required String payload,
  });

  /// 下载完成、校验通过：升级为「点击安装」通知。
  Future<void> showReadyToInstall({
    required String title,
    required String body,
    required String payload,
    String? installPath,
    String? sha256,
  });

  /// 下载或校验失败：只做低噪提示，不弹错误中心。
  Future<void> showFailure({required String title, required String body});

  /// 清掉进度/完成通知（用户完成安装或放弃时）。
  Future<void> clear();
}

/// 一个不做任何事的通知出口，供无通知能力的宿主使用。
class NoopUpdateNotifier implements IUpdateNotifier {
  const NoopUpdateNotifier();

  @override
  Future<void> showProgress({
    required String title,
    required String body,
    double? fraction,
    required String payload,
  }) async {}

  @override
  Future<void> showReadyToInstall({
    required String title,
    required String body,
    required String payload,
    String? installPath,
    String? sha256,
  }) async {}

  @override
  Future<void> showFailure({
    required String title,
    required String body,
  }) async {}

  @override
  Future<void> clear() async {}
}

/// 平台安装交接：把已校验的安装包交给系统安装器。
abstract interface class IUpdateInstaller {
  /// 下载目录：便携运行时用于「打开下载文件夹」回退。
  Future<Directory> downloadsDirectory();

  /// 本机运行形态。
  Future<UpdateInstallMode> detectInstallMode();

  /// 立即安装已校验的安装包；返回是否成功唤起安装器。
  ///
  /// Android 唤起系统安装器；Windows 静默覆盖并重启新版本。便携 Windows
  /// 运行应返回 false，让上层改走打开下载目录/Release 页面。
  Future<bool> installVerified({
    required File file,
    required String expectedSha256,
  });

  /// 打开 GitHub Release 页面（浏览器回退）。
  Future<bool> openReleasePage(Uri url);

  /// 打开已下载安装包所在的文件夹（便携版运行的安全回退）。
  Future<bool> openDownloadFolder();

  /// 点击完成通知后待安装的包（含摘要）；没有时返回 null。
  Future<PendingInstall?> takePendingInstall();
}

/// 通知点击带回的待安装信息。
class PendingInstall {
  const PendingInstall({required this.path, required this.sha256});

  final String path;
  final String sha256;
}

/// 默认安装器：只读文件系统能找到的部分，其余动作一律「不支持」。
///
/// 桌面测试与无安装能力的宿主用它：流程仍走真实状态机，只是不会真的安装。
class UnsupportedUpdateInstaller implements IUpdateInstaller {
  const UnsupportedUpdateInstaller({this.directoryProvider});

  /// 测试或宿主注入的临时目录读取器。
  final Future<Directory> Function()? directoryProvider;

  @override
  Future<Directory> downloadsDirectory() async {
    final provider = directoryProvider;
    if (provider != null) return provider();
    return Directory.systemTemp;
  }

  @override
  Future<UpdateInstallMode> detectInstallMode() async =>
      UpdateInstallMode.unknown;

  @override
  Future<bool> installVerified({
    required File file,
    required String expectedSha256,
  }) async => false;

  @override
  Future<bool> openReleasePage(Uri url) async => false;

  @override
  Future<bool> openDownloadFolder() async => false;

  @override
  Future<PendingInstall?> takePendingInstall() async => null;
}

/// 下载目录名：放在系统下载目录下，用户能在文件管理器里找到安装包。
const String kUpdateDownloadFolder = 'Pacta 更新';

/// 安装包落盘后的建议文件名。
String updateFileName(String platform) {
  switch (platform) {
    case 'android-arm64':
      return 'Pacta-android-arm64.apk';
    case 'windows-x64-setup':
      return 'Pacta-windows-x64-setup.exe';
    default:
      final sanitized = platform.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
      return 'Pacta-$sanitized';
  }
}
