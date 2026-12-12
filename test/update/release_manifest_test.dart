import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/app_version.dart';
import 'package:pacta/src/update/release_manifest.dart';

String _sha(int seed) => List<String>.generate(
  64,
  (i) => ((seed + i) % 16).toRadixString(16),
).join();

void main() {
  test('解析完整的 manifest.json', () {
    final manifest = ReleaseManifest.fromJson(<String, dynamic>{
      'version': '0.7.0',
      'min_required_version': '0.7.0',
      'snapshot_schema_version': 7,
      'update_reason': '云端数据格式升级，请更新后继续同步。',
      'changelog': '新增随手记。',
      'assets': <Object?>[
        {
          'platform': 'android-arm64',
          'url': 'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/app-arm64.apk',
          'sha256': _sha(3),
          'size': 42000000,
          'name': 'pacta-android-arm64.apk',
        },
        {
          'platform': 'windows-x64-setup',
          'url': 'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/Pacta-windows-x64-setup.exe',
          'sha256': _sha(7).toUpperCase(),
        },
      ],
    });

    expect(manifest, isNotNull);
    expect(manifest!.version, const AppVersion(0, 7, 0));
    expect(manifest.minRequiredVersion, const AppVersion(0, 7, 0));
    expect(manifest.snapshotSchemaVersion, 7);
    expect(manifest.updateReason, contains('云端'));
    expect(manifest.changelog, '新增随手记。');
    expect(manifest.assets, hasLength(2));

    final android = manifest.assetFor('android-arm64');
    expect(android, isNotNull);
    expect(android!.hasValidSha256, isTrue);
    expect(android.sizeBytes, 42000000);
    expect(android.fileName, 'pacta-android-arm64.apk');

    // 大写摘要规范化为小写，避免与本地小写摘要比较时误判。
    final windows = manifest.assetFor('windows-x64-setup');
    expect(windows!.sha256, _sha(7));
    expect(manifest.assetFor('linux-x64'), isNull);
  });

  test('缺少摘要或摘要非法的产物被丢弃', () {
    final manifest = ReleaseManifest.fromJson(<String, dynamic>{
      'version': '0.7.0',
      'assets': <Object?>[
        {'platform': 'android-arm64', 'url': 'https://x/apk'},
        {
          'platform': 'windows-x64-setup',
          'url': 'https://x/exe',
          'sha256': 'abc',
        },
        {
          'platform': 'windows-x64-setup',
          'url': 'https://x/exe',
          'sha256': _sha(1),
        },
      ],
    });
    expect(manifest, isNotNull);
    expect(manifest!.assets, hasLength(1));
    expect(manifest.assetFor('windows-x64-setup')!.sha256, _sha(1));
  });

  test('缺省字段可工作：无最低版本、无协议号、风格宽松的键名', () {
    final manifest = ReleaseManifest.fromJson(<String, dynamic>{
      'version': 'v1.2.0+4',
      'minRequiredVersion': '1.2.0',
      'snapshotSchemaVersion': '7',
      'assets': const <Object?>[],
    });
    expect(manifest, isNotNull);
    expect(manifest!.version.full, '1.2.0+4');
    expect(manifest.minRequiredVersion, const AppVersion(1, 2, 0));
    expect(manifest.snapshotSchemaVersion, 7);
    expect(manifest.updateReason, isNull);
  });

  test('结构性错误返回 null', () {
    expect(ReleaseManifest.fromJson(<String, dynamic>{}), isNull);
    expect(
      ReleaseManifest.fromJson(<String, dynamic>{'version': 'garbage'}),
      isNull,
    );
    expect(
      ReleaseManifest.fromJson(<String, dynamic>{'version': '0.0.0'}),
      isNull,
    );
  });
}
