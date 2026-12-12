import 'dart:math' as math;

/// 一个可比较的应用版本号：`MAJOR.MINOR.PATCH[+BUILD]`。
///
/// 版本比较只关心三段数字；`+BUILD` 是发版序号，只用于展示与同号重发，
/// 不参与「谁更新」的判断。解析失败统一落到 [AppVersion.zero]，调用方因此
/// 不需要在每处都套 try/catch——读到一个坏版本号最多是「没发现更新」，绝不
/// 应该把用户卡在强制更新门里。
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.major, this.minor, this.patch, {this.build});

  /// 全部为零的版本：解析失败、未知远端版本时使用。
  static const AppVersion zero = AppVersion(0, 0, 0);

  final int major;
  final int minor;
  final int patch;
  final int? build;

  /// 解析 `1.2.3`、`1.2.3+8` 或带 `v` 前缀的 `v1.2.3`；无法解析时返回 null。
  static AppVersion? tryParse(String? source) {
    if (source == null) return null;
    var text = source.trim();
    if (text.isEmpty) return null;
    if (text.startsWith('v') || text.startsWith('V')) {
      text = text.substring(1);
    }
    final plus = text.indexOf('+');
    final core = plus < 0 ? text : text.substring(0, plus);
    final buildText = plus < 0 ? null : text.substring(plus + 1);
    final parts = core.split('.');
    if (parts.length != 3) return null;
    final major = _intOf(parts[0]);
    final minor = _intOf(parts[1]);
    final patch = _intOf(parts[2]);
    if (major == null || minor == null || patch == null) return null;
    int? build;
    if (buildText != null) {
      build = _intOf(buildText);
      if (build == null) return null;
    }
    return AppVersion(major, minor, patch, build: build);
  }

  /// 宽松解析：解析失败返回 [zero]，用于「不确定就放行」的边界。
  static AppVersion parseOrDefault(String? source) => tryParse(source) ?? zero;

  bool get isZero => major == 0 && minor == 0 && patch == 0;

  /// 只有三段数字的短版本，例如 `0.7.0`。
  String get short => '$major.$minor.$patch';

  /// 带发版序号的完整版本，例如 `0.7.0+9`；没有序号时等同 [short]。
  String get full => build == null ? short : '$short+$build';

  @override
  int compareTo(AppVersion other) {
    final byMajor = major.compareTo(other.major);
    if (byMajor != 0) return byMajor;
    final byMinor = minor.compareTo(other.minor);
    if (byMinor != 0) return byMinor;
    return patch.compareTo(other.patch);
  }

  bool operator <(AppVersion other) => compareTo(other) < 0;
  bool operator >(AppVersion other) => compareTo(other) > 0;

  /// 同号重发时 build 更大的视为更新：升级提示用得到，强制门不依赖它。
  bool isNewerBuildThan(AppVersion other) {
    final core = compareTo(other);
    if (core != 0) return core > 0;
    return (build ?? 0) > (other.build ?? 0);
  }

  static int? _intOf(String text) {
    if (text.isEmpty) return null;
    final value = int.tryParse(text);
    if (value == null || value < 0) return null;
    // 防御超长数字段：GitHub 标签不应出现，但解析不因脏数据溢出。
    return math.min(value, 1 << 30);
  }

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      major == other.major &&
      minor == other.minor &&
      patch == other.patch &&
      build == other.build;

  @override
  int get hashCode => Object.hash(major, minor, patch, build);

  @override
  String toString() => full;
}
