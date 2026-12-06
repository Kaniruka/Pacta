/// 有效专注／有效投入的统一时长文案：满 10 分钟省略秒。
///
/// 数字与中文单位之间统一保留盘古空格：满 1 小时写 `1 小时 5 分` /
/// `2 小时`，满 10 分钟写 `25 分钟`，不足 10 分钟保留非零秒
/// （`3 分 20 秒`、`5 分钟`、`45 秒`、`0 分钟`），避免长记录被秒数噪音干扰。
String formatEffectiveDuration(int seconds) {
  final clamped = seconds < 0 ? 0 : seconds;
  final hours = clamped ~/ 3600;
  final minutes = (clamped % 3600) ~/ 60;
  final remainingSeconds = clamped % 60;
  if (hours > 0) {
    return minutes == 0 ? '$hours 小时' : '$hours 小时 $minutes 分';
  }
  if (minutes >= 10) {
    return '$minutes 分钟';
  }
  if (minutes > 0) {
    return remainingSeconds > 0
        ? '$minutes 分 $remainingSeconds 秒'
        : '$minutes 分钟';
  }
  return remainingSeconds > 0 ? '$remainingSeconds 秒' : '0 分钟';
}

/// 秒级精确时长文案：仅用于专注时钟核对页等需要逐秒核验漂移的场景。
String formatExactEffectiveDuration(int seconds) {
  final clamped = seconds < 0 ? 0 : seconds;
  final hours = clamped ~/ 3600;
  final minutes = (clamped % 3600) ~/ 60;
  final remainingSeconds = clamped % 60;
  final paddedMinutes = minutes.toString().padLeft(2, '0');
  final paddedSeconds = remainingSeconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours 小时 $paddedMinutes 分 $paddedSeconds 秒';
  }
  return '$minutes 分 $paddedSeconds 秒';
}

/// 《选择任务》卡片副标题用的紧凑专注进度：满 10 分钟自动省略秒，整分省 `00 秒`。
String formatCompactFocusDuration(int seconds) {
  final clamped = seconds < 0 ? 0 : seconds;
  final hours = clamped ~/ 3600;
  final minutes = (clamped % 3600) ~/ 60;
  final remainingSeconds = clamped % 60;
  if (hours > 0) {
    return minutes > 0 ? '$hours 小时 $minutes 分' : '$hours 小时';
  }
  if (minutes >= 10) {
    return '$minutes 分';
  }
  if (minutes > 0) {
    return remainingSeconds > 0
        ? '$minutes 分 $remainingSeconds 秒'
        : '$minutes 分';
  }
  return remainingSeconds > 0 ? '$remainingSeconds 秒' : '0 分';
}

/// 《选择任务》卡片副标题用的预计时长：满 60 分钟自动换算成小时与分。
///
/// `60` → `1 小时`、`90` → `1 小时 30 分`、`2880` → `48 小时`、
/// `25` → `25 分钟`。不足一小时保留分钟，读起来仍是完整的时长而不是裸数字。
String formatCompactEstimateMinutes(int minutes) {
  final clamped = minutes < 0 ? 0 : minutes;
  final hours = clamped ~/ 60;
  final remainingMinutes = clamped % 60;
  if (hours == 0) return '$remainingMinutes 分钟';
  return remainingMinutes == 0 ? '$hours 小时' : '$hours 小时 $remainingMinutes 分';
}
