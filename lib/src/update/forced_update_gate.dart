import 'compatibility_policy.dart';

/// 强制更新门在某一刻的对外状态。
enum ForcedUpdatePhase {
  /// 未强制：一切照常。
  inactive,

  /// 已收到强制信号，但本机有未完成的专注/预约：先冻结同步，不打断当前会话。
  deferred,

  /// 强制生效：禁止业务写入与同步，只允许升级（或查看进度）。
  locked,
}

/// 一次状态迁移的出处，便于界面区分「刚被锁」与「仍在锁」。
enum ForcedUpdateTrigger { none, compatibility, focusSettled }

/// 强制更新门的状态机。
///
/// 输入只有两类事实：兼容性判定（是否要求升级）与专注活跃度（是否正在专注
/// 或预约倒计时）。输出决定界面是否锁定、以及之前冻结的同步何时恢复。
///
/// 规则：
/// - 无强制信号 → [ForcedUpdatePhase.inactive]；
/// - 有强制信号且专注活跃 → [ForcedUpdatePhase.deferred]：立即冻结同步，
///   但界面不打断当前会话，并放行当前流程的结算写入；
/// - 有强制信号且专注已结束 → [ForcedUpdatePhase.locked]：同步与业务写入
///   一并冻结；
/// - 信号消失（例如云端策略被撤回、离线从未拿到信号）→ 回到 inactive，
///   绝不因为「曾经强制过」而保持锁定。
class ForcedUpdateGate {
  ForcedUpdateGate();

  bool _forced = false;
  CompatibilityStatus _status = const CompatibilityStatus.none();
  bool _focusActive = false;
  ForcedUpdatePhase _phase = ForcedUpdatePhase.inactive;
  ForcedUpdateTrigger _trigger = ForcedUpdateTrigger.none;

  /// 本轮强制信号是否已经真正锁过界面；一旦锁过，后续会话开始也不能把它
  /// 降回「等待」，否则「先开个专注」就成了绕过强制更新的口子。信号消失时
  /// 复位。
  bool _lockedOnce = false;

  ForcedUpdatePhase get phase => _phase;
  ForcedUpdateTrigger get trigger => _trigger;
  CompatibilityStatus get status => _status;

  /// 是否允许云端同步与业务写入。
  ///
  /// 同步在 deferred 就冻结；业务写入只在真正锁住界面后冻结——deferred 的
  /// 存在意义就是让当前专注/预约不被中断地自然结算，结算本身也要落库。
  bool get allowsCloudSync => _phase == ForcedUpdatePhase.inactive;
  bool get allowsBusinessWrites => _phase != ForcedUpdatePhase.locked;

  /// 是否应展示强制更新界面（deferred 时展示一个不遮挡当前会话的提示）。
  bool get isLocked => _phase == ForcedUpdatePhase.locked;
  bool get isDeferred => _phase == ForcedUpdatePhase.deferred;

  /// 更新兼容性判定；返回状态是否发生变化（界面据此重建/通知）。
  bool applyCompatibility(CompatibilityStatus status) {
    _forced = status.isForced;
    _status = status;
    return _recompute();
  }

  /// 更新专注活跃度；会话结算后自动从 deferred 升级为 locked。
  bool applyFocusActive(bool active) {
    if (active == _focusActive) return false;
    _focusActive = active;
    return _recompute();
  }

  bool _recompute() {
    final previous = _phase;
    final previousTrigger = _trigger;
    if (!_forced) {
      _phase = ForcedUpdatePhase.inactive;
      _trigger = ForcedUpdateTrigger.none;
      _lockedOnce = false;
    } else if (_focusActive && !_lockedOnce) {
      _phase = ForcedUpdatePhase.deferred;
      _trigger = previous == ForcedUpdatePhase.deferred
          ? previousTrigger
          : ForcedUpdateTrigger.compatibility;
    } else {
      _phase = ForcedUpdatePhase.locked;
      // 从等待态结算过来才算「专注结束后锁定」；其余都是兼容性触发。
      _trigger = previous == ForcedUpdatePhase.deferred
          ? ForcedUpdateTrigger.focusSettled
          : ForcedUpdateTrigger.compatibility;
      _lockedOnce = true;
    }
    return _phase != previous || _trigger != previousTrigger;
  }
}
