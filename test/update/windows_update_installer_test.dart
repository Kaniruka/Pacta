import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/update_installer.dart';
import 'package:pacta/src/update/windows_update_installer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File setupFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pacta-win-update-');
    setupFile = File('${tempDir.path}${Platform.pathSeparator}setup.exe');
    await setupFile.writeAsBytes([1, 2, 3]);
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('安装版用静默参数启动安装包', () async {
    final launched = <(String, List<String>)>[];
    final installer = WindowsUpdateInstaller(
      registryProbe: () async => true,
      downloadsDirectory: () async => tempDir,
      launcher: (executable, args) async {
        launched.add((executable, args));
        return true;
      },
    );
    expect(await installer.detectInstallMode(), UpdateInstallMode.installed);
    expect(
      await installer.installVerified(file: setupFile, expectedSha256: 'abc'),
      isTrue,
    );
    expect(launched.single.$1, setupFile.path);
    expect(launched.single.$2, contains('/VERYSILENT'));
    expect(launched.single.$2, contains('/CLOSEAPPLICATIONS'));
    expect(launched.single.$2, contains('/NORESTART'));
  });

  test('便携运行拒绝静默安装，避免装出第二份目录', () async {
    final installer = WindowsUpdateInstaller(
      registryProbe: () async => false,
      downloadsDirectory: () async => tempDir,
      launcher: (_, _) async => true,
    );
    expect(await installer.detectInstallMode(), UpdateInstallMode.portable);
    expect(
      await installer.installVerified(file: setupFile, expectedSha256: 'abc'),
      isFalse,
    );
  });

  test('注册表探测异常时归为未知，同样不静默安装', () async {
    final installer = WindowsUpdateInstaller(
      registryProbe: () async => throw StateError('registry'),
      downloadsDirectory: () async => tempDir,
      launcher: (_, _) async => true,
    );
    expect(await installer.detectInstallMode(), UpdateInstallMode.unknown);
    expect(
      await installer.installVerified(file: setupFile, expectedSha256: 'abc'),
      isFalse,
    );
  });

  test('真实 reg query 路径不含双反斜杠，且按 InstallLocation 区分安装版与便携版', () async {
    final queriedKeys = <String>[];
    Future<ProcessResult> fakeReg(String exe, List<String> args) async {
      expect(exe, 'reg');
      queriedKeys.add(args[1]);
      return ProcessResult(
        0,
        0,
        'HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\{8D9A2E47-6C3D-4F18-9E3A-7F12C6A5B401}_is1\r\n'
            '    InstallLocation    REG_SZ    C:\\Program Files\\Pacta\\\r\n',
        '',
      );
    }

    final installed = WindowsUpdateInstaller(
      processRunner: fakeReg,
      currentExecutable: () => r'C:\Program Files\Pacta\pacta.exe',
      downloadsDirectory: () async => tempDir,
      launcher: (_, _) async => true,
    );
    expect(await installed.detectInstallMode(), UpdateInstallMode.installed);
    expect(queriedKeys.single, isNot(contains(r'\\')));
    expect(
      queriedKeys.single,
      r'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\{8D9A2E47-6C3D-4F18-9E3A-7F12C6A5B401}_is1',
    );

    final portableElsewhere = WindowsUpdateInstaller(
      processRunner: fakeReg,
      currentExecutable: () => r'D:\Portable\Pacta\pacta.exe',
      downloadsDirectory: () async => tempDir,
      launcher: (_, _) async => true,
    );
    expect(
      await portableElsewhere.detectInstallMode(),
      UpdateInstallMode.portable,
    );
  });

  test('打开下载文件夹用资源管理器打开更新目录', () async {
    final launched = <(String, List<String>)>[];
    final installer = WindowsUpdateInstaller(
      downloadsDirectory: () async => tempDir,
      launcher: (executable, args) async {
        launched.add((executable, args));
        return true;
      },
    );
    final folder = Directory(
      '${tempDir.path}${Platform.pathSeparator}$kUpdateDownloadFolder',
    );
    await folder.create();
    expect(await installer.openDownloadFolder(), isTrue);
    expect(launched.single.$1, 'explorer.exe');
    expect(launched.single.$2.single, folder.path);
    expect(await installer.takePendingInstall(), isNull);
  });

  test('通知按档位节流并携带 update-ready 负载', () async {
    const channel = MethodChannel('com.pacta/windows_notifications');
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final notifier = WindowsUpdateNotifier();
    for (final fraction in <double>[0.01, 0.2, 0.3, 0.8]) {
      await notifier.showProgress(
        title: '正在下载',
        body: '进度',
        fraction: fraction,
        payload: 'update-ready',
      );
    }
    await notifier.showReadyToInstall(
      title: '下载完成',
      body: '回到 Pacta 安装',
      payload: 'update-ready',
    );
    // 0.01/0.2 同属 0–25% 档，0.3/0.8 各跨一档；完成走系统 Toast。
    expect(calls.length, 4);
    expect(calls.last.method, 'schedule');
    final ready = calls.last.arguments as Map<Object?, Object?>;
    expect(ready['payload'], 'update-ready');
  });
}
