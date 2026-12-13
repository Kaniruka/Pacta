/// 强制更新锁定期间对业务写入的统一闸门。
///
/// 界面遮罩只能挡住可见交互；计时结算、国策检查点结算等后台路径仍会继续
/// 落库。仓储在决定性的写入入口查询同一个实例：等待专注结算的 deferred
/// 阶段仍放行当前流程自然收尾，只有真正锁住界面后才停写。
class BusinessWriteGate {
  const BusinessWriteGate(this._allowsWrites);

  final bool Function() _allowsWrites;

  bool get allowsWrites => _allowsWrites();

  /// 用户主动写入路径：锁定期间给出可读错误，而不是静默丢弃操作。
  void requireWritesAllowed() {
    if (!allowsWrites) throw const BusinessWritesFrozenException();
  }
}

/// 强制更新已锁定，业务写入被冻结。
class BusinessWritesFrozenException implements Exception {
  const BusinessWritesFrozenException();

  @override
  String toString() => '需要更新 Pacta 后才能继续记录新内容。';
}
