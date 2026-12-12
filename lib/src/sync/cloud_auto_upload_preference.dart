import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_auto_upload_signal.dart';

/// 本机当前用户的三条“自动上传”开关（计划、专注结算、国策）。
///
/// 默认全部开启；它们是设备偏好，不随业务快照替换或跨设备复制。
class CloudAutoUploadPreference {
  const CloudAutoUploadPreference({
    this.preferencesLoader = SharedPreferences.getInstance,
  });

  final Future<SharedPreferences> Function() preferencesLoader;

  String _key(String userId, CloudAutoUploadScope scope) =>
      'pacta.device.cloud_auto_upload.${scope.name}.enabled.$userId';

  Future<Set<CloudAutoUploadScope>> load(String userId) async {
    final preferences = await preferencesLoader();
    await preferences.reload();
    return {
      for (final scope in CloudAutoUploadScope.values)
        if (preferences.getBool(_key(userId, scope)) ?? true) scope,
    };
  }

  Future<void> save(
    String userId,
    CloudAutoUploadScope scope,
    bool enabled,
  ) async {
    final preferences = await preferencesLoader();
    final saved = await preferences.setBool(_key(userId, scope), enabled);
    if (!saved) throw StateError('自动上传开关未保存，请重试。');
  }

  /// 账号清除时一并移除该用户的全部开关状态。
  Future<void> clear(String userId) async {
    final preferences = await preferencesLoader();
    for (final scope in CloudAutoUploadScope.values) {
      await preferences.remove(_key(userId, scope));
    }
  }
}
