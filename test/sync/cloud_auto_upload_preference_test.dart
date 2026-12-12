import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/sync/cloud_auto_upload_preference.dart';
import 'package:pacta/src/sync/cloud_auto_upload_signal.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _userId = 'preference-user';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('三条自动上传开关默认全部开启', () async {
    const preference = CloudAutoUploadPreference();
    final enabled = await preference.load(_userId);
    expect(enabled, CloudAutoUploadScope.values.toSet());
  });

  test('每个开关按本机用户独立保存，互不牵连', () async {
    const preference = CloudAutoUploadPreference();
    await preference.save(
      _userId,
      CloudAutoUploadScope.focusAppointmentSettlement,
      false,
    );
    await preference.save(_userId, CloudAutoUploadScope.nationalFocus, false);

    final enabled = await preference.load(_userId);
    expect(enabled, {CloudAutoUploadScope.planScheduleNotes});

    final otherUser = await preference.load('other-user');
    expect(otherUser, CloudAutoUploadScope.values.toSet());
  });

  test('重新开启后与其他开关一起读回', () async {
    const preference = CloudAutoUploadPreference();
    await preference.save(_userId, CloudAutoUploadScope.nationalFocus, false);
    await preference.save(_userId, CloudAutoUploadScope.nationalFocus, true);
    expect(await preference.load(_userId), CloudAutoUploadScope.values.toSet());
  });

  test('账号清除删除该用户的全部开关', () async {
    const preference = CloudAutoUploadPreference();
    await preference.save(
      _userId,
      CloudAutoUploadScope.planScheduleNotes,
      false,
    );
    await preference.clear(_userId);
    expect(await preference.load(_userId), CloudAutoUploadScope.values.toSet());
  });
}
