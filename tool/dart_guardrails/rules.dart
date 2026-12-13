import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

/// A single static guardrail finding with exact file location and rule ID.
final class GuardrailViolation {
  const GuardrailViolation({
    required this.rule,
    required this.path,
    required this.line,
    required this.detail,
  });

  final String rule;
  final String path;
  final int line;
  final String detail;

  String format() => '[$rule] $path:$line — $detail';

  @override
  String toString() => format();
}

const String _calendarIndicatorSlotSource =
    'lib/src/plan/plan_calendar_build_part.dart';
const String _checkCircleSource = 'lib/src/ui/pacta_check_circle.dart';
const String _todayLabelSource = 'lib/src/ui/pacta_calendar_day_cell.dart';
const String _sharedDisclosureSource =
    'lib/src/ui/pacta_disclosure_section.dart';
const String _modalSheetSource = 'lib/src/ui/pacta_modal_sheet.dart';
const String _heatLegendFilename = 'pacta_focus_heat_legend.dart';
const String _centeredScrollWhitelist = 'lib/src/auth/auth_screen.dart';
const String _iconSizesClass = 'PactaIconSizes';

/// Runs all codebase-wide production UI AST guardrails in a single AST pass.
List<GuardrailViolation> checkProductionUiAst({
  required String path,
  required CompilationUnit unit,
  required LineInfo lineInfo,
}) {
  final visitor = _SinglePassUiVisitor(path: path, lineInfo: lineInfo);
  unit.accept(visitor);
  return visitor.violations;
}

/// Checks Android Kotlin native notification source for middot (`·`) outside comments.
List<GuardrailViolation> checkKotlinMiddot({
  required String path,
  required String source,
}) {
  final violations = <GuardrailViolation>[];
  final lines = source.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final trimmed = lines[i].trimLeft();
    if (trimmed.startsWith('//') || trimmed.startsWith('*')) continue;
    if (lines[i].contains('·')) {
      violations.add(
        GuardrailViolation(
          rule: 'kotlin_middot',
          path: path,
          line: i + 1,
          detail: 'Android Kotlin 通知源码禁止使用中圆点「·」拼接文案',
        ),
      );
    }
  }
  return violations;
}

/// Checks comment tokens for disallowed `// ignore:` and `// ignore_for_file:`.
List<GuardrailViolation> checkDisallowedIgnores({
  required String path,
  required CompilationUnit unit,
  required LineInfo lineInfo,
  required Set<String> allowedRules,
}) {
  final violations = <GuardrailViolation>[];
  var token = unit.beginToken;
  while (true) {
    Token? comment = token.precedingComments;
    while (comment != null) {
      final directive = _parseIgnoreDirective(comment.lexeme);
      if (directive != null) {
        final line = lineInfo.getLocation(comment.offset).lineNumber;
        for (final rule in directive.rules) {
          if (allowedRules.contains(rule)) continue;
          violations.add(
            GuardrailViolation(
              rule: 'disallowed_ignore',
              path: path,
              line: line,
              detail:
                  '${directive.keyword}: ${rule.isEmpty ? '<empty>' : rule}',
            ),
          );
        }
      }
      comment = comment.next;
    }
    if (token.isEof) break;
    final next = token.next;
    if (next == null || identical(next, token)) break;
    token = next;
  }
  return violations;
}

/// Checks test APIs (`test`, `testWidgets`, `group`, `testGoldens`) for disallowed `skip:`.
List<GuardrailViolation> checkDisallowedTestSkips({
  required String path,
  required CompilationUnit unit,
  required LineInfo lineInfo,
  required Set<String> allowedSkipExpressions,
}) {
  final visitor = _SkipVisitor(
    path: path,
    lineInfo: lineInfo,
    allowedSkipExpressions: allowedSkipExpressions,
  );
  unit.accept(visitor);
  return visitor.violations;
}

/// Identifiers of removed pages, the legacy compat converter, and admin-only
/// UI, grouped by the guardrail rule that reports their reintroduction.
const Map<String, Set<String>> _removedIdentifiers = <String, Set<String>>{
  // 已删除页面与兼容转换器残留。
  'removed_page_residue': <String>{
    'FocusMonthPage',
    'NationalFocusReconciliationPage',
    'LegacyCloudSnapshotConverter',
  },
  // 已删除管理员界面。
  'removed_admin_ui': <String>{
    'AdminUsersPage',
    'AdminEligibilityCard',
    'AdminPasswordResetCard',
    'AdminUserLifecycleCard',
  },
  // 旧 FocusStatisticsPage（已由 FocusHistoryPage 取代）。
  'removed_focus_statistics_page': <String>{'FocusStatisticsPage'},
};

/// 已删除的旧整库兼容转换器文件名；`lib/` 内不得再出现同名源码或引用。
const String _removedLegacySnapshotFilename = 'legacy_cloud_snapshot.dart';

/// Scans a `lib/` source for removed pages, admin-only UI, the legacy cloud
/// snapshot converter, and its forbidden file name.
///
/// Matching is exact-token based: identifiers only match between Dart
/// identifier boundaries, so the live `NationalFocusStatisticsPage` never
/// trips the removed `FocusStatisticsPage` rule, and the forbidden file name
/// must be the whole basename or an exact path token in an import/part string.
List<GuardrailViolation> checkRemovedArtifacts({
  required String path,
  required String source,
}) {
  final violations = <GuardrailViolation>[];
  for (final entry in _removedIdentifiers.entries) {
    for (final token in entry.value) {
      for (final offset in _exactTokenOffsets(source, token)) {
        violations.add(
          GuardrailViolation(
            rule: entry.key,
            path: path,
            line: _lineAt(source, offset),
            detail: '已删除的 $token 不得回流 lib/',
          ),
        );
      }
    }
  }

  final normalizedPath = path.replaceAll('\\', '/');
  if (normalizedPath.split('/').last == _removedLegacySnapshotFilename) {
    violations.add(
      GuardrailViolation(
        rule: 'removed_source_file',
        path: path,
        line: 1,
        detail: '已删除的旧兼容文件 $_removedLegacySnapshotFilename 不得回流 lib/',
      ),
    );
  }
  for (final offset in _exactTokenOffsets(
    source,
    _removedLegacySnapshotFilename,
  )) {
    violations.add(
      GuardrailViolation(
        rule: 'removed_source_file',
        path: path,
        line: _lineAt(source, offset),
        detail: '源码引用了已删除的旧兼容文件 $_removedLegacySnapshotFilename',
      ),
    );
  }
  final normalizedForApp = path.replaceAll('\\', '/');
  if (normalizedForApp.startsWith('lib/src/app/')) {
    for (final token in const <String>['BoardPage', 'board_page.dart']) {
      for (final offset in _exactTokenOffsets(source, token)) {
        violations.add(
          GuardrailViolation(
            rule: 'removed_board_in_shell',
            path: path,
            line: _lineAt(source, offset),
            detail: '应用外壳禁止重新引入已退场的 $token',
          ),
        );
      }
    }
  }
  return violations;
}

/// Dart identifier characters, mirroring the analyzer's ASCII token boundary.
const String _identifierChars =
    'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_\$';

/// Offsets where [token] occurs as a whole identifier/file-name token.
///
/// A plain substring scan would flag the live `NationalFocusStatisticsPage`
/// as the removed `FocusStatisticsPage`; requiring non-identifier characters
/// on both sides keeps longer live names inert while still catching exact
/// reintroductions.
List<int> _exactTokenOffsets(String source, String token) {
  final offsets = <int>[];
  var index = source.indexOf(token);
  while (index >= 0) {
    final before = index == 0 ? '' : source[index - 1];
    final afterIndex = index + token.length;
    final after = afterIndex >= source.length ? '' : source[afterIndex];
    final boundedBefore = before.isEmpty || !_identifierChars.contains(before);
    final boundedAfter = after.isEmpty || !_identifierChars.contains(after);
    if (boundedBefore && boundedAfter) offsets.add(index);
    index = source.indexOf(token, index + token.length);
  }
  return offsets;
}

int _lineAt(String source, int offset) {
  var line = 1;
  for (var i = 0; i < offset; i++) {
    if (source.codeUnitAt(i) == 0x0A) line++;
  }
  return line;
}

/// Counts physical lines consistently with `splitlines()` / newline count.
int countLines(String source) {
  if (source.isEmpty) return 0;
  final normalized = source.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final stripped = normalized.endsWith('\n')
      ? normalized.substring(0, normalized.length - 1)
      : normalized;
  if (stripped.isEmpty) return 0;
  return '\n'.allMatches(stripped).length + 1;
}

/// Enforces the ratcheting line-count ceiling for production Dart files.
GuardrailViolation? checkFileLength({
  required String path,
  required int lineCount,
  required int defaultMaxLines,
  required Map<String, int> baselineMaxLines,
}) {
  final limit = baselineMaxLines[path] ?? defaultMaxLines;
  if (lineCount <= limit) return null;
  final source = baselineMaxLines.containsKey(path) ? 'baseline' : 'default';
  return GuardrailViolation(
    rule: 'file_length',
    path: path,
    line: lineCount,
    detail: '$lineCount 行超出上限 $limit（$source 上限）；请拆分为内聚模块或下调重构后的基线',
  );
}

/// Reports stale entries in [baselineMaxLines] whose file is missing or already <= [defaultMaxLines].
List<GuardrailViolation> checkBaselineHygiene({
  required Map<String, int> actualLineCounts,
  required int defaultMaxLines,
  required Map<String, int> baselineMaxLines,
}) {
  final violations = <GuardrailViolation>[];
  for (final entry in baselineMaxLines.entries) {
    final actual = actualLineCounts[entry.key];
    if (actual == null) {
      violations.add(
        GuardrailViolation(
          rule: 'stale_length_baseline',
          path: entry.key,
          line: 1,
          detail: '基线文件已不存在，请从 productionFileLengthBaseline 移除',
        ),
      );
      continue;
    }
    if (actual <= defaultMaxLines) {
      violations.add(
        GuardrailViolation(
          rule: 'stale_length_baseline',
          path: entry.key,
          line: actual,
          detail:
              '文件已降至 $actual 行（≤ $defaultMaxLines），请从 productionFileLengthBaseline 移除以锁紧棘轮',
        ),
      );
    }
  }
  return violations;
}

final RegExp _spacedChineseDate = RegExp(r'(\d|})\s+月|月\s+(\d|\$)|(\d|})\s+日');
final RegExp _chineseHalfWidthCount = RegExp(r'[一-鿿]\s*\(');
final RegExp _unspacedChineseUnit = RegExp(
  r'([0-9]|\})(分钟|小时|分|秒|项|个|天|次|条|张|级|份)',
);

class _SinglePassUiVisitor extends RecursiveAstVisitor<void> {
  _SinglePassUiVisitor({required this.path, required this.lineInfo});

  final String path;
  final LineInfo lineInfo;
  final List<GuardrailViolation> violations = <GuardrailViolation>[];

  static const Set<String> _menuItemConstructors = <String>{
    'PopupMenuItem',
    'MenuItemButton',
    'SubmenuButton',
    'CheckboxMenuButton',
  };

  void _add(String rule, int offset, String detail) {
    violations.add(
      GuardrailViolation(
        rule: rule,
        path: path,
        line: lineInfo.getLocation(offset).lineNumber,
        detail: detail,
      ),
    );
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final name = node.constructorName.type.name.lexeme;
    final hasNamedConstructor = node.constructorName.name != null;
    _inspectCall(
      name: name,
      hasNamedConstructor: hasNamedConstructor,
      arguments: node.argumentList,
      offset: node.offset,
    );
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    if (name == 'showTimePicker') {
      _add(
        'bare_show_time_picker',
        node.offset,
        '禁止直接调用 Material showTimePicker，请使用 showPactaTimePicker',
      );
    } else if (name == 'showModalBottomSheet') {
      if (path != _modalSheetSource) {
        _add(
          'bare_show_modal_bottom_sheet',
          node.offset,
          '禁止直接调用 Material showModalBottomSheet，请使用 showPactaModalSheet',
        );
      } else {
        _checkScrollControlledSheet(node.argumentList, node.offset);
      }
    } else {
      _inspectCall(
        name: name,
        hasNamedConstructor: false,
        arguments: node.argumentList,
        offset: node.offset,
      );
    }
    super.visitMethodInvocation(node);
  }

  void _inspectCall({
    required String name,
    required bool hasNamedConstructor,
    required ArgumentList arguments,
    required int offset,
  }) {
    switch (name) {
      case 'Icon':
        _checkIconSize(arguments);
      case 'Scaffold':
        if (path != _centeredScrollWhitelist) {
          _checkCenteredScrollView(arguments);
        }
      case 'PopupMenuButton':
        _add(
          'bare_popup_menu_button',
          offset,
          '禁止裸用 PopupMenuButton，请统一使用 PactaPopupMenuButton',
        );
      case 'ExpansionTile':
        if (path != _sharedDisclosureSource) {
          _add(
            'bare_expansion_tile',
            offset,
            '禁止裸用 ExpansionTile，请使用 PactaDisclosureSection',
          );
        }
      case 'OutlineInputBorder':
        if (!hasNamedConstructor && arguments.arguments.isEmpty) {
          _add(
            'bare_outline_input_border',
            offset,
            '禁止无参 OutlineInputBorder()（会覆盖主题 12dp 圆角）',
          );
        }
      case 'Tooltip':
        _checkTooltipRedundancy(arguments, offset);
      default:
        if (_menuItemConstructors.contains(name)) {
          _checkMenuTextTheme(arguments);
        }
    }
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    if (node.name.lexeme == 'fontSize') {
      final literal = node.argumentExpression;
      final whitelisted =
          path == _todayLabelSource &&
          literal is IntegerLiteral &&
          literal.value == 10;
      if (!whitelisted) {
        _add(
          'bare_font_size',
          node.offset,
          '禁止裸 fontSize（${literal.toSource()}），字号须来自主题 textTheme',
        );
      }
    }
    super.visitNamedArgument(node);
  }

  static const List<String> _forbiddenUserJargon = <String>[
    'Release 页面',
    'JSON 数组',
  ];

  void _checkUserJargon(int offset, String value) {
    for (final term in _forbiddenUserJargon) {
      if (value.contains(term)) {
        _add('forbidden_user_jargon', offset, '可见文案禁止出现技术术语「$term」');
      }
    }
  }

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    if (node.value.contains('·')) {
      _add('middot_literal', node.offset, '字符串字面量禁止使用中圆点「·」');
    }
    _checkUserJargon(node.offset, node.value);
    _checkChineseTypography(node);
    super.visitSimpleStringLiteral(node);
  }

  @override
  void visitInterpolationString(InterpolationString node) {
    if (node.value.contains('·')) {
      _add('middot_literal', node.offset, '字符串插值禁止使用中圆点「·」');
    }
    _checkUserJargon(node.offset, node.value);
    super.visitInterpolationString(node);
  }

  @override
  void visitStringInterpolation(StringInterpolation node) {
    _checkChineseTypography(node);
    super.visitStringInterpolation(node);
  }

  void _checkIconSize(ArgumentList arguments) {
    for (final argument in arguments.arguments) {
      if (argument is! NamedArgument || argument.name.lexeme != 'size') {
        continue;
      }
      final size = argument.argumentExpression;
      if (path == _calendarIndicatorSlotSource &&
          size is IntegerLiteral &&
          size.value == 8 &&
          arguments.toSource().contains('plan-day-check-')) {
        continue;
      }
      if (path == _checkCircleSource &&
          size is SimpleIdentifier &&
          size.name == 'effectiveVisualSize') {
        continue;
      }
      if (size is PrefixedIdentifier && size.prefix.name == _iconSizesClass) {
        continue;
      }
      _add(
        'icon_size',
        argument.offset,
        '显式 Icon.size 必须取自 $_iconSizesClass：${size.toSource()}',
      );
    }
  }

  void _checkCenteredScrollView(ArgumentList arguments) {
    for (final argument in arguments.arguments) {
      if (argument is! NamedArgument || argument.name.lexeme != 'body') {
        continue;
      }
      final body = _unwrapSafeArea(argument.argumentExpression);
      if (_constructionName(body) != 'Center') continue;
      final probe = _SingleChildScrollViewProbe();
      body.accept(probe);
      if (probe.found) {
        _add(
          'centered_scroll_view',
          argument.offset,
          'Scaffold.body 禁止用 Center 包裹 SingleChildScrollView（20:9 长屏顶部掉空）',
        );
      }
    }
  }

  void _checkMenuTextTheme(ArgumentList arguments) {
    final probe = _TextThemeProbe();
    arguments.accept(probe);
    for (final offset in probe.offsets) {
      _add('menu_text_theme', offset, '菜单项子树禁止覆写 textTheme 字阶');
    }
  }

  void _checkTooltipRedundancy(ArgumentList arguments, int offset) {
    String? message;
    String? messageSource;
    Expression? child;
    for (final argument in arguments.arguments) {
      if (argument is NamedArgument) {
        if (argument.name.lexeme == 'message') {
          message = _stringLiteralValue(argument.argumentExpression);
          messageSource = _normalizedExpressionSource(
            argument.argumentExpression,
          );
        }
        if (argument.name.lexeme == 'child') {
          child = argument.argumentExpression;
        }
      } else if (argument is Expression) {
        child = argument;
      }
    }
    if (child == null) return;
    final probe = _TooltipChildProbe();
    child.accept(probe);
    if ((message != null && probe.texts.contains(message)) ||
        (messageSource != null && probe.textSources.contains(messageSource))) {
      _add(
        'tooltip_duplicate',
        offset,
        'Tooltip 文案与子树可见 Text 重复：${message ?? messageSource}',
      );
    }
    if (probe.hasTooltip) {
      _add('tooltip_nested', offset, 'Tooltip 子树内禁止嵌套另一个 Tooltip');
    }
  }

  static String _normalizedExpressionSource(Expression expression) =>
      expression.toSource().replaceFirst(RegExp(r'^const\s+'), '').trim();

  void _checkScrollControlledSheet(ArgumentList arguments, int offset) {
    var scrollControlled = false;
    var hasSafeArea = false;
    for (final argument in arguments.arguments) {
      if (argument is! NamedArgument) continue;
      final name = argument.name.lexeme;
      final expr = argument.argumentExpression;
      if (name == 'isScrollControlled' &&
          expr is BooleanLiteral &&
          expr.value) {
        scrollControlled = true;
      }
      if (name == 'useSafeArea' && expr is BooleanLiteral && expr.value) {
        hasSafeArea = true;
      }
    }
    if (scrollControlled && !hasSafeArea) {
      _add(
        'scroll_controlled_sheet_safe_area',
        offset,
        'showModalBottomSheet(isScrollControlled: true) 必须显式传 useSafeArea: true',
      );
    }
  }

  void _checkChineseTypography(AstNode node) {
    final source = node.toSource();
    if (_spacedChineseDate.hasMatch(source)) {
      _add('chinese_typography_date', node.offset, '中文日期数字与月/日之间不得留空格');
    }
    if (_chineseHalfWidthCount.hasMatch(source)) {
      _add('chinese_typography_paren', node.offset, '纯中文计数须用全角括号且无前导空格');
    }
    if (!path.endsWith('/$_heatLegendFilename') &&
        path != _heatLegendFilename &&
        _unspacedChineseUnit.hasMatch(source)) {
      _add('chinese_typography_unit', node.offset, '数字与中文单位之间须保留盘古空格');
    }
  }

  static Expression _unwrapSafeArea(Expression expression) {
    var current = expression;
    for (var depth = 0; depth < 8; depth++) {
      if (_constructionName(current) != 'SafeArea') return current;
      final arguments = switch (current) {
        InstanceCreationExpression(:final argumentList) => argumentList,
        MethodInvocation(:final argumentList) => argumentList,
        _ => null,
      };
      if (arguments == null) return current;
      Expression? child;
      for (final argument in arguments.arguments) {
        if (argument is NamedArgument && argument.name.lexeme == 'child') {
          child = argument.argumentExpression;
          break;
        }
      }
      if (child == null) return current;
      current = child;
    }
    return current;
  }

  static String? _constructionName(Expression expression) =>
      switch (expression) {
        InstanceCreationExpression(:final constructorName) =>
          constructorName.type.name.lexeme,
        MethodInvocation(:final methodName) => methodName.name,
        _ => null,
      };

  static String? _stringLiteralValue(Expression expression) =>
      switch (expression) {
        SimpleStringLiteral() => expression.value,
        AdjacentStrings() => expression.stringValue,
        _ => null,
      };
}

class _SingleChildScrollViewProbe extends RecursiveAstVisitor<void> {
  bool found = false;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == 'SingleChildScrollView') {
      found = true;
      return;
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'SingleChildScrollView') {
      found = true;
      return;
    }
    super.visitMethodInvocation(node);
  }
}

class _TooltipChildProbe extends RecursiveAstVisitor<void> {
  final Set<String> texts = <String>{};
  final Set<String> textSources = <String>{};
  bool hasTooltip = false;

  void _recordText(ArgumentList argumentList) {
    for (final argument in argumentList.arguments) {
      if (argument is NamedArgument || argument is! Expression) continue;
      final literal = _SinglePassUiVisitor._stringLiteralValue(argument);
      if (literal != null) texts.add(literal);
      textSources.add(
        _SinglePassUiVisitor._normalizedExpressionSource(argument),
      );
      break;
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final name = node.constructorName.type.name.lexeme;
    if (name == 'Tooltip') hasTooltip = true;
    if (name == 'IconButton') {
      for (final argument in node.argumentList.arguments) {
        if (argument is NamedArgument && argument.name.lexeme == 'tooltip') {
          hasTooltip = true;
        }
      }
    }
    if (name == 'Text') {
      _recordText(node.argumentList);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    if (name == 'Tooltip') hasTooltip = true;
    if (name == 'IconButton') {
      for (final argument in node.argumentList.arguments) {
        if (argument is NamedArgument && argument.name.lexeme == 'tooltip') {
          hasTooltip = true;
        }
      }
    }
    if (name == 'Text') {
      _recordText(node.argumentList);
    }
    super.visitMethodInvocation(node);
  }
}

class _TextThemeProbe extends RecursiveAstVisitor<void> {
  final List<int> offsets = <int>[];

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name == 'textTheme') offsets.add(node.offset);
    super.visitSimpleIdentifier(node);
  }
}

final RegExp _ignoreDirectivePattern = RegExp(
  r'^\s*(?:\*\s*)?ignore(_for_file)?\s*:(.*)$',
  dotAll: true,
);
final RegExp _ruleIdentifierPattern = RegExp(r'^[a-z0-9_]+');

final class _IgnoreDirective {
  const _IgnoreDirective(this.keyword, this.rules);

  final String keyword;
  final List<String> rules;
}

_IgnoreDirective? _parseIgnoreDirective(String commentLexeme) {
  String? body;
  if (commentLexeme.startsWith('//')) {
    body = commentLexeme.substring(2);
  } else if (commentLexeme.startsWith('/*') && commentLexeme.endsWith('*/')) {
    body = commentLexeme.substring(2, commentLexeme.length - 2);
  }
  if (body == null) return null;
  final match = _ignoreDirectivePattern.firstMatch(body);
  if (match == null) return null;
  final keyword = match.group(1) == null ? 'ignore' : 'ignore_for_file';
  final rules = match
      .group(2)!
      .split(',')
      .map((segment) => segment.trim())
      .map(
        (segment) =>
            _ruleIdentifierPattern.firstMatch(segment)?.group(0) ?? segment,
      )
      .toList(growable: false);
  return _IgnoreDirective(keyword, rules);
}

class _SkipVisitor extends RecursiveAstVisitor<void> {
  _SkipVisitor({
    required this.path,
    required this.lineInfo,
    required this.allowedSkipExpressions,
  });

  final String path;
  final LineInfo lineInfo;
  final Set<String> allowedSkipExpressions;
  final List<GuardrailViolation> violations = <GuardrailViolation>[];

  static const Set<String> _testApis = <String>{
    'group',
    'test',
    'testGoldens',
    'testWidgets',
  };

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_testApis.contains(node.methodName.name)) {
      for (final argument in node.argumentList.arguments) {
        if (argument is! NamedArgument || argument.name.lexeme != 'skip') {
          continue;
        }
        final expression = argument.argumentExpression.toSource().trim();
        if (allowedSkipExpressions.contains(expression)) continue;
        violations.add(
          GuardrailViolation(
            rule: 'disallowed_skip',
            path: path,
            line: lineInfo.getLocation(argument.offset).lineNumber,
            detail: 'skip: $expression',
          ),
        );
      }
    }
    super.visitMethodInvocation(node);
  }
}
