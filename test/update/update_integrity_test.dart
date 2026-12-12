import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/update_integrity.dart';

void main() {
  const verifier = UpdateIntegrityVerifier();
  final bytes = utf8.encode('Pacta installer bytes');
  final digest = sha256.convert(bytes).toString();

  test('匹配的摘要通过', () {
    expect(verifier.verifyBytes(bytes, digest).verdict, IntegrityVerdict.valid);
    // 大小写与空白不敏感。
    expect(
      verifier.verifyBytes(bytes, '  ${digest.toUpperCase()} ').verdict,
      IntegrityVerdict.valid,
    );
  });

  test('摘要不匹配被拒绝，并带出实际摘要', () {
    final wrong = List<String>.filled(64, '0').join();
    final check = verifier.verifyBytes(bytes, wrong);
    expect(check.verdict, IntegrityVerdict.mismatch);
    expect(check.isAcceptable, isFalse);
    expect(check.actual, digest);
  });

  test('缺失或非法摘要按不通过处理，绝不跳过校验', () {
    expect(
      verifier.verifyBytes(bytes, null).verdict,
      IntegrityVerdict.missingDigest,
    );
    expect(
      verifier.verifyBytes(bytes, '   ').verdict,
      IntegrityVerdict.missingDigest,
    );
    expect(
      verifier.verifyBytes(bytes, 'abc123').verdict,
      IntegrityVerdict.malformedDigest,
    );
    expect(
      verifier.verifyBytes(bytes, List<String>.filled(63, 'a').join()).verdict,
      IntegrityVerdict.malformedDigest,
    );
  });

  test('流式校验与整块校验结果一致', () async {
    final chunks = <List<int>>[bytes.sublist(0, 7), bytes.sublist(7)];
    final ok = await verifier.verifyStream(Stream.fromIterable(chunks), digest);
    expect(ok.verdict, IntegrityVerdict.valid);
    final bad = await verifier.verifyStream(
      Stream.fromIterable(chunks),
      List<String>.filled(64, 'f').join(),
    );
    expect(bad.verdict, IntegrityVerdict.mismatch);
  });
}
