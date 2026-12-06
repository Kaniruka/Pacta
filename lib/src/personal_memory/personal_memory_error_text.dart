import 'personal_memory_repository.dart';

/// 个人记忆访问类错误（42501 / PT403 / 22023）的共享中文文案。
///
/// 访问码到文案的映射只在 App 端维护这一份；调用点用可选覆盖保留操作特定
/// 措辞（例如历史版本把 22023 解释为「已不在最近 15 版」）。返回 null 表示
/// 该代码不属于这三种访问错误，调用方继续走通用错误格式。
String? personalMemoryAccessErrorText(
  PersonalMemoryAccessError error, {
  String? accountText,
  String? invalidArgumentText,
}) => switch (error.code) {
  '42501' => accountText ?? '当前账号状态不允许修改个人记忆，请重新登录后重试。',
  'PT403' => '该操作的记忆权限不足，请检查连接设置后重试。',
  '22023' => invalidArgumentText ?? '内容不符合个人记忆的格式要求，请检查长度与必填项。',
  _ => null,
};
