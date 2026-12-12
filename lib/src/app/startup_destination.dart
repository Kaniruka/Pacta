import 'package:shared_preferences/shared_preferences.dart';

import '../tasks/preference_storage_fallback.dart';
import 'pacta_destinations.dart';

/// 设备级的默认启动页偏好：`计划 / 践行 / 数据`，默认 `计划`。
///
/// 它只决定下一次冷启动落在哪个目的地，属于本机偏好，不进入 Cloud Data
/// Snapshot；键里也不带账号，换号不会改变这台设备的启动习惯。
class StartupDestinationPreference {
  const StartupDestinationPreference({
    this.preferencesLoader = SharedPreferences.getInstance,
  });

  final Future<SharedPreferences> Function() preferencesLoader;

  static const String _key = 'pacta.device.startup_destination.v1';

  /// 没有 SharedPreferences 插件的宿主（纯 Dart 测试）退回进程内记忆。
  static final Map<String, String> _memoryFallback = <String, String>{};

  Future<PactaDestination> load() async {
    final stored = await _read();
    for (final destination in pactaStartupChoices) {
      if (destination.name == stored) return destination;
    }
    return PactaDestination.plan;
  }

  Future<void> save(PactaDestination destination) async {
    if (!destination.canStart) {
      throw ArgumentError.value(destination, 'destination', '该目的地不能作为启动页。');
    }
    final preferences = await _preferencesOrNull();
    if (preferences == null) {
      _memoryFallback[_key] = destination.name;
      return;
    }
    if (!await preferences.setString(_key, destination.name)) {
      throw StateError('默认启动页未保存，请重试。');
    }
  }

  Future<String?> _read() async {
    final preferences = await _preferencesOrNull();
    if (preferences == null) return _memoryFallback[_key];
    await preferences.reload();
    return preferences.getString(_key);
  }

  Future<SharedPreferences?> _preferencesOrNull() =>
      loadSharedPreferencesOrNull(preferencesLoader);
}
