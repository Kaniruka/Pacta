import 'package:flutter/material.dart';

import '../theme/pacta_surfaces.dart';

/// 嵌在纯白卡片里的表单输入框：高对比可写表面 + 12dp 描边 + 主色聚焦。
///
/// 可编辑输入框必须与只读配置预览块（`surfaceContainerLow` 凹陷底）区分开：
/// 默认用卡片白底与 `outline` 描边，聚焦切主色，禁用态退到
/// `surfaceContainerHigh` 灰底与低对比 `outlineVariant`，让"能写"与"只读"
/// 在亮暗主题下都能一眼分辨。
///
/// [helperMaxLines] 默认给 3 行：容错项数这类说明句在 360–411dp 窄屏上会折成
/// 两行，沿用框架默认的 1 行就会把后半句截成省略号，用户只看到半条规则。
InputDecoration pactaCardInputDecoration(
  BuildContext context, {
  String? labelText,
  String? hintText,
  String? helperText,
  String? errorText,
  int? errorMaxLines,
  bool alignLabelWithHint = false,
  int? helperMaxLines = 3,
  EdgeInsetsGeometry? contentPadding,
  bool? isDense,
  bool enabled = true,
  String? counterText,
  Widget? suffixIcon,
}) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final fillColor = enabled
      ? PactaSurfaces.cardFor(theme.brightness)
      : colors.surfaceContainerHigh;
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: colors.outline),
  );
  return InputDecoration(
    labelText: labelText,
    hintText: hintText,
    helperText: helperText,
    errorText: errorText,
    errorMaxLines: errorMaxLines,
    helperMaxLines: helperMaxLines,
    alignLabelWithHint: alignLabelWithHint,
    contentPadding: contentPadding,
    isDense: isDense,
    filled: true,
    fillColor: fillColor,
    border: border,
    enabledBorder: border,
    disabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: colors.outlineVariant),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: colors.primary, width: 1.5),
    ),
    counterText: counterText,
    suffixIcon: suffixIcon,
  );
}
