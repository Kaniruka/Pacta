import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/compatibility_policy.dart';
import 'package:pacta/src/update/forced_update_gate.dart';

CompatibilityStatus _forced({int schema = 8}) => CompatibilityStatus(
  isForced: true,
  source: CompatibilitySource.cloud,
  minSnapshotSchemaVersion: schema,
  localSnapshotSchemaVersion: 7,
  updateReason: '需要更新后继续同步。',
);

void main() {
  test('无强制信号时始终放行', () {
    final gate = ForcedUpdateGate();
    gate.applyCompatibility(const CompatibilityStatus.none());
    expect(gate.phase, ForcedUpdatePhase.inactive);
    expect(gate.allowsCloudSync, isTrue);
    expect(gate.allowsBusinessWrites, isTrue);
  });

  test('空闲时收到强制信号立即锁定，并冻结同步与写入', () {
    final gate = ForcedUpdateGate();
    gate.applyFocusActive(false);
    final changed = gate.applyCompatibility(_forced());
    expect(changed, isTrue);
    expect(gate.phase, ForcedUpdatePhase.locked);
    expect(gate.trigger, ForcedUpdateTrigger.compatibility);
    expect(gate.allowsCloudSync, isFalse);
    expect(gate.allowsBusinessWrites, isFalse);
  });

  test('专注进行中收到强制信号：先冻结同步但不打断，结算后立即锁定', () {
    final gate = ForcedUpdateGate();
    gate.applyFocusActive(true);
    gate.applyCompatibility(_forced());
    expect(gate.phase, ForcedUpdatePhase.deferred);
    expect(gate.isLocked, isFalse);
    // 关键契约：同步立即冻结；当前专注要能自然结算，因此写入仍然放行。
    expect(gate.allowsCloudSync, isFalse);
    expect(gate.allowsBusinessWrites, isTrue);

    final changed = gate.applyFocusActive(false);
    expect(changed, isTrue);
    expect(gate.phase, ForcedUpdatePhase.locked);
    expect(gate.trigger, ForcedUpdateTrigger.focusSettled);
  });

  test('锁过之后再次开始专注也不能降回等待：强制锁保持住', () {
    final gate = ForcedUpdateGate();
    gate.applyFocusActive(true);
    gate.applyCompatibility(_forced());
    gate.applyFocusActive(false);
    expect(gate.isLocked, isTrue);
    gate.applyFocusActive(true);
    // 已经锁过：会话开始不撤销强制锁定，避免用专注绕过升级。
    expect(gate.isLocked, isTrue);
    expect(gate.allowsBusinessWrites, isFalse);
    gate.applyFocusActive(false);
    expect(gate.isLocked, isTrue);
  });

  test('信号消失（云端撤销/离线从未拿到）即恢复放行', () {
    final gate = ForcedUpdateGate();
    gate.applyCompatibility(_forced());
    expect(gate.isLocked, isTrue);
    final changed = gate.applyCompatibility(const CompatibilityStatus.none());
    expect(changed, isTrue);
    expect(gate.phase, ForcedUpdatePhase.inactive);
    expect(gate.allowsCloudSync, isTrue);
  });

  test('重复应用同一状态不触发变化通知', () {
    final gate = ForcedUpdateGate();
    gate.applyCompatibility(_forced());
    expect(gate.applyCompatibility(_forced()), isFalse);
    expect(gate.applyFocusActive(false), isFalse);
  });
}
