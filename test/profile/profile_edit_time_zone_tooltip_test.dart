import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/profile/avatar_image.dart';
import 'package:pacta/src/profile/avatar_picker.dart';
import 'package:pacta/src/profile/profile_edit_page.dart';
import 'package:pacta/src/profile/profile_models.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/time/account_time_zone.dart';

/// 只回显账号当前资料；编辑页的 ⓘ 说明不依赖保存或同步。
class _FakeRepository implements ProfileRepository {
  _FakeRepository(this.account);

  final ProfileAccount account;

  @override
  Stream<ProfileAccount> watchProfile() => Stream.value(account);

  @override
  Future<ProfileAccount> getProfile() async => account;

  @override
  Future<ProfileAccount> saveProfile({
    required String displayName,
    ProfileAvatar? avatar,
    bool clearAvatar = false,
    String? timeZoneId,
    String? personalSignature,
  }) async => account;

  @override
  Future<ProfileAccount> ensureDisplayTimeZone({
    String? deviceTimeZoneId,
  }) async => account;

  @override
  Future<ProfileAccount> syncProfile() async => account;

  @override
  Future<void> dispose() async {}
}

class _NoPicker implements AvatarPicker {
  const _NoPicker();

  @override
  Future<Uint8List?> pickSingleImage() async => null;
}

const _baseLines = <String>[
  '时区属于账号资料：各设备显示同一时区，城市按夏令时规则换算。',
  '国策检查点按账号时区的 04:00 结算，时区改变后结算时刻随之移动。',
];

String? _deviceDiffFor(
  String timeZoneId,
  DateTime referenceUtc,
  Duration deviceOffset,
) => AccountTimeZones.formatCheckpointDeviceDifference(
  accountTimeZoneId: timeZoneId,
  referenceUtc: referenceUtc,
  deviceOffsetOverride: deviceOffset,
);

/// 编辑页时区 ⓘ 的设备墙钟对照。
///
/// 二级页的对照行与编辑页的 ⓘ 必须同源：账号时区与设备偏移不同时，两边都
/// 要说明结算点落在本机几点；偏移一致时编辑页不重复「每日结算：04:00」。
void main() {
  const deviceOffset = Duration(hours: 8);

  testWidgets('账号时区与设备不一致时，ⓘ 补上设备墙钟对照', (tester) async {
    const timeZoneId = 'America/Los_Angeles';
    await _pumpPage(
      tester,
      displayTimeZoneId: timeZoneId,
      deviceOffsetOverride: deviceOffset,
    );

    final tooltip = tester.widget<Tooltip>(
      find.ancestor(
        of: find.byIcon(Icons.info_outline),
        matching: find.byType(Tooltip),
      ),
    );
    final comparison = _deviceDiffFor(
      timeZoneId,
      DateTime.now().toUtc(),
      deviceOffset,
    );
    expect(comparison, isNotNull);
    expect(comparison, contains('当前设备时间'));
    expect(comparison, matches(RegExp(r'当前设备时间 (次日 |前日 )?\d{2}:\d{2}')));
    expect(
      tooltip.message,
      contains(comparison!),
      reason: 'ⓘ 必须补上与二级页同一句的对照，并给出设备墙钟时刻',
    );
    expect(tooltip.message, contains('时区 ID：$timeZoneId'));
    for (final line in _baseLines) {
      expect(tooltip.message, contains(line), reason: '对照以追加方式并入说明，原有规则保持不变');
    }
  });

  testWidgets('账号时区与设备一致时，ⓘ 保持原说明不附对照', (tester) async {
    const timeZoneId = 'Asia/Shanghai';
    await _pumpPage(
      tester,
      displayTimeZoneId: timeZoneId,
      deviceOffsetOverride: deviceOffset,
    );

    final tooltip = tester.widget<Tooltip>(
      find.ancestor(
        of: find.byIcon(Icons.info_outline),
        matching: find.byType(Tooltip),
      ),
    );
    expect(tooltip.message, isNot(contains('每日结算')));
    expect(tooltip.message, isNot(contains('当前设备时间')));
    expect(
      tooltip.message,
      '时区 ID：$timeZoneId\n'
      '${_baseLines[0]}\n'
      '${_baseLines[1]}',
      reason: '偏移一致时不把账号当地的 04:00 重复进说明',
    );
  });
}

Future<void> _pumpPage(
  WidgetTester tester, {
  required String displayTimeZoneId,
  Duration? deviceOffsetOverride,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: ProfileEditPage(
        repository: _FakeRepository(
          ProfileAccount(
            userId: 'user-a',
            displayName: '小林',
            displayTimeZoneId: displayTimeZoneId,
          ),
        ),
        avatarPicker: const _NoPicker(),
        deviceOffsetOverride: deviceOffsetOverride,
      ),
    ),
  );
  await tester.pumpAndSettle();
}
