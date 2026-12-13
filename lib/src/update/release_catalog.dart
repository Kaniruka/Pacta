import 'app_version.dart';

/// GitHub Release 列表里的一条记录（只保留客户端需要的字段）。
class GitHubRelease {
  const GitHubRelease({
    required this.tagName,
    required this.name,
    required this.body,
    required this.draft,
    required this.prerelease,
    required this.assets,
    this.htmlUrl,
    this.publishedAt,
  });

  final String tagName;
  final String? name;
  final String body;
  final bool draft;
  final bool prerelease;
  final List<GitHubReleaseAsset> assets;
  final String? htmlUrl;
  final DateTime? publishedAt;

  /// 标签解析出的应用版本；解析失败时返回 null。
  AppVersion? get version => AppVersion.tryParse(tagName);

  /// 发版清单在这个 Release 上的下载地址。
  ///
  /// 只认精确的 `manifest.json`：`SHA256SUMS.txt` 只是摘要附件，把它当清单
  /// 会解析失败并悄悄丢掉清单兜底的强制门与离线更新说明。
  String? get manifestUrl {
    for (final asset in assets) {
      if (asset.name.toLowerCase() == 'manifest.json') {
        return asset.downloadUrl;
      }
    }
    return null;
  }

  /// 面向用户的更新说明：优先 Release 正文，缺省时退回名称。
  String get changelog => body.trim().isNotEmpty ? body.trim() : (name ?? '');
}

/// 一个 Release 资产（名称 + 下载地址）。
class GitHubReleaseAsset {
  const GitHubReleaseAsset({required this.name, required this.downloadUrl});

  final String name;
  final String downloadUrl;
}

/// 一次已选中的可用更新。
///
/// [manifestUrl] 为 null 时说明该 Release 没有发布清单：可以提示「有新版」，
/// 但不能安装——没有摘要就无法校验，安装会被门禁拒绝。
class UpdateCandidate {
  const UpdateCandidate({
    required this.release,
    required this.current,
    required this.latest,
    this.manifestUrl,
  });

  final GitHubRelease release;
  final AppVersion current;
  final AppVersion latest;

  /// 清单下载地址；null 表示该 Release 缺少清单，只能查看不能一键安装。
  final String? manifestUrl;

  String get versionLabel => latest.short;

  /// 可以在应用内下载安装；没有清单只能提示去 Release 页查看。
  bool get canInstall => manifestUrl != null;
}

/// `GET /repos/Kaniruka/Pacta/releases` 响应的解析与选择。
///
/// 只保留非 draft 的条目（`draft == true` 是尚未发布的草稿，用户看不到）；
/// prerelease 保留，因为整个 `0.x` 生命周期都标记为 prerelease。选择规则是
/// 「版本号最大且高于本机版本」，绝不使用 `/releases/latest`（它对
/// prerelease 会返回 404）。
class ReleaseCatalog {
  const ReleaseCatalog(this.releases);

  final List<GitHubRelease> releases;

  /// 解析 GitHub 的 JSON 数组；结构异常时返回空目录而不是抛异常。
  static ReleaseCatalog fromJson(Object? decoded) {
    if (decoded is! List) return const ReleaseCatalog(<GitHubRelease>[]);
    final releases = <GitHubRelease>[];
    for (final entry in decoded) {
      final release = _releaseFromJson(entry);
      if (release != null) releases.add(release);
    }
    return ReleaseCatalog(List<GitHubRelease>.unmodifiable(releases));
  }

  static GitHubRelease? _releaseFromJson(Object? entry) {
    if (entry is! Map) return null;
    final json = entry.map((key, value) => MapEntry(key.toString(), value));
    final tag = json['tag_name']?.toString().trim();
    if (tag == null || tag.isEmpty) return null;
    final assets = <GitHubReleaseAsset>[];
    final rawAssets = json['assets'];
    if (rawAssets is List) {
      for (final asset in rawAssets) {
        if (asset is! Map) continue;
        final name = asset['name']?.toString().trim();
        final url =
            asset['browser_download_url']?.toString().trim() ??
            asset['download_url']?.toString().trim();
        if (name == null || name.isEmpty || url == null || url.isEmpty) {
          continue;
        }
        assets.add(GitHubReleaseAsset(name: name, downloadUrl: url));
      }
    }
    return GitHubRelease(
      tagName: tag,
      name: json['name']?.toString(),
      body: json['body']?.toString() ?? '',
      draft: json['draft'] == true,
      prerelease: json['prerelease'] == true,
      assets: List<GitHubReleaseAsset>.unmodifiable(assets),
      htmlUrl: json['html_url']?.toString(),
      publishedAt: DateTime.tryParse(json['published_at']?.toString() ?? ''),
    );
  }

  /// 所有非草稿、版本可解析的 Release，按版本从新到旧排列。
  List<GitHubRelease> get visible {
    final list = releases
        .where((release) => !release.draft && release.version != null)
        .toList(growable: false);
    list.sort((a, b) => b.version!.compareTo(a.version!));
    return list;
  }

  /// 查找与 [target] 语义版本（major.minor.patch）匹配的可见 Release。
  GitHubRelease? releaseFor(AppVersion target) {
    for (final release in visible) {
      final version = release.version!;
      if (version.major == target.major &&
          version.minor == target.minor &&
          version.patch == target.patch) {
        return release;
      }
    }
    return null;
  }

  /// 相对 [current] 的最新可用更新；没有更新的版本时返回 null。
  UpdateCandidate? updateFor(AppVersion current) {
    for (final release in visible) {
      final latest = release.version!;
      if (!latest.isNewerBuildThan(current)) continue;
      return UpdateCandidate(
        release: release,
        current: current,
        latest: latest,
        manifestUrl: release.manifestUrl,
      );
    }
    return null;
  }
}

/// 读取单条 Release（用于仅拿到一个对象的场景）。
GitHubRelease? gitHubReleaseFromJson(Object? decoded) {
  if (decoded is! Map) return null;
  final visible = ReleaseCatalog.fromJson(<Object?>[decoded]).visible;
  return visible.isEmpty ? null : visible.first;
}
