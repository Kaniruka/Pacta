/// 领域层共用的日期键校验：`YYYY-MM-DD` 且必须是真实存在的日历日。
///
/// 随手记与国策点亮日志都以账号显示时区的公民日作键，写入与区间查询前
/// 用同一条规则拒绝非法形状与溢出日期（如 `2026-02-30` 不能被
/// `DateTime` 顺移成另一天）。失败抛出 [ArgumentError]，错误文案面向用户。
void requirePactaDateKey(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    throw ArgumentError('日期必须是 YYYY-MM-DD。');
  }
  // 正则只校验形状；溢出的日历日（2026-02-30）必须整体拒绝，不能被
  // DateTime 顺移成另一天。
  final parsed = DateTime.tryParse('${value}T00:00:00Z');
  if (parsed == null ||
      parsed.year != int.parse(value.substring(0, 4)) ||
      parsed.month != int.parse(value.substring(5, 7)) ||
      parsed.day != int.parse(value.substring(8, 10)) ||
      parsed.year < 1) {
    throw ArgumentError('日期必须是真实存在的日历日。');
  }
}
