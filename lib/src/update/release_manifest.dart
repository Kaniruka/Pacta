import 'app_version.dart';

/// 发版清单里的一个平台产物。
///
/// `sha256` 是 CI 发布、客户端下载后必须逐字节核对的摘要；缺失或格式不对
/// 的产物在解析阶段就被丢弃，绝不进入下载候选，避免「没有校验值就跳过校验」。
class ReleaseAsset {
  const ReleaseAsset({
    required this.platform,
    required this.url,
    required this.sha256,
    this.sizeBytes,
    this.fileName,
  });

  /// 平台键，例如 `android-arm64` / `windows-x64-setup`。
  final String platform;

  /// 资产的原始下载地址（通常指向 GitHub Release）。
  final String url;

  /// 小写十六进制 SHA-256；长度必须是 64。
  final String sha256;

  final int? sizeBytes;

  /// 资产文件名，例如 `Pacta-windows-x64-setup.exe`；部分清单自带。
  final String? fileName;

  bool get hasValidSha256 => _sha256Pattern.hasMatch(sha256);

  static final RegExp _sha256Pattern = RegExp(r'^[0-9a-f]{64}$');
}

/// `manifest.json` 的结构化视图：版本、最低要求版本、快照协议与各平台摘要。
///
/// 清单是 GitHub Release 的伴随产物，既能兜底强制更新判断，也是唯一可信的
/// 校验值来源。字段全部允许缺省：一份清单只要带上了可解析的版本与产物，
/// 其余留空即可工作。
class ReleaseManifest {
  const ReleaseManifest({
    required this.version,
    required this.minRequiredVersion,
    required this.snapshotSchemaVersion,
    required this.assets,
    this.updateReason,
    this.changelog,
  });

  /// 这一版的应用版本。
  final AppVersion version;

  /// 低于该版本必须强制升级；为 null 表示本版没有强制要求。
  final AppVersion? minRequiredVersion;

  /// 本版写入云端的快照协议版本；为 null 表示未知。
  final int? snapshotSchemaVersion;

  /// 面向用户的升级理由（会原样展示，因此清单作者须写人话）。
  final String? updateReason;

  /// 离线兜底的简明更新内容；GitHub Release 正文缺失时使用。
  final String? changelog;

  final List<ReleaseAsset> assets;

  ReleaseAsset? assetFor(String platform) {
    for (final asset in assets) {
      if (asset.platform == platform) return asset;
    }
    return null;
  }

  /// 从 JSON 解析；结构性错误（不是对象、没有版本）返回 null。
  static ReleaseManifest? fromJson(Map<String, dynamic> json) {
    final version = AppVersion.tryParse(_string(json['version']));
    if (version == null || version.isZero) return null;
    final minRequired = AppVersion.tryParse(
      _string(json['min_required_version'] ?? json['minRequiredVersion']),
    );
    final rawSchema =
        json['snapshot_schema_version'] ?? json['snapshotSchemaVersion'];
    final schema = rawSchema is int
        ? rawSchema
        : int.tryParse(rawSchema?.toString() ?? '');
    final assets = <ReleaseAsset>[];
    final rawAssets = json['assets'];
    if (rawAssets is List) {
      for (final entry in rawAssets) {
        final asset = _assetFromJson(entry);
        if (asset != null) assets.add(asset);
      }
    }
    return ReleaseManifest(
      version: version,
      minRequiredVersion: minRequired != null && !minRequired.isZero
          ? minRequired
          : null,
      snapshotSchemaVersion: schema == null || schema <= 0 ? null : schema,
      assets: List<ReleaseAsset>.unmodifiable(assets),
      updateReason: _nonEmpty(json['update_reason'] ?? json['updateReason']),
      changelog: _nonEmpty(json['changelog']),
    );
  }

  static ReleaseAsset? _assetFromJson(Object? entry) {
    if (entry is! Map) return null;
    final json = entry.map((key, value) => MapEntry(key.toString(), value));
    final platform = _nonEmpty(json['platform']);
    final url = _nonEmpty(json['url']);
    final sha = _nonEmpty(json['sha256'] ?? json['sha'])?.toLowerCase();
    if (platform == null || url == null || sha == null) return null;
    final size = json['size'] is int
        ? json['size'] as int
        : int.tryParse(json['size']?.toString() ?? '');
    final asset = ReleaseAsset(
      platform: platform,
      url: url,
      sha256: sha,
      sizeBytes: size,
      fileName: _nonEmpty(json['name'] ?? json['file_name']),
    );
    return asset.hasValidSha256 ? asset : null;
  }

  static String? _string(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static String? _nonEmpty(Object? value) => _string(value);
}
