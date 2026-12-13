import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/app_version.dart';
import 'package:pacta/src/update/release_catalog.dart';

Map<String, Object?> _release({
  required String tag,
  bool draft = false,
  bool prerelease = true,
  List<Map<String, Object?>> assets = const [],
}) => <String, Object?>{
  'tag_name': tag,
  'name': 'Pacta $tag',
  'body': '更新说明 $tag',
  'draft': draft,
  'prerelease': prerelease,
  'html_url': 'https://github.com/Kaniruka/Pacta/releases/tag/$tag',
  'published_at': '2026-12-12T08:00:00Z',
  'assets': assets,
};

void main() {
  test('过滤草稿，保留 prerelease，并按版本从新到旧排列', () {
    final catalog = ReleaseCatalog.fromJson(<Object?>[
      _release(tag: 'v0.6.1'),
      _release(tag: 'v0.7.0'),
      _release(tag: 'v0.8.0', draft: true),
      _release(tag: 'v0.6.0+3', prerelease: true),
      _release(tag: 'not-a-version'),
    ]);
    expect(catalog.visible.map((r) => r.tagName), [
      'v0.7.0',
      'v0.6.1',
      'v0.6.0+3',
    ]);
  });

  test('选择高于本机版本的最新版本', () {
    final catalog = ReleaseCatalog.fromJson(<Object?>[
      _release(tag: 'v0.6.1'),
      _release(
        tag: 'v0.7.0',
        assets: [
          {
            'name': 'manifest.json',
            'browser_download_url': 'https://x/manifest.json',
          },
        ],
      ),
    ]);
    final candidate = catalog.updateFor(AppVersion.parseOrDefault('0.6.1+8'));
    expect(candidate, isNotNull);
    expect(candidate!.latest.short, '0.7.0');
    expect(candidate.manifestUrl, 'https://x/manifest.json');
    expect(candidate.canInstall, isTrue);
    expect(candidate.release.changelog, contains('0.7.0'));
  });

  test('本机已是最新时不提示更新；同号更大 build 视为更新', () {
    final catalog = ReleaseCatalog.fromJson(<Object?>[_release(tag: 'v0.6.1')]);
    expect(catalog.updateFor(AppVersion.parseOrDefault('0.6.1+8')), isNull);
    expect(catalog.updateFor(AppVersion.parseOrDefault('0.7.0')), isNull);

    final rebuilt = ReleaseCatalog.fromJson(<Object?>[
      _release(tag: 'v0.6.1+9'),
    ]);
    expect(rebuilt.updateFor(AppVersion.parseOrDefault('0.6.1+8')), isNotNull);
  });

  test('缺少清单的版本只能查看、不能一键安装', () {
    final catalog = ReleaseCatalog.fromJson(<Object?>[_release(tag: 'v0.7.0')]);
    final candidate = catalog.updateFor(AppVersion.parseOrDefault('0.6.1'));
    expect(candidate!.canInstall, isFalse);
    expect(candidate.manifestUrl, isNull);
  });

  test('摘要附件不会顶替清单：优先精确 manifest.json，只有摘要则无清单', () {
    final both = ReleaseCatalog.fromJson(<Object?>[
      _release(
        tag: 'v0.7.0',
        assets: const [
          {
            'name': 'SHA256SUMS.txt',
            'browser_download_url': 'https://x/SHA256SUMS.txt',
          },
          {
            'name': 'manifest.json',
            'browser_download_url': 'https://x/manifest.json',
          },
        ],
      ),
    ]).updateFor(AppVersion.parseOrDefault('0.6.1'));
    expect(both!.manifestUrl, 'https://x/manifest.json');
    expect(both.canInstall, isTrue);

    final checksumOnly = ReleaseCatalog.fromJson(<Object?>[
      _release(
        tag: 'v0.7.0',
        assets: const [
          {
            'name': 'SHA256SUMS.txt',
            'browser_download_url': 'https://x/SHA256SUMS.txt',
          },
        ],
      ),
    ]).updateFor(AppVersion.parseOrDefault('0.6.1'));
    expect(checksumOnly!.manifestUrl, isNull);
    expect(checksumOnly.canInstall, isFalse);
  });

  test('结构异常返回空目录而不是抛异常', () {
    expect(ReleaseCatalog.fromJson(null).visible, isEmpty);
    expect(ReleaseCatalog.fromJson('oops').visible, isEmpty);
    expect(gitHubReleaseFromJson(null), isNull);
    expect(
      gitHubReleaseFromJson(<String, Object?>{'tag_name': 'v1.0.0'})!.tagName,
      'v1.0.0',
    );
  });
}
