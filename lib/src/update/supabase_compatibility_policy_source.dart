import 'package:supabase_flutter/supabase_flutter.dart';

import 'compatibility_policy.dart';

/// 云端兼容性策略的读取实现。
///
/// 走一个只读 RPC（`app_compatibility_policy`），返回
/// `{min_app_version, min_snapshot_schema_version, update_reason}`。
/// 任何失败（离线、函数未部署、服务端未配置）都返回 null：调用方把 null
/// 当作「没有收到强制信号」，持续离线设备因此不会被误锁。
class SupabaseCompatibilityPolicySource implements CompatibilityPolicySource {
  SupabaseCompatibilityPolicySource(this.client);

  final SupabaseClient client;

  static const String rpcName = 'app_compatibility_policy';

  @override
  Future<CompatibilityPolicy?> fetch() async {
    try {
      final data = await client.rpc<Object?>(rpcName);
      if (data is Map) {
        return CompatibilityPolicy.fromJson(
          data.map((key, value) => MapEntry(key.toString(), value)),
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
