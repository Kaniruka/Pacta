import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/android_update_installer.dart';
import 'package:pacta/src/update/update_installer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(AndroidUpdateInstaller.channelName);
  TestDefaultBinaryMessenger messenger() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger().setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'startInstall':
          return <String, Object?>{'ok': true};
        case 'takePendingInstall':
          return <String, Object?>{
            'path': '/data/user/0/com.rukani.pacta/cache/Pacta 更新/a.apk',
            'sha256': 'abc',
          };
        default:
          return null;
      }
    });
  });

  tearDown(() {
    messenger().setMockMethodCallHandler(channel, null);
  });

  test('安装交接把路径与摘要交给原生并采用原生判定', () async {
    final installer = AndroidUpdateInstaller();
    final installed = await installer.installVerified(
      file: File('/tmp/a.apk'),
      expectedSha256: 'abc',
    );
    expect(installed, isTrue);
    expect(calls.single.method, 'startInstall');
    final args = calls.single.arguments as Map<Object?, Object?>;
    expect(args['path'], '/tmp/a.apk');
    expect(args['sha256'], 'abc');
  });

  test('原生拒绝（无安装权限/无安装器）时返回 false，供上层回退', () async {
    messenger().setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'startInstall') {
        return <String, Object?>{'ok': false, 'reason': 'permission'};
      }
      return null;
    });
    final installer = AndroidUpdateInstaller();
    expect(
      await installer.installVerified(
        file: File('/tmp/a.apk'),
        expectedSha256: 'abc',
      ),
      isFalse,
    );
  });

  test('完成通知点击带回待安装包；缺失字段视为没有', () async {
    final installer = AndroidUpdateInstaller();
    final pending = await installer.takePendingInstall();
    expect(pending, isNotNull);
    expect(pending!.sha256, 'abc');
    expect(calls.single.method, 'takePendingInstall');

    messenger().setMockMethodCallHandler(channel, (call) async {
      return <String, Object?>{'path': '/tmp/a.apk'};
    });
    expect(await installer.takePendingInstall(), isNull);
  });

  test('进度通知只走低打扰方法，并在完成时切换为可安装通知', () async {
    final notifier = AndroidUpdateNotifier();
    await notifier.showProgress(
      title: '正在下载',
      body: '20%',
      fraction: 0.2,
      payload: 'update-ready',
    );
    await notifier.showReadyToInstall(
      title: '下载完成',
      body: '点击安装',
      payload: 'update-ready',
      installPath: '/tmp/a.apk',
      sha256: 'abc',
    );
    await notifier.clear();

    expect(calls.map((c) => c.method), [
      'notifyProgress',
      'notifyReady',
      'clearUpdateNotification',
    ]);
    final progress = calls.first.arguments as Map<Object?, Object?>;
    expect(progress['progress'], 20);
    final ready = calls[1].arguments as Map<Object?, Object?>;
    expect(ready['path'], '/tmp/a.apk');
    expect(ready['sha256'], 'abc');
  });

  test('通道缺失时静默降级，不抛异常', () async {
    messenger().setMockMethodCallHandler(channel, null);
    final installer = AndroidUpdateInstaller();
    expect(
      await installer.installVerified(
        file: File('/tmp/a.apk'),
        expectedSha256: 'abc',
      ),
      isFalse,
    );
    expect(await installer.takePendingInstall(), isNull);
    final notifier = AndroidUpdateNotifier();
    await notifier.showProgress(
      title: 't',
      body: 'b',
      fraction: null,
      payload: 'p',
    );
    await notifier.showReadyToInstall(title: 't', body: 'b', payload: 'p');
  });

  test('Android 运行形态固定为安装版且没有下载文件夹回退', () async {
    final installer = AndroidUpdateInstaller();
    expect(await installer.detectInstallMode(), UpdateInstallMode.installed);
    expect(await installer.openDownloadFolder(), isFalse);
  });
}
