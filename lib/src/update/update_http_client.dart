import 'dart:convert';

import 'update_mirror.dart';

/// 自更新用到的网络请求结果，只保留状态码、头与正文。
class UpdateHttpResponse {
  const UpdateHttpResponse({
    required this.statusCode,
    required this.body,
    this.headers = const <String, String>{},
  });

  final int statusCode;
  final String body;
  final Map<String, String> headers;

  String? header(String name) {
    final lower = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lower) return entry.value;
    }
    return null;
  }
}

/// 可注入的 HTTP 边界：生产走 `package:http`，测试注入内存实现。
abstract interface class UpdateHttpClient {
  Future<UpdateHttpResponse> get(Uri url, {Map<String, String>? headers});
}

/// 一次目录查询的结果。
class CatalogFetchResult {
  const CatalogFetchResult({
    required this.notModified,
    this.json,
    this.etag,
    this.fromCache = false,
  });

  /// GitHub 返回 304：版本未变，调用方应使用本地缓存。
  final bool notModified;

  /// 解析前的原始 JSON（数组），304 时为 null。
  final Object? json;

  /// 新 ETag；服务端未给出时沿用旧值。
  final String? etag;

  /// 304 或网络失败时回退到了本地缓存。
  final bool fromCache;
}

/// GitHub Releases 目录的查询器，带 ETag 条件请求与镜像回退。
///
/// 只查 `GET /repos/Kaniruka/Pacta/releases?per_page=…`，绝不使用
/// `/releases/latest`：整个 `0.x` 都标记为 prerelease，`/releases/latest`
/// 会 404。带 `If-None-Match` 的 `304` 不消耗 GitHub 未认证配额。
class GitHubReleaseClient {
  GitHubReleaseClient({
    required this.http,
    this.baseUrl = 'https://api.github.com',
    this.repository = 'Kaniruka/Pacta',
    this.perPage = 20,
  });

  final UpdateHttpClient http;
  final String baseUrl;
  final String repository;
  final int perPage;

  Uri catalogUri() =>
      Uri.parse('$baseUrl/repos/$repository/releases?per_page=$perPage');

  static const _accept = 'application/vnd.github+json';
  static const _apiVersion = '2022-11-28';

  /// 条件请求目录；HTTP 失败（非 200/304）返回 null，由调用方回退缓存。
  Future<CatalogFetchResult?> fetchCatalog({String? etag}) async {
    final headers = <String, String>{
      'Accept': _accept,
      'X-GitHub-Api-Version': _apiVersion,
    };
    if (etag != null && etag.isNotEmpty) {
      headers['If-None-Match'] = etag;
    }
    final UpdateHttpResponse response;
    try {
      response = await http.get(catalogUri(), headers: headers);
    } catch (_) {
      return null;
    }
    if (response.statusCode == 304) {
      return CatalogFetchResult(notModified: true, etag: etag);
    }
    if (response.statusCode != 200) return null;
    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      return null;
    }
    if (decoded is! List) return null;
    return CatalogFetchResult(
      notModified: false,
      json: decoded,
      etag: response.header('etag') ?? etag,
    );
  }

  /// 依镜像顺序取第一个成功的响应；全部失败返回 null。
  ///
  /// 直连与镜像拿到的是同一条原始地址，镜像只替换前缀——摘要校验值因此与
  /// 下载源无关，任何镜像返回的内容都必须通过同一个 SHA-256。
  Future<UpdateHttpResponse?> fetchWithMirrors(
    Uri origin, {
    required UpdateMirror primary,
    List<UpdateMirror> fallbacks = const <UpdateMirror>[],
    Map<String, String>? headers,
  }) async {
    final tried = <String>{};
    for (final mirror in <UpdateMirror>[primary, ...fallbacks]) {
      final url = mirror.resolve(origin);
      if (!tried.add(url.toString())) continue;
      try {
        final response = await http.get(url, headers: headers);
        if (response.statusCode == 200) return response;
      } catch (_) {
        // 换下一个源；镜像不可用是常态，不向用户报错。
      }
    }
    return null;
  }

  /// 下载 Release 的伴随清单（`manifest.json`），走同一套镜像回退。
  Future<String?> fetchManifestText(
    Uri url, {
    required UpdateMirror primary,
    List<UpdateMirror> fallbacks = const <UpdateMirror>[],
  }) async {
    final response = await fetchWithMirrors(
      url,
      primary: primary,
      fallbacks: fallbacks,
    );
    return response?.body;
  }
}
