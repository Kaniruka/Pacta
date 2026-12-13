import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/dart_guardrails/rules.dart';

List<GuardrailViolation> _uiViolations(
  String source, {
  String path = 'lib/src/sample/demo.dart',
}) {
  final parsed = parseString(content: source, throwIfDiagnostics: false);
  return checkProductionUiAst(
    path: path,
    unit: parsed.unit,
    lineInfo: parsed.lineInfo,
  );
}

List<GuardrailViolation> _ignoreViolations(
  String source, {
  Set<String> allowedRules = const <String>{},
}) {
  final parsed = parseString(content: source, throwIfDiagnostics: false);
  return checkDisallowedIgnores(
    path: 'lib/src/sample/demo.dart',
    unit: parsed.unit,
    lineInfo: parsed.lineInfo,
    allowedRules: allowedRules,
  );
}

List<GuardrailViolation> _skipViolations(
  String source, {
  Set<String> allowedSkipExpressions = const <String>{},
}) {
  final parsed = parseString(content: source, throwIfDiagnostics: false);
  return checkDisallowedTestSkips(
    path: 'test/sample/demo_test.dart',
    unit: parsed.unit,
    lineInfo: parsed.lineInfo,
    allowedSkipExpressions: allowedSkipExpressions,
  );
}

List<GuardrailViolation> _artifactViolations(
  String source, {
  String path = 'lib/src/sample/demo.dart',
}) => checkRemovedArtifacts(path: path, source: source);

void main() {
  group('UI AST guardrails positive & negative self-tests', () {
    test('Icon.size rejects raw numbers and accepts PactaIconSizes', () {
      final bad = _uiViolations('final w = Icon(Icons.add, size: 18);');
      expect(bad.map((v) => v.rule), ['icon_size']);

      final good = _uiViolations(
        'final w = Icon(Icons.add, size: PactaIconSizes.sm);',
      );
      expect(good, isEmpty);
    });

    test('bare fontSize rejects raw values except today label whitelist', () {
      final bad = _uiViolations('const s = TextStyle(fontSize: 14);');
      expect(bad.map((v) => v.rule), ['bare_font_size']);

      final whitelisted = _uiViolations(
        'const s = TextStyle(fontSize: 10);',
        path: 'lib/src/ui/pacta_calendar_day_cell.dart',
      );
      expect(whitelisted, isEmpty);
    });

    test(
      'Scaffold.body Center > SingleChildScrollView detects SafeArea wrap',
      () {
        const bad = '''
Widget demo() => Scaffold(
  body: SafeArea(child: Center(child: SingleChildScrollView(child: Text('x')))),
);
''';
        const good = '''
Widget demo() => Scaffold(
  body: Align(alignment: Alignment.topCenter, child: SingleChildScrollView(child: Text('x'))),
);
''';
        expect(_uiViolations(bad).map((v) => v.rule), ['centered_scroll_view']);
        expect(_uiViolations(good), isEmpty);
        expect(
          _uiViolations(bad, path: 'lib/src/auth/auth_screen.dart'),
          isEmpty,
        );
      },
    );

    test('MenuItemButton rejects textTheme override inside subtree', () {
      const bad = '''
Widget demo(BuildContext c) => MenuItemButton(
  child: Text('删除', style: Theme.of(c).textTheme.bodyLarge),
);
''';
      const good = '''
Widget demo(BuildContext c) => MenuItemButton(child: Text('删除'));
''';
      expect(_uiViolations(bad).map((v) => v.rule), ['menu_text_theme']);
      expect(_uiViolations(good), isEmpty);
    });

    test('bare PopupMenuButton AST guard ignores comments and strings', () {
      const source = '''
// PopupMenuButton(itemBuilder: (_) => [])
const label = 'PopupMenuButton()';
final ok = PactaPopupMenuButton(items: const []);
final bad1 = PopupMenuButton<int>(itemBuilder: (_) => const []);
final bad2 = material.PopupMenuButton<int>(itemBuilder: (_) => const []);
''';
      final found = _uiViolations(source);
      expect(found.map((v) => v.rule), [
        'bare_popup_menu_button',
        'bare_popup_menu_button',
      ]);
      expect(found.map((v) => v.line), [4, 5]);
    });

    test('bare ExpansionTile AST guard allows only PactaDisclosureSection', () {
      const source = '''
// ExpansionTile(title: Text('comment'))
const text = 'ExpansionTile()';
final a = ExpansionTile(title: Text('a'));
final b = const ExpansionTile(title: Text('b'));
''';
      expect(_uiViolations(source).map((v) => v.rule), [
        'bare_expansion_tile',
        'bare_expansion_tile',
      ]);
      expect(
        _uiViolations(source, path: 'lib/src/ui/pacta_disclosure_section.dart'),
        isEmpty,
      );
    });

    test('bare OutlineInputBorder() AST guard ignores comments and configured calls', () {
      const source = '''
// OutlineInputBorder()
const doc = 'OutlineInputBorder()';
final bad1 = OutlineInputBorder();
final bad2 = const OutlineInputBorder();
final good = OutlineInputBorder(borderRadius: BorderRadius.circular(12));
''';
      final found = _uiViolations(source);
      expect(found.map((v) => v.rule), [
        'bare_outline_input_border',
        'bare_outline_input_border',
      ]);
      expect(found.map((v) => v.line), [3, 4]);
    });

    test('Tooltip guard catches duplicate text, expression duplicate, and nested Tooltip', () {
      const dup = "final w = Tooltip(message: '保存', child: Text('保存'));";
      const exprDup =
          'Widget w(dynamic d) => Tooltip(message: d.label, child: Text(d.label));';
      const nested =
          "final w = Tooltip(message: '外', child: IconButton(tooltip: '内', onPressed: null, icon: Icon(Icons.add)));";
      const clean =
          "final w = Tooltip(message: '说明', child: Icon(Icons.info_outline));";
      expect(_uiViolations(dup).map((v) => v.rule), ['tooltip_duplicate']);
      expect(_uiViolations(exprDup).map((v) => v.rule), ['tooltip_duplicate']);
      expect(_uiViolations(nested).map((v) => v.rule), ['tooltip_nested']);
      expect(_uiViolations(clean), isEmpty);
    });

    test('forbidden user jargon rejects Release 页面 and JSON 数组 in strings', () {
      const bad = "const a = '请前往 Release 页面'; const b = '请输入 JSON 数组';";
      const good = "const a = '请前往下载页面'; const b = '请输入有效列表';";
      expect(_uiViolations(bad).map((v) => v.rule), [
        'forbidden_user_jargon',
        'forbidden_user_jargon',
      ]);
      expect(_uiViolations(good), isEmpty);
    });

    test('app shell forbids reintroducing BoardPage', () {
      expect(
        _artifactViolations(
          'const x = BoardPage;',
          path: 'lib/src/app/app_shell.dart',
        ).map((v) => v.rule),
        ['removed_board_in_shell'],
      );
      expect(
        _artifactViolations(
          'const x = BoardPage;',
          path: 'lib/src/board/board_page.dart',
        ),
        isEmpty,
      );
    });

    test('middot, showTimePicker, and scroll-controlled sheet guards work', () {
      const bad = '''
const s = '今天 · 1 项';
Future<void> run(BuildContext context) async {
  await showTimePicker(context: context, initialTime: TimeOfDay.now());
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const SizedBox(),
  );
}
''';
      final rules = _uiViolations(bad).map((v) => v.rule).toList();
      expect(rules, [
        'middot_literal',
        'bare_show_time_picker',
        'bare_show_modal_bottom_sheet',
      ]);

      const goodSheet = '''
Future<void> run(BuildContext context) => showPactaModalSheet<void>(
  context: context,
  builder: (_) => const SizedBox(),
);
''';
      expect(_uiViolations(goodSheet), isEmpty);

      expect(
        _uiViolations(
          bad,
          path: 'lib/src/ui/pacta_modal_sheet.dart',
        ).map((v) => v.rule),
        [
          'middot_literal',
          'bare_show_time_picker',
          'scroll_controlled_sheet_safe_area',
        ],
      );
      const goodHelperSheet = '''
Future<void> run(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => const SizedBox(),
);
''';
      expect(
        _uiViolations(
          goodHelperSheet,
          path: 'lib/src/ui/pacta_modal_sheet.dart',
        ),
        isEmpty,
      );
    });

    test('Chinese typography guard catches spaced dates, half-width parens, unspaced units', () {
      const bad =
          "const a = '12 月 2 日'; const b = '置顶目标 (2)'; const c = '25分钟';";
      const good = "const a = '12月2日'; const b = '置顶目标（2）'; const c = '25 分钟';";
      expect(_uiViolations(bad).map((v) => v.rule), [
        'chinese_typography_date',
        'chinese_typography_paren',
        'chinese_typography_unit',
      ]);
      expect(_uiViolations(good), isEmpty);
      expect(
        _uiViolations(
          "const c = '<30分';",
          path: 'lib/src/ui/pacta_focus_heat_legend.dart',
        ),
        isEmpty,
      );
    });

    test('Kotlin middot check ignores comments and flags code lines', () {
      const kt = '// 示例 · 注释\nval title = "专注 · 进行中"\n';
      final found = checkKotlinMiddot(path: 'Demo.kt', source: kt);
      expect(found, hasLength(1));
      expect(found.single.line, 2);
    });
  });

  group('Test integrity & ratcheting file-length guardrails', () {
    test(
      'ignore check inspects real comments including EOF, ignores strings',
      () {
        const source = '''
// ignore: directives_ordering
const s = '// ignore: unused_import';
/* ignore_for_file: avoid_print, unused_element */
void main() {}
// ignore: unnecessary_cast
''';
        final zeroTolerance = _ignoreViolations(source);
        expect(zeroTolerance.map((v) => '${v.line} ${v.detail}'), [
          '1 ignore: directives_ordering',
          '3 ignore_for_file: avoid_print',
          '3 ignore_for_file: unused_element',
          '5 ignore: unnecessary_cast',
        ]);

        final testMode = _ignoreViolations(
          source,
          allowedRules: const <String>{'avoid_print'},
        );
        expect(testMode.map((v) => '${v.line} ${v.detail}'), [
          '1 ignore: directives_ordering',
          '3 ignore_for_file: unused_element',
          '5 ignore: unnecessary_cast',
        ]);
      },
    );

    test('skip check allows configured expressions and flags others', () {
      const source = '''
const example = 'test("x", () {}, skip: true)';
void main() {
  test('gated', () {}, skip: !Platform.isWindows);
  testWidgets('bad', (t) async {}, skip: true);
  group('bad2', () {}, skip: 'flaky');
}
''';
      final found = _skipViolations(source);
      expect(found.map((v) => '${v.line} ${v.detail}'), [
        '3 skip: !Platform.isWindows',
        '4 skip: true',
        "5 skip: 'flaky'",
      ]);

      // An allowed expression list still exempts exactly that spelling.
      expect(
        _skipViolations(
          source,
          allowedSkipExpressions: const <String>{'!Platform.isWindows'},
        ).map((v) => '${v.line} ${v.detail}'),
        ['4 skip: true', "5 skip: 'flaky'"],
      );
    });

    test(
      'ratcheting file-length ceiling blocks growth and stale baselines',
      () {
        const baseline = <String, int>{
          'lib/src/big.dart': 900,
          'lib/src/shrunk.dart': 750,
          'lib/src/deleted.dart': 700,
        };
        expect(
          checkFileLength(
            path: 'lib/src/new_file.dart',
            lineCount: 601,
            defaultMaxLines: 600,
            baselineMaxLines: baseline,
          )?.rule,
          'file_length',
        );
        expect(
          checkFileLength(
            path: 'lib/src/big.dart',
            lineCount: 900,
            defaultMaxLines: 600,
            baselineMaxLines: baseline,
          ),
          isNull,
        );
        expect(
          checkFileLength(
            path: 'lib/src/big.dart',
            lineCount: 901,
            defaultMaxLines: 600,
            baselineMaxLines: baseline,
          )?.rule,
          'file_length',
        );

        final hygiene = checkBaselineHygiene(
          actualLineCounts: const <String, int>{
            'lib/src/big.dart': 850,
            'lib/src/shrunk.dart': 580,
          },
          defaultMaxLines: 600,
          baselineMaxLines: baseline,
        );
        expect(hygiene.map((v) => v.path), [
          'lib/src/shrunk.dart',
          'lib/src/deleted.dart',
        ]);
      },
    );
  });

  group('Removed page and admin UI backflow guardrails', () {
    test('removed pages and the legacy converter are blocked', () {
      const bad = '''
class FocusMonthPage {}
class NationalFocusReconciliationPage {}
class LegacyCloudSnapshotConverter {}
''';
      final found = _artifactViolations(bad);
      expect(found.map((v) => v.rule), [
        'removed_page_residue',
        'removed_page_residue',
        'removed_page_residue',
      ]);
      expect(found.map((v) => v.line), [1, 2, 3]);

      const good = '''
class NationalFocusGroupMembersPage {}
class CloudSnapshotRepository {}
''';
      expect(_artifactViolations(good), isEmpty);
    });

    test('removed admin UI identifiers are blocked', () {
      const bad = '''
class AdminUsersPage {}
class AdminEligibilityCard {}
class AdminPasswordResetCard {}
class AdminUserLifecycleCard {}
''';
      final found = _artifactViolations(bad);
      expect(found.map((v) => v.rule), [
        'removed_admin_ui',
        'removed_admin_ui',
        'removed_admin_ui',
        'removed_admin_ui',
      ]);
      expect(found.map((v) => v.line), [1, 2, 3, 4]);

      const good = '''
class MyPage {}
class PactaPopupMenuButton {}
''';
      expect(_artifactViolations(good), isEmpty);
    });

    test('old FocusStatisticsPage is blocked while NationalFocusStatisticsPage '
        'stays allowed', () {
      const bad = 'class FocusStatisticsPage extends StatelessWidget {}';
      final found = _artifactViolations(bad);
      expect(found.map((v) => v.rule), ['removed_focus_statistics_page']);
      expect(found.single.line, 1);

      const good = '''
class NationalFocusStatisticsPage extends StatelessWidget {
  const NationalFocusStatisticsPage({super.key, required this.overview});
}

Widget demo() => NationalFocusStatisticsPage(overview: overview);
''';
      expect(_artifactViolations(good), isEmpty);
    });

    test('legacy_cloud_snapshot.dart file name and references are blocked', () {
      final file = _artifactViolations(
        '',
        path: 'lib/src/sync/legacy_cloud_snapshot.dart',
      );
      expect(file.map((v) => v.rule), ['removed_source_file']);
      expect(file.single.line, 1);

      final reference = _artifactViolations(
        "import 'legacy_cloud_snapshot.dart';\n",
        path: 'lib/src/sync/cloud_snapshot_repository.dart',
      );
      expect(reference.map((v) => v.rule), ['removed_source_file']);
      expect(reference.single.line, 1);

      const good = '''
import 'cloud_snapshot_history.dart';

class CloudSnapshotRepository {}
''';
      expect(
        _artifactViolations(
          good,
          path: 'lib/src/sync/cloud_snapshot_repository.dart',
        ),
        isEmpty,
      );
      expect(
        _artifactViolations(
          '',
          path: 'lib/src/sync/legacy_cloud_snapshot_v2.dart',
        ),
        isEmpty,
      );
    });
  });
}
