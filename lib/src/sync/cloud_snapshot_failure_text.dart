import '../ui/pacta_error_text.dart';

/// 云快照失败的用户可见文案。
///
/// [CloudSnapshotRepository] 用英文 `StateError` 表达内部校验（快照不存在、
/// 表集合不合法、某列值类型异常）。这些是实现细节，不直接摊到屏上：常见
/// 几种换成可继续操作的中文；其余仍先经 [formatUserError] 脱敏（PostgREST、
/// socket 等会换成统一中文），最后仍只剩英文时给通用提示。
String cloudSnapshotFailureText(Object error) {
  if (error is StateError) {
    final message = error.message.trim();
    final lower = message.toLowerCase();
    if (lower.contains('cloud snapshot does not exist')) {
      return '云端快照已不存在，请重新上传本机数据。';
    }
    if (lower.contains('snapshot table set is invalid')) {
      return '云端快照的数据结构不受支持，请重新上传本机数据。';
    }
    if (lower.contains('invalid value type')) {
      return '云端快照中有字段的值类型无法识别，请重新上传本机数据。';
    }
  }
  final formatted = formatUserError(error);
  return _containsChinese(formatted) ? formatted : '请检查网络与登录状态。';
}

bool _containsChinese(String text) => RegExp(r'[一-鿿]').hasMatch(text);
