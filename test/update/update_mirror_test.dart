import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/update_mirror.dart';

void main() {
  final asset = Uri.parse(
    'https://github.com/Kaniruka/Pacta/releases/download/v0.7.0/Pacta.apk',
  );

  test('直连使用原始地址', () {
    expect(UpdateMirror.direct.resolve(asset), asset);
    expect(UpdateMirror.direct.effectivePrefix, isEmpty);
  });

  test('内置镜像整体前置原始地址', () {
    final mirror = UpdateMirror.builtin.first;
    final resolved = mirror.resolve(asset).toString();
    expect(resolved, '${mirror.prefix}$asset');
    expect(resolved.startsWith('https://'), isTrue);
    expect(resolved.endsWith('Pacta.apk'), isTrue);
  });

  test('自定义前缀自动补斜杠；空前缀等价直连', () {
    final custom = UpdateMirror(
      kind: UpdateMirrorKind.custom,
      label: '自定义镜像',
      prefix: 'https://mirror.example',
    );
    expect(custom.effectivePrefix, 'https://mirror.example/');
    expect(custom.resolve(asset).toString(), 'https://mirror.example/$asset');

    final blank = UpdateMirror(
      kind: UpdateMirrorKind.custom,
      label: '自定义镜像',
      prefix: '   ',
    );
    expect(blank.isUsableCustom, isFalse);
    expect(blank.resolve(asset), asset);
  });

  test('持久化键往返', () {
    expect(UpdateMirror.fromStorage('direct'), UpdateMirror.direct);
    expect(
      UpdateMirror.fromStorage(UpdateMirror.builtin[1].storageKey),
      UpdateMirror.builtin[1],
    );
    final restored = UpdateMirror.fromStorage(
      'custom',
      customPrefix: 'https://m.test',
    );
    expect(restored.kind, UpdateMirrorKind.custom);
    expect(restored.resolve(asset).toString(), 'https://m.test/$asset');
    // 自定义前缀丢失时回落直连，绝不拼出空前缀的坏地址。
    expect(
      UpdateMirror.fromStorage('custom', customPrefix: ''),
      UpdateMirror.direct,
    );
    expect(UpdateMirror.fromStorage('garbage'), UpdateMirror.direct);
    expect(UpdateMirror.fromStorage('builtin:99'), UpdateMirror.direct);
  });
}
