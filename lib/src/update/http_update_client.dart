import 'dart:convert';

import 'package:http/http.dart' as http;

import 'update_http_client.dart';

/// 生产 HTTP 边界：把 `package:http` 收敛成 [UpdateHttpClient] 的窄接口。
///
/// 更新器只需要「带头的 GET 拿回状态码/正文」；重定向交由平台默认处理，
/// 超时在这里统一，避免一条挂起的请求把整次检查拖到天荒地老。
class HttpUpdateHttpClient implements UpdateHttpClient {
  HttpUpdateHttpClient({
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  @override
  Future<UpdateHttpResponse> get(
    Uri url, {
    Map<String, String>? headers,
  }) async {
    final response = await _client.get(url, headers: headers).timeout(timeout);
    return UpdateHttpResponse(
      statusCode: response.statusCode,
      body: _decodeBody(response),
      headers: response.headers,
    );
  }

  /// 更新说明与清单都是 UTF-8 文本；`package:http` 的 `body` 依赖响应头里的
  /// 字符集，镜像站常省略它而误判为 latin-1。这里统一按 UTF-8 解码。
  String _decodeBody(http.Response response) {
    try {
      return utf8.decode(response.bodyBytes);
    } on FormatException {
      return response.body;
    }
  }

  void close() => _client.close();
}
