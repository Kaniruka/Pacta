import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/app_version.dart';
import 'package:pacta/src/update/compatibility_policy.dart';

CompatibilityEvaluator _evaluator({
  String current = '0.6.1+8',
  int localSchema = 7,
}) => CompatibilityEvaluator(
  currentVersion: AppVersion.parseOrDefault(current),
  localSnapshotSchemaVersion: localSchema,
);

void main() {
  group('双源判定', () {
    test('云端要求更高版本时强制', () {
      final status = _evaluator().evaluateDual(
        cloud: CompatibilityPolicy.fromJson(<String, dynamic>{
          'min_app_version': '0.7.0',
          'min_snapshot_schema_version': 7,
          'update_reason': '云端数据格式升级，请更新后继续同步。',
        }),
      );
      expect(status.isForced, isTrue);
      expect(status.source, CompatibilitySource.cloud);
      expect(status.reasonText, contains('云端'));
    });

    test('本机协议低于要求时强制（即使版本够新）', () {
      final status = _evaluator(current: '0.9.0', localSchema: 7).evaluateDual(
        cloud: const CompatibilityPolicy(
          source: CompatibilitySource.cloud,
          minSnapshotSchemaVersion: 8,
        ),
      );
      expect(status.isForced, isTrue);
      expect(status.localSnapshotSchemaVersion, 7);
      expect(status.minSnapshotSchemaVersion, 8);
    });

    test('满足要求时不强制', () {
      final status = _evaluator().evaluateDual(
        cloud: const CompatibilityPolicy(
          source: CompatibilitySource.cloud,
          minAppVersion: AppVersion(0, 6, 0),
          minSnapshotSchemaVersion: 7,
        ),
      );
      expect(status.isForced, isFalse);
    });

    test('云端策略优先于清单，避免 GitHub 缓存滞后', () {
      final status = _evaluator().evaluateDual(
        cloud: const CompatibilityPolicy(
          source: CompatibilitySource.cloud,
          minAppVersion: AppVersion(0, 7, 0),
        ),
        manifest: const CompatibilityPolicy(
          source: CompatibilitySource.manifest,
          minAppVersion: AppVersion(0, 6, 0),
        ),
      );
      expect(status.isForced, isTrue);
      expect(status.source, CompatibilitySource.cloud);
    });

    test('云端缺失时用清单兜底（未登录也能识别）', () {
      final status = _evaluator().evaluateDual(
        manifest: const CompatibilityPolicy(
          source: CompatibilitySource.manifest,
          minSnapshotSchemaVersion: 8,
        ),
      );
      expect(status.isForced, isTrue);
      expect(status.source, CompatibilitySource.manifest);
    });

    test('两个来源都没有信号时不强制，离线设备不被误锁', () {
      final status = _evaluator().evaluateDual();
      expect(status.isForced, isFalse);
      expect(status.source, CompatibilitySource.none);
    });

    test('空的云端策略不构成强制信号', () {
      expect(
        CompatibilityPolicy.fromJson(<String, dynamic>{
          'min_app_version': '',
          'min_snapshot_schema_version': null,
        }),
        isNull,
      );
      expect(
        CompatibilityPolicy.fromJson(<String, dynamic>{
          'min_app_version': 'garbage',
          'min_snapshot_schema_version': 0,
        }),
        isNull,
      );
      expect(CompatibilityPolicy.fromJson(null), isNull);
    });
  });
}
