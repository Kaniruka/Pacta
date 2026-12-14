import 'dart:async';

import 'update_http_client.dart';
import 'update_mirror.dart';

/// 一次下载源测速的结局。
enum UpdateMirrorProbeStatus { success, timeout, unavailable }

/// 下载源测速结果：成功时带往返耗时，其余状态只表达失败类型。
class UpdateMirrorProbeResult {
  const UpdateMirrorProbeResult._(this.status, this.latency);

  UpdateMirrorProbeResult.success(int milliseconds)
    : this._(
        UpdateMirrorProbeStatus.success,
        Duration(milliseconds: milliseconds),
      );

  const UpdateMirrorProbeResult.timeout()
    : this._(UpdateMirrorProbeStatus.timeout, null);

  const UpdateMirrorProbeResult.unavailable()
    : this._(UpdateMirrorProbeStatus.unavailable, null);

  final UpdateMirrorProbeStatus status;
  final Duration? latency;

  int? get milliseconds => latency?.inMilliseconds;
}

/// 下载源测速：用同一个轻量地址穿过镜像前缀，比较真实往返耗时。
///
/// 只作为设置面板的建议信息，绝不参与下载源回退决策；任何异常都收敛成
/// 「超时 / 不可用」，不向界面抛错。
class UpdateMirrorSpeedTester {
  UpdateMirrorSpeedTester({
    required this.http,
    this.timeout = const Duration(seconds: 5),
    Uri? probeUri,
  }) : probeUri =
           probeUri ??
           Uri.parse(
             'https://github.com/Kaniruka/Pacta/raw/master/pubspec.yaml',
           );

  final UpdateHttpClient http;
  final Duration timeout;

  /// 用于测速的小文件；镜像只替换前缀，因此各源请求的是同一份内容。
  final Uri probeUri;

  Future<UpdateMirrorProbeResult> probe(UpdateMirror mirror) async {
    final stopwatch = Stopwatch()..start();
    try {
      final response = await http
          .get(mirror.resolve(probeUri))
          .timeout(timeout);
      stopwatch.stop();
      if (response.statusCode >= 200 && response.statusCode < 400) {
        return UpdateMirrorProbeResult.success(stopwatch.elapsedMilliseconds);
      }
      return const UpdateMirrorProbeResult.unavailable();
    } on TimeoutException {
      return const UpdateMirrorProbeResult.timeout();
    } catch (_) {
      return const UpdateMirrorProbeResult.unavailable();
    }
  }
}
