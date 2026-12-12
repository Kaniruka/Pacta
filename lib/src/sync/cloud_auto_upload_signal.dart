/// 自动上传的三条独立触发通道（ADR 0013 / R3）。
///
/// 每个通道对应一个本机开关；业务仓储只在用户操作真正落库后向
/// [CloudAutoUploadSignalBus] 报告一次意图，后台写入（专注时钟心跳、
/// 日历浏览时的重复日程懒物化、备份恢复、云端下载与重置记录）不报告。
enum CloudAutoUploadScope {
  /// 计划、日程与随手记变动。
  planScheduleNotes,

  /// 专注 / 预约结算完成。
  focusAppointmentSettlement,

  /// 国策变动：每日确认、卡片/国策组结构编辑与失败回顾。
  nationalFocus,
}

/// 业务层向自动上传协调器报告一次待上传意图的同步回调。
typedef CloudAutoUploadSignal = void Function(CloudAutoUploadScope scope);

/// 应用组合层持有的信号总线。
///
/// 仓储在构造时拿到总线；协调器由 Provider 惰性创建，创建时把
/// `CloudAutoUploadCoordinator.enqueue` 绑为唯一目标，销毁时按身份解绑，
/// 因此没有协调器时（未登录、未配置云端、测试替身）信号安全丢弃。
class CloudAutoUploadSignalBus {
  CloudAutoUploadSignal? _target;

  bool get hasTarget => _target != null;

  void bind(CloudAutoUploadSignal target) {
    _target = target;
  }

  /// 只解绑仍然指向 [target] 的绑定，避免旧协调器的晚到销毁摘掉新绑定。
  void unbind(CloudAutoUploadSignal target) {
    if (_target == target) _target = null;
  }

  void notify(CloudAutoUploadScope scope) {
    _target?.call(scope);
  }
}
