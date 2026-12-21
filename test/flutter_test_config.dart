import 'dart:async';

import 'package:pacta/src/sync/cloud_snapshot_payload_codec.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 测试里同步计算快照指纹：widget 测试的假时钟不会等待真实 isolate，
/// 若沿用生产路径，任何直接 `captureLocalState()` 都会挂起。
///
/// 生产运行期不设置该替换点，[CloudSnapshotPayloadCodec.capturePayload]
/// 仍始终在后台 isolate 计算，测试换入的是同一个同步摘要算法。
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  CloudSnapshotPayloadCodec.fingerprintRunnerOverride = (normalized) async =>
      CloudSnapshotPayloadCodec.fingerprintDigestForTest(normalized);
  // 假时钟同样不会等待平台通道；默认注入空的内存偏好，避免未显式 mock 的
  // widget 测试把偏好读取挂成永久 busy。需要预置值的用例可自行覆盖。
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await testMain();
}
