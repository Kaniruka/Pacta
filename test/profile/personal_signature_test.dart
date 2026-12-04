import 'package:characters/characters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/profile/avatar_image.dart';

/// C13：个性签名的归一化与长度校验。
///
/// 这里的规则必须与服务端 `save_profile_account` 的
/// `regexp_replace(p_personal_signature, '\s+', ' ', 'g')` + `btrim` 逐字一致。
/// 如果两边折叠规则不同，用户会看到「本地输入的样子」和「云端存下的样子」
/// 不是同一串文字，而客户端的 60 字素上限也会和服务端的 240 字符上限错位。
void main() {
  group('normalizePersonalSignature', () {
    test('换行折叠成单个空格', () {
      expect(normalizePersonalSignature('第一行\n第二行'), '第一行 第二行');
      expect(normalizePersonalSignature('第一行\r\n第二行'), '第一行 第二行');
      expect(normalizePersonalSignature('第一行\n\n\n第二行'), '第一行 第二行');
    });

    test('连续空白折叠成单个空格', () {
      expect(normalizePersonalSignature('a    b'), 'a b');
      expect(normalizePersonalSignature('a\t\tb'), 'a b');
      expect(normalizePersonalSignature('a \n\t b'), 'a b');
    });

    test('去首尾空白', () {
      expect(normalizePersonalSignature('  每天读十页  '), '每天读十页');
      expect(normalizePersonalSignature('\n每天读十页\n'), '每天读十页');
    });

    test('纯空白归一化为空字符串', () {
      expect(normalizePersonalSignature('    '), '');
      expect(normalizePersonalSignature('\n\t\r '), '');
    });

    test('空字符串保持为空', () {
      expect(normalizePersonalSignature(''), '');
    });

    test('归一化是幂等的', () {
      const raw = '  第一行\n\n  第二行   第三段  ';
      final once = normalizePersonalSignature(raw);
      expect(normalizePersonalSignature(once), once);
      expect(once, '第一行 第二行 第三段');
    });

    test('不改动普通字符与标点', () {
      expect(normalizePersonalSignature('每天进步 1%！'), '每天进步 1%！');
    });
  });

  group('validatePersonalSignature', () {
    test('空签名通过并返回空字符串', () {
      expect(validatePersonalSignature(''), '');
      expect(validatePersonalSignature('   '), '');
    });

    test('恰好 60 个字素通过', () {
      expect(validatePersonalSignature('字' * 60), '字' * 60);
    });

    test('61 个字素被拒绝', () {
      expect(
        () => validatePersonalSignature('字' * 61),
        throwsA(
          isA<AvatarValidationException>().having(
            (error) => error.message,
            'message',
            contains('60'),
          ),
        ),
      );
    });

    test('长度按字素而不是 UTF-16 码元计算', () {
      // 单个组合 emoji：多个码点、一个字素。60 个这样的 emoji 应通过。
      const emoji = '👨‍👩‍👧‍👦';
      expect(emoji.length, greaterThan(1), reason: '这是多码点字素');
      expect(
        validatePersonalSignature(emoji * 60),
        emoji * 60,
        reason: '按字素计数，60 个家庭 emoji 仍在预算内',
      );
      expect(
        () => validatePersonalSignature(emoji * 61),
        throwsA(isA<AvatarValidationException>()),
      );
    });

    test('归一化发生在计数之前', () {
      // 换行会折叠成一个空格，所以 30 + 30 个字归一化后是 61 个字素
      // （中间多一个空格），刚好越过 60 的上限。这条用例说明「先折叠再计数」
      // 而不是「先按原始文本计数」：原始文本 60 个字 + 1 个换行同样会被拒。
      final raw = '${'字' * 30}\n${'字' * 30}';
      expect(
        () => validatePersonalSignature(raw),
        throwsA(isA<AvatarValidationException>()),
        reason: '折叠后中间留一个空格，共 61 字素',
      );
      // 29 + 30 折叠成 60 字素，正好通过。
      final fitting = '${'字' * 29}\n${'字' * 30}';
      expect(validatePersonalSignature(fitting).characters.length, 60);
      // 首尾空白不占预算。
      expect(validatePersonalSignature('   ${'字' * 60}   '), '字' * 60);
    });

    test('归一化后超限仍被拒绝', () {
      final raw = '${'字' * 40}\n${'字' * 30}';
      expect(
        () => validatePersonalSignature(raw),
        throwsA(isA<AvatarValidationException>()),
        reason: '折叠空白后仍有 71 个字，必须拒绝',
      );
    });

    test('60 个字素的最坏 UTF-8 展开不超过服务端 240 字符上限', () {
      // 服务端按 char_length 计；每个字素的 UTF-8 文本不超过 4 个字符时，
      // 60 字素 ≤ 240 字符，两端的边界才互相兜得住。
      const worstCase = '𐍈'; // U+10348，UTF-16 里是 2 个码元，1 个字素
      final accepted = validatePersonalSignature(worstCase * 60);
      expect(accepted.runes.length, 60);
      expect(accepted.characters.length, 60);
      expect(
        accepted.characters.length * 4,
        lessThanOrEqualTo(240),
        reason: '服务端 240 字符上限必须覆盖客户端 60 字素上限',
      );
    });
  });
}
