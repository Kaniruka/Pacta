import 'dart:io';

/// 源码守卫共用的扫描工具。
String relativePath(File file) => file.path.replaceAll('\\', '/');
