import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/update/app_version.dart';

void main() {
  test('解析短版本、发版序号与 v 前缀', () {
    expect(AppVersion.tryParse('0.7.0'), const AppVersion(0, 7, 0));
    expect(AppVersion.tryParse('v1.2.3'), const AppVersion(1, 2, 3));
    expect(AppVersion.tryParse('1.2.3+8'), const AppVersion(1, 2, 3, build: 8));
    expect(
      AppVersion.tryParse(' V2.0.10+13 '),
      const AppVersion(2, 0, 10, build: 13),
    );
  });

  test('坏输入返回 null，宽松解析落到零版本', () {
    for (final input in <String?>[
      null,
      '',
      '1.2',
      '1.2.3.4',
      'x.y.z',
      '1.2.3+',
    ]) {
      expect(AppVersion.tryParse(input), isNull, reason: '$input');
    }
    expect(AppVersion.parseOrDefault('not-a-version'), AppVersion.zero);
    expect(AppVersion.zero.isZero, isTrue);
  });

  test('比较只按三段数字，发版序号不参与排序', () {
    expect(
      AppVersion.parseOrDefault('0.7.0') > AppVersion.parseOrDefault('0.6.1'),
      isTrue,
    );
    expect(
      AppVersion.parseOrDefault('1.0.0') < AppVersion.parseOrDefault('1.0.1'),
      isTrue,
    );
    expect(
      AppVersion.parseOrDefault('0.7.0+2')
          .compareTo(AppVersion.parseOrDefault('0.7.0+9')),
      0,
    );
  });

  test('同号重发用 build 判断更新', () {
    expect(
      AppVersion.parseOrDefault('0.7.0+9')
          .isNewerBuildThan(AppVersion.parseOrDefault('0.7.0+8')),
      isTrue,
    );
    expect(
      AppVersion.parseOrDefault('0.7.0+8')
          .isNewerBuildThan(AppVersion.parseOrDefault('0.7.0+9')),
      isFalse,
    );
    expect(
      AppVersion.parseOrDefault('0.8.0')
          .isNewerBuildThan(AppVersion.parseOrDefault('0.7.0+99')),
      isTrue,
    );
  });

  test('展示串保留发版序号', () {
    expect(const AppVersion(0, 7, 0).short, '0.7.0');
    expect(const AppVersion(0, 7, 0, build: 9).full, '0.7.0+9');
  });
}
