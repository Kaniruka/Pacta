import 'package:timezone/timezone.dart' as timezone;

import '../focus/focus_time_zones.dart';

/// 全站统一的日期/时间/钟表文本。
///
/// 只负责格式，不解释业务时区：调用方传入的 [DateTime] 一律先转本地时区
/// （`toLocal()`），因此同一时刻在计划、任务、看板与专注页显示一致。
String formatPactaDateTime(DateTime value) {
  final local = value.toLocal();
  return '${local.year}-${_two(local.month)}-${_two(local.day)} '
      '${_two(local.hour)}:${_two(local.minute)}';
}

/// 按账号显示时区格式化的日期时间；时区无效时退回本机时区。
///
/// 只影响显示，不改变任何结算或存储语义：账号时区决定的只是这一串字符。
String formatPactaDateTimeInZone(DateTime value, {String? timeZoneId}) {
  final local = _inZone(value, timeZoneId);
  return '${local.year}-${_two(local.month)}-${_two(local.day)} '
      '${_two(local.hour)}:${_two(local.minute)}';
}

/// 按账号显示时区格式化的 `HH:mm`；时区无效时退回本机时区。
String formatPactaTimeInZone(DateTime value, {String? timeZoneId}) {
  final local = _inZone(value, timeZoneId);
  return '${_two(local.hour)}:${_two(local.minute)}';
}

String formatPactaDateTimeSeconds(DateTime value, {String? timeZoneId}) {
  final local = _inZone(value, timeZoneId);
  return '${local.year}-${_two(local.month)}-${_two(local.day)} '
      '${_two(local.hour)}:${_two(local.minute)}:${_two(local.second)}';
}

String formatPactaDate(DateTime value) {
  final local = value.toLocal();
  return '${local.year}-${_two(local.month)}-${_two(local.day)}';
}

/// 中文月日：`12月2日`。数字与「月 / 日」之间不留空格，短日期在卡片、
/// 分区标题与日历中保持紧凑（与 `2026-12-02` 这类技术格式区分）。
String formatPactaChineseMonthDay(DateTime value) =>
    '${value.month}月${value.day}日';

/// 中文年月：`2026年12月`。用于月历切换栏与按月汇总标题。
String formatPactaChineseYearMonth(DateTime value) =>
    '${value.year}年${value.month}月';

String formatPactaMonthDayTime(DateTime value, {String? timeZoneId}) {
  final local = _inZone(value, timeZoneId);
  return '${_two(local.month)}-${_two(local.day)} '
      '${_two(local.hour)}:${_two(local.minute)}';
}

/// 倒计时/准备时长：`MM:SS`，不足两位补零；负数按 0 处理。
String formatPactaClock(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  return '${_two(safe ~/ 60)}:${_two(safe % 60)}';
}

/// 过去时刻的中文相对时间（如 `刚刚`、`5 分钟前`、`3 小时前`、`4 天前`）。
///
/// 超过 30 天后回落到简洁日期（同年 `M月d日`，跨年 `yyyy-MM-dd`），
/// 避免在摘要行堆砌精确到秒的完整时间戳。
String formatPactaRelativePast(
  DateTime value, {
  DateTime? now,
  String? timeZoneId,
}) {
  final reference = now ?? DateTime.now();
  final diff = reference.difference(value);
  if (diff.isNegative || diff.inSeconds < 60) return '刚刚';
  if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
  if (diff.inHours < 24) return '${diff.inHours} 小时前';
  if (diff.inDays < 30) return '${diff.inDays} 天前';
  final localValue = _inZone(value, timeZoneId);
  final localNow = _inZone(reference, timeZoneId);
  if (localValue.year == localNow.year) {
    return formatPactaChineseMonthDay(localValue);
  }
  return '${localValue.year}-${_two(localValue.month)}-${_two(localValue.day)}';
}

/// 未来剩余时长的自然中文写法（如 `7 天 18 小时后`、`18 小时 16 分钟后`、`45 分钟后`）。
///
/// 高位量级足够大时自动省略低位与秒：满 30 天只显天，满 1 天显天+小时，
/// 满 1 小时显小时+分钟，满 1 分钟只显分钟，不足 1 分钟显秒。
String formatPactaCompactRemaining(Duration remaining) {
  final totalSeconds = remaining.inSeconds;
  if (totalSeconds <= 0) return '已到期';
  final days = totalSeconds ~/ 86400;
  final hours = (totalSeconds % 86400) ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (days >= 30) return '$days 天后';
  if (days > 0) return hours > 0 ? '$days 天 $hours 小时后' : '$days 天后';
  if (hours > 0) return minutes > 0 ? '$hours 小时 $minutes 分钟后' : '$hours 小时后';
  if (minutes > 0) return '$minutes 分钟后';
  return '$seconds 秒后';
}

DateTime _inZone(DateTime value, String? timeZoneId) {
  if (timeZoneId != null && FocusTimeZones.contains(timeZoneId)) {
    return timezone.TZDateTime.from(
      value.toUtc(),
      FocusTimeZones.location(timeZoneId),
    );
  }
  return value.toLocal();
}

String _two(int value) => value.toString().padLeft(2, '0');
