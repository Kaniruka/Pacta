import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/update_http_client.dart';
import 'package:pacta/src/update/update_mirror.dart';

class _RecordingHttp implements UpdateHttpClient {
  _RecordingHttp(this.responder);

  final Future<UpdateHttpResponse> Function(
    Uri url,
    Map<String, String>? headers,
  )
  responder;
  final List<Uri> requests = <Uri>[];
  final List<Map<String, String>?> headers = <Map<String, String>?>[];

  @override
  Future<UpdateHttpResponse> get(Uri url, {Map<String, String>? headers}) {
    requests.add(url);
    this.headers.add(headers);
    return responder(url, headers);
  }
}

void main() {
  final releasesJson = jsonEncode(<Object?>[
    <String, Object?>{'tag_name': 'v0.7.0', 'draft': false, 'assets': []},
  ]);

  test('首次请求不带 If-None-Match，成功时返回新 ETag 与目录', () async {
    final http = _RecordingHttp(
      (_, _) async => UpdateHttpResponse(
        statusCode: 200,
        body: releasesJson,
        headers: const {'etag': '"abc123"'},
      ),
    );
    final client = GitHubReleaseClient(http: http);
    final result = await client.fetchCatalog();

    expect(result, isNotNull);
    expect(result!.notModified, isFalse);
    expect(result.etag, '"abc123"');
    expect(result.json, isA<List<Object?>>());
    expect(
      http.requests.single.toString(),
      'https://api.github.com/repos/Kaniruka/Pacta/releases?per_page=20',
    );
    expect(http.headers.single!.containsKey('If-None-Match'), isFalse);
    // 只查 releases 列表，绝不请求 /releases/latest。
    expect(http.requests.single.toString().contains('/latest'), isFalse);
  });

  test('带缓存 ETag 时发送 If-None-Match，304 判定未修改', () async {
    final http = _RecordingHttp(
      (_, _) async => const UpdateHttpResponse(statusCode: 304, body: ''),
    );
    final client = GitHubReleaseClient(http: http);
    final result = await client.fetchCatalog(etag: '"abc123"');

    expect(result!.notModified, isTrue);
    expect(result.etag, '"abc123"');
    expect(result.json, isNull);
    expect(http.headers.single!['If-None-Match'], '"abc123"');
  });

  test('网络异常与非 200/304 响应返回 null，交给缓存回退', () async {
    final throwing = GitHubReleaseClient(
      http: _RecordingHttp((_, _) async => throw StateError('offline')),
    );
    expect(await throwing.fetchCatalog(), isNull);

    final error = GitHubReleaseClient(
      http: _RecordingHttp(
        (_, _) async => const UpdateHttpResponse(statusCode: 500, body: 'boom'),
      ),
    );
    expect(await error.fetchCatalog(), isNull);

    final garbage = GitHubReleaseClient(
      http: _RecordingHttp(
        (_, _) async =>
            const UpdateHttpResponse(statusCode: 200, body: 'not json'),
      ),
    );
    expect(await garbage.fetchCatalog(), isNull);
  });

  test('镜像回退：首个源失败/抛异常时换下一个，直到成功', () async {
    final origin = Uri.parse(
      'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/a.apk',
    );
    var calls = 0;
    final http = _RecordingHttp((url, _) async {
      calls++;
      if (calls == 1) throw StateError('mirror down');
      if (calls == 2) {
        return const UpdateHttpResponse(statusCode: 404, body: '');
      }
      return const UpdateHttpResponse(statusCode: 200, body: 'payload');
    });
    final client = GitHubReleaseClient(http: http);
    final response = await client.fetchWithMirrors(
      origin,
      primary: UpdateMirror.direct,
      fallbacks: <UpdateMirror>[
        UpdateMirror.builtin[0],
        UpdateMirror.builtin[1],
      ],
    );
    expect(response!.body, 'payload');
    expect(calls, 3);
    expect(http.requests[0], origin);
    expect(
      http.requests[1].toString(),
      startsWith(UpdateMirror.builtin[0].prefix),
    );
    expect(
      http.requests[2].toString(),
      startsWith(UpdateMirror.builtin[1].prefix),
    );
  });

  test('全部源失败时返回 null', () async {
    final http = _RecordingHttp(
      (_, _) async => const UpdateHttpResponse(statusCode: 503, body: ''),
    );
    final client = GitHubReleaseClient(http: http);
    expect(
      await client.fetchWithMirrors(
        Uri.parse('https://github.com/x/y.zip'),
        primary: UpdateMirror.direct,
        fallbacks: <UpdateMirror>[UpdateMirror.builtin[0]],
      ),
      isNull,
    );
  });
}
