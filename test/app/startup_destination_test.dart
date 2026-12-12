import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/app/pacta_destinations.dart';
import 'package:pacta/src/app/startup_destination.dart';
import 'package:pacta/src/sync/cloud_snapshot_payload_codec.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('默认启动页为计划，可选项固定为计划、践行与数据', () async {
    final preference = const StartupDestinationPreference();

    expect(await preference.load(), PactaDestination.plan);
    expect(pactaStartupChoices, [
      PactaDestination.plan,
      PactaDestination.practice,
      PactaDestination.data,
    ]);
    // 我的只承载账号与设置，不能作为启动页。
    expect(PactaDestination.my.canStart, isFalse);
    expect(
      () => preference.save(PactaDestination.my),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('启动页保存后在同一设备的下一次冷启动恢复', () async {
    final preference = const StartupDestinationPreference();

    await preference.save(PactaDestination.practice);
    expect(await preference.load(), PactaDestination.practice);

    await preference.save(PactaDestination.data);
    // 用同一底层存储的新实例读取，模拟进程重启。
    expect(
      await const StartupDestinationPreference().load(),
      PactaDestination.data,
    );
  });

  test('无法识别的存量值回落计划而不是崩溃', () async {
    SharedPreferences.setMockInitialValues({
      'pacta.device.startup_destination.v1': 'unknown',
    });

    expect(
      await const StartupDestinationPreference().load(),
      PactaDestination.plan,
    );
  });

  test('启动页是设备级偏好，不进入云快照业务表', () async {
    // 键名带 device 前缀，且业务表清单是显式列表：启动页偏好不属于任何
    // 一张 Drift 表，因此不会被导出到 Cloud Data Snapshot。
    expect(
      CloudSnapshotPayloadCodec.businessTables,
      isNot(contains('pacta.device.startup_destination.v1')),
    );
    expect(CloudSnapshotPayloadCodec.businessTables, hasLength(20));

    await const StartupDestinationPreference().save(PactaDestination.data);
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString('pacta.device.startup_destination.v1'),
      'data',
    );
    // 快照只包含显式业务表；偏好键不是任何 Drift 表名。
    expect(
      CloudSnapshotPayloadCodec.businessTables,
      isNot(contains('pacta.device.startup_destination.v1')),
    );
  });
}
