import 'app_version.dart';
import 'release_manifest.dart';

/// 兼容性信号的来源。
enum CompatibilitySource { none, cloud, manifest, cache }

/// 一次兼容性判定的快照。
///
/// [isForced] 为 true 表示必须升级才能继续云端同步与业务写入。两个触发条件
/// 任一成立即强制：本机版本低于最低要求，或本机快照协议低于云端要求。
/// 只允许真实收到的信号触发强制：持久离线、从未拿到云端策略时 [source] 为
/// [CompatibilitySource.none] 且永远不强制，避免误锁本地使用。
class CompatibilityStatus {
  const CompatibilityStatus({
    required this.isForced,
    required this.source,
    this.minAppVersion,
    this.minSnapshotSchemaVersion,
    this.localSnapshotSchemaVersion,
    this.updateReason,
  });

  const CompatibilityStatus.none()
    : isForced = false,
      source = CompatibilitySource.none,
      minAppVersion = null,
      minSnapshotSchemaVersion = null,
      localSnapshotSchemaVersion = null,
      updateReason = null;

  final bool isForced;
  final CompatibilitySource source;

  /// 云端要求的最低应用版本。
  final AppVersion? minAppVersion;

  /// 云端要求的最低快照协议版本。
  final int? minSnapshotSchemaVersion;

  /// 本机可生成/解析的快照协议版本（`cloudSnapshotSchemaVersion`）。
  final int? localSnapshotSchemaVersion;

  /// 面向用户的升级理由（云端给出的人话）。
  final String? updateReason;

  /// 供界面显示的升级理由；没有时返回 null，界面回落到一句通用说明。
  String? get reasonText {
    final reason = updateReason?.trim();
    if (reason != null && reason.isNotEmpty) return reason;
    return null;
  }
}

/// 一个兼容性策略来源（云端或清单）。
class CompatibilityPolicy {
  const CompatibilityPolicy({
    required this.source,
    this.minAppVersion,
    this.minSnapshotSchemaVersion,
    this.updateReason,
  });

  final CompatibilitySource source;
  final AppVersion? minAppVersion;
  final int? minSnapshotSchemaVersion;
  final String? updateReason;

  static CompatibilityPolicy? fromManifest(ReleaseManifest? manifest) {
    if (manifest == null) return null;
    if (manifest.minRequiredVersion == null &&
        manifest.snapshotSchemaVersion == null) {
      return null;
    }
    return CompatibilityPolicy(
      source: CompatibilitySource.manifest,
      minAppVersion: manifest.minRequiredVersion,
      minSnapshotSchemaVersion: manifest.snapshotSchemaVersion,
      updateReason: manifest.updateReason,
    );
  }

  /// 兼容性策略读取接口：登录、冷启、同步前各调一次。
  ///
  /// 返回 null 表示「当前拿不到信号」（离线或服务端未配置）——绝不返回一个
  /// 空的强制策略，否则会把离线设备误锁。
  static CompatibilityPolicy? fromJson(Object? decoded) {
    if (decoded is! Map) return null;
    final json = decoded.map((key, value) => MapEntry(key.toString(), value));
    final minApp = AppVersion.tryParse(
      json['min_app_version']?.toString() ?? json['minAppVersion']?.toString(),
    );
    final rawSchema =
        json['min_snapshot_schema_version'] ?? json['minSnapshotSchemaVersion'];
    final schema = rawSchema is int
        ? rawSchema
        : int.tryParse(rawSchema?.toString() ?? '');
    if ((minApp == null || minApp.isZero) && (schema == null || schema <= 0)) {
      return null;
    }
    return CompatibilityPolicy(
      source: CompatibilitySource.cloud,
      minAppVersion: minApp != null && !minApp.isZero ? minApp : null,
      minSnapshotSchemaVersion: schema != null && schema > 0 ? schema : null,
      updateReason:
          json['update_reason']?.toString() ?? json['updateReason']?.toString(),
    );
  }
}

/// 兼容性策略的读取边界。
///
/// 返回 null 表示「此刻拿不到信号」（离线、未配置或服务端暂时不可用）。
/// 调用方只把它当作「没有收到强制要求」处理，绝不据此锁定设备。
abstract interface class CompatibilityPolicySource {
  Future<CompatibilityPolicy?> fetch();
}

/// 把一份策略与本机版本/协议比对成可执行的状态。
class CompatibilityEvaluator {
  const CompatibilityEvaluator({
    required this.currentVersion,
    required this.localSnapshotSchemaVersion,
  });

  final AppVersion currentVersion;
  final int localSnapshotSchemaVersion;

  CompatibilityStatus evaluate(CompatibilityPolicy? policy) {
    if (policy == null) return const CompatibilityStatus.none();
    final minApp = policy.minAppVersion;
    final minSchema = policy.minSnapshotSchemaVersion;
    final versionBelow = minApp != null && currentVersion < minApp;
    final schemaBelow =
        minSchema != null && localSnapshotSchemaVersion < minSchema;
    return CompatibilityStatus(
      isForced: versionBelow || schemaBelow,
      source: policy.source,
      minAppVersion: minApp,
      minSnapshotSchemaVersion: minSchema,
      localSnapshotSchemaVersion: localSnapshotSchemaVersion,
      updateReason: policy.updateReason,
    );
  }

  /// 双源合并：云端策略优先，缺失时退回清单策略。
  ///
  /// 「云端优先」是硬规则：两边说法不同时以云端为准，避免 GitHub 缓存滞后
  /// 让一个已经迁移的数据库继续接受旧客户端。
  CompatibilityStatus evaluateDual({
    CompatibilityPolicy? cloud,
    CompatibilityPolicy? manifest,
  }) {
    if (cloud != null) return evaluate(cloud);
    if (manifest != null) return evaluate(manifest);
    return const CompatibilityStatus.none();
  }
}
