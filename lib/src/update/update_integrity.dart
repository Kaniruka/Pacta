import 'package:crypto/crypto.dart';

/// 产物完整性校验结果。
enum IntegrityVerdict {
  /// 摘要匹配：可以安装。
  valid,

  /// 摘要不匹配：文件被损坏或篡改，必须丢弃。
  mismatch,

  /// 摘要本身不合法（长度/字符不对）：无法校验，按不通过处理。
  malformedDigest,

  /// 没有摘要：按不通过处理，绝不「跳过校验直接装」。
  missingDigest,
}

class IntegrityCheck {
  const IntegrityCheck(this.verdict, {this.expected, this.actual});

  final IntegrityVerdict verdict;
  final String? expected;
  final String? actual;

  bool get isAcceptable => verdict == IntegrityVerdict.valid;
}

/// 强制 SHA-256 校验的入口。
///
/// 任何安装动作之前都必须经过这里：直连、内置镜像、自定义镜像下载到的字节
/// 一视同仁。比较用常量时间，避免摘要比较本身泄露时序（防御性；主要收益是
/// 统一大小写与拒绝缺失摘要）。
class UpdateIntegrityVerifier {
  const UpdateIntegrityVerifier();

  /// 校验内存中的字节；[expectedSha256] 为空或非法时直接不通过。
  IntegrityCheck verifyBytes(List<int> bytes, String? expectedSha256) {
    final expected = normalize(expectedSha256);
    if (expected == null || expected.isEmpty) {
      return const IntegrityCheck(IntegrityVerdict.missingDigest);
    }
    if (!_isHexDigest(expected)) {
      return IntegrityCheck(
        IntegrityVerdict.malformedDigest,
        expected: expected,
      );
    }
    final actual = sha256.convert(bytes).toString();
    final matched = _constantTimeEquals(expected, actual);
    return IntegrityCheck(
      matched ? IntegrityVerdict.valid : IntegrityVerdict.mismatch,
      expected: expected,
      actual: actual,
    );
  }

  /// 校验一个文件分块流；边读边更新摘要，避免把整个安装包读进内存。
  Future<IntegrityCheck> verifyStream(
    Stream<List<int>> chunks,
    String? expectedSha256,
  ) async {
    final expected = normalize(expectedSha256);
    if (expected == null || expected.isEmpty) {
      return const IntegrityCheck(IntegrityVerdict.missingDigest);
    }
    if (!_isHexDigest(expected)) {
      return IntegrityCheck(
        IntegrityVerdict.malformedDigest,
        expected: expected,
      );
    }
    final sink = _DigestSink();
    final converter = sha256.startChunkedConversion(sink);
    await for (final chunk in chunks) {
      converter.add(chunk);
    }
    converter.close();
    final actual = sink.value.toString();
    final matched = _constantTimeEquals(expected, actual);
    return IntegrityCheck(
      matched ? IntegrityVerdict.valid : IntegrityVerdict.mismatch,
      expected: expected,
      actual: actual,
    );
  }

  static String? normalize(String? value) {
    final trimmed = value?.trim().toLowerCase();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static final RegExp _hexPattern = RegExp(r'^[0-9a-f]{64}$');
  bool _isHexDigest(String value) => _hexPattern.hasMatch(value);

  /// 固定长度比较：先判长度，再逐位异或累积，不提前返回。
  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
