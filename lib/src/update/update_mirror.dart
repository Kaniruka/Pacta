import 'package:flutter/foundation.dart';

/// 下载源：GitHub 直连、内置加速镜像，或用户自定义镜像前缀。
enum UpdateMirrorKind { direct, builtin, custom }

/// 一个下载源设置。
///
/// 镜像只做前缀拼接：把 GitHub 原始下载地址整体接在前缀之后。第三方加速
/// 服务因此始终拿到完整地址，客户端也不需要理解每种服务的路径规则。
@immutable
class UpdateMirror {
  const UpdateMirror({
    required this.kind,
    required this.label,
    this.prefix = '',
  });

  final UpdateMirrorKind kind;

  /// 面向用户的名称，例如「GitHub 直连」。
  final String label;

  /// 自定义镜像前缀；直连与内置源在解析时使用自身前缀。
  final String prefix;

  static const UpdateMirror direct = UpdateMirror(
    kind: UpdateMirrorKind.direct,
    label: 'GitHub 直连',
  );

  /// 内置的国内加速镜像。顺序即默认尝试顺序。
  static const List<UpdateMirror> builtin = <UpdateMirror>[
    UpdateMirror(
      kind: UpdateMirrorKind.builtin,
      label: '加速镜像 1',
      prefix: 'https://ghfast.top/',
    ),
    UpdateMirror(
      kind: UpdateMirrorKind.builtin,
      label: '加速镜像 2',
      prefix: 'https://gh-proxy.com/',
    ),
    UpdateMirror(
      kind: UpdateMirrorKind.builtin,
      label: '加速镜像 3',
      prefix: 'https://ghproxy.net/',
    ),
  ];

  /// 默认下载源：直连。
  static const UpdateMirror defaultMirror = direct;

  /// 实际生效的前缀；直连返回空串。
  String get effectivePrefix {
    if (kind == UpdateMirrorKind.direct) return '';
    if (kind == UpdateMirrorKind.custom) {
      final trimmed = prefix.trim();
      if (trimmed.isEmpty) return '';
      return trimmed.endsWith('/') ? trimmed : '$trimmed/';
    }
    return prefix;
  }

  /// 把原始下载地址换成这个源的地址。
  Uri resolve(Uri original) {
    final prefix = effectivePrefix;
    if (prefix.isEmpty) return original;
    return Uri.parse('$prefix${original.toString()}');
  }

  /// 一个自定义前缀是否可用（空串等价于直连，不算自定义源）。
  bool get isUsableCustom =>
      kind != UpdateMirrorKind.custom || effectivePrefix.isNotEmpty;

  /// 用于持久化的稳定键。
  String get storageKey {
    switch (kind) {
      case UpdateMirrorKind.direct:
        return 'direct';
      case UpdateMirrorKind.builtin:
        return 'builtin:${builtin.indexOf(this)}';
      case UpdateMirrorKind.custom:
        return 'custom';
    }
  }

  /// 从持久化键恢复；未知键或越界索引回落到直连。
  static UpdateMirror fromStorage(String? key, {String customPrefix = ''}) {
    if (key == null || key.isEmpty || key == 'direct') return direct;
    if (key == 'custom') {
      final mirror = UpdateMirror(
        kind: UpdateMirrorKind.custom,
        label: '自定义镜像',
        prefix: customPrefix,
      );
      return mirror.isUsableCustom ? mirror : direct;
    }
    if (key.startsWith('builtin:')) {
      final index = int.tryParse(key.substring('builtin:'.length));
      if (index != null && index >= 0 && index < builtin.length) {
        return builtin[index];
      }
    }
    return direct;
  }

  @override
  bool operator ==(Object other) =>
      other is UpdateMirror &&
      kind == other.kind &&
      label == other.label &&
      effectivePrefix == other.effectivePrefix;

  @override
  int get hashCode => Object.hash(kind, label, effectivePrefix);

  @override
  String toString() => label;
}
