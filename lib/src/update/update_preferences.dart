import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'release_manifest.dart';
import 'update_mirror.dart';

/// 自更新子系统在设备上的持久状态：ETag 缓存、已阅版本、忽略的版本、镜像。
///
/// 只存设备偏好与轻量缓存，不碰业务数据：换账号或重装都从默认值开始。
/// 所有写操作在 `SharedPreferences` 拒绝时保持原值并返回 `false`，调用方
/// 据此决定是否重试，而不是假装成功。
class UpdatePreferences {
  const UpdatePreferences();

  static const _etagKey = 'pacta.update.catalog_etag';
  static const _catalogKey = 'pacta.update.catalog_cache';
  static const _lastSeenKey = 'pacta.update.last_seen_version';
  static const _ignoredKey = 'pacta.update.ignored_version';
  static const _mirrorKey = 'pacta.update.mirror';
  static const _customPrefixKey = 'pacta.update.custom_mirror_prefix';

  Future<SharedPreferences> _prefs() => SharedPreferences.getInstance();

  /// 上次成功请求得到的 ETag；null 表示首次或缓存已失效。
  Future<String?> readEtag() async => (await _prefs()).getString(_etagKey);

  /// 与 [readEtag] 一起保存的 Release 目录原始 JSON，用于 `304` 回退。
  Future<List<Object?>?> readCachedCatalog() async {
    final raw = (await _prefs()).getString(_catalogKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<bool> saveCatalog({
    required String? etag,
    required Object? json,
  }) async {
    final preferences = await _prefs();
    if (etag == null) {
      await preferences.remove(_etagKey);
    } else {
      await preferences.setString(_etagKey, etag);
    }
    return preferences.setString(_catalogKey, jsonEncode(json));
  }

  /// 用户已经看过更新说明的最新版本（发版后首次冷启据此弹「本次更新内容」）。
  Future<String?> readLastSeenVersion() async =>
      (await _prefs()).getString(_lastSeenKey);

  Future<bool> writeLastSeenVersion(String version) async =>
      (await _prefs()).setString(_lastSeenKey, version);

  /// 用户选择「忽略此版本」的版本号；同一版本不再重复弹更新提示。
  Future<String?> readIgnoredVersion() async =>
      (await _prefs()).getString(_ignoredKey);

  Future<bool> writeIgnoredVersion(String? version) async {
    final preferences = await _prefs();
    if (version == null || version.isEmpty) {
      return preferences.remove(_ignoredKey);
    }
    return preferences.setString(_ignoredKey, version);
  }

  Future<UpdateMirror> readMirror() async {
    final preferences = await _prefs();
    return UpdateMirror.fromStorage(
      preferences.getString(_mirrorKey),
      customPrefix: preferences.getString(_customPrefixKey) ?? '',
    );
  }

  Future<bool> writeMirror(UpdateMirror mirror) async {
    final preferences = await _prefs();
    final written = await preferences.setString(_mirrorKey, mirror.storageKey);
    if (mirror.kind == UpdateMirrorKind.custom) {
      await preferences.setString(_customPrefixKey, mirror.prefix.trim());
    }
    return written;
  }
}

/// 一次检查的本地缓存快照：ETag 与对应目录，供离线/304 复用。
class CachedReleaseCatalog {
  const CachedReleaseCatalog({this.etag, this.json});

  final String? etag;
  final Object? json;

  bool get hasCatalog => json != null;
}

/// 把清单摘要统一成小写，供跨源比较。
String normalizeSha256(String value) => value.trim().toLowerCase();

/// 保存清单原文，便于下次冷启动在没有网络时仍能读取离线更新说明。
class UpdateManifestCache {
  const UpdateManifestCache();

  static const _manifestKey = 'pacta.update.manifest_cache';

  Future<void> write(ReleaseManifest manifest, {required String raw}) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_manifestKey, raw);
  }

  Future<ReleaseManifest?> read() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_manifestKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ReleaseManifest.fromJson(decoded);
      }
      if (decoded is Map) {
        return ReleaseManifest.fromJson(
          decoded.map((key, value) => MapEntry(key.toString(), value)),
        );
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
