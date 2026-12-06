import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:flutter_test/flutter_test.dart';

import 'source_scan.dart';

/// 源码级 UI 机械守卫：读真实 lib/src 与 Android 原生源码，锁定主题、
/// 组件契约与死页删除，不渲染任何控件。
///
/// analyzer 14.x 把命名参数 AST 节点从 `NamedExpression` 改名为
/// `NamedArgument`，参数名与取值分别是 `name.lexeme` 与
/// `argumentExpression`；这里统一按新 API 读取。
void main() {
  group('Phase 5 源码守卫', () {
    test('lib/src 里显式 Icon 尺寸只取 PactaIconSizes 常量', () {
      final violations = <String>[];
      for (final file in _libSources()) {
        final path = relativePath(file);
        final source = file.readAsStringSync();
        for (final entry in _iconSizeEntries(source)) {
          final location = '$path:${_lineOf(source, entry.offset)}';
          // 唯一白名单：计划日历底部 8dp 指示槽里的完成勾。它必须完整落在
          // 8dp 槽内，放大到 micro(14) 会上下各溢出 1dp。
          final size = entry.size;
          if (path == _calendarIndicatorSlotSource &&
              size is IntegerLiteral &&
              size.value == 8 &&
              entry.arguments.contains('plan-day-check-')) {
            continue;
          }
          // PactaCheckCircle 只把变量透传给 Icon：两个档位常量本身来自
          // PactaIconSizes，下面另有断言锁住这层来源。
          if (path == _checkCircleSource &&
              size is SimpleIdentifier &&
              size.name == 'effectiveVisualSize') {
            continue;
          }
          if (size is PrefixedIdentifier &&
              size.prefix.name == _iconSizesClass) {
            continue;
          }
          violations.add('$location -> ${size?.toSource() ?? 'null'}');
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            '图标尺寸只从 $_iconSizesClass 取：12/13/16/18/20/24/32/40/48 '
            '之类的散值会让同一层级的图标在亮暗、窄宽屏之间各写一套。'
            '违规：$violations',
      );
      // 透传变量的那一处必须仍然源自共享尺度常量。
      final checkCircle = File(_checkCircleSource).readAsStringSync();
      expect(
        checkCircle.contains(
          'static const double compactVisualSize = PactaIconSizes.sm;',
        ),
        isTrue,
      );
      expect(
        checkCircle.contains(
          'static const double interactiveVisualSize = PactaIconSizes.md;',
        ),
        isTrue,
      );
    });

    test('lib/src 不再引入裸 fontSize（今微字是唯一白名单）', () {
      final violations = <String>[];
      for (final file in _libSources()) {
        final path = relativePath(file);
        final source = file.readAsStringSync();
        for (final entry in _fontSizeEntries(source)) {
          final literal = entry.value;
          final whitelisted =
              path == _todayLabelSource &&
              literal is IntegerLiteral &&
              literal.value == 10;
          if (whitelisted) continue;
          violations.add(
            '$path:${_lineOf(source, entry.offset)} -> ${literal.toSource()}',
          );
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            '字号只能从主题字阶派生；「今」微字是唯一白名单，'
            '它自己的 10dp 由 pacta_calendar_colors_test 锁定。'
            '违规：$violations',
      );
    });

    test('lib/src 不再残留已删除的页面与兼容转换器', () {
      const removed = <String>[
        'FocusMonthPage',
        'focus_month_page.dart',
        'NationalFocusReconciliationPage',
        'national_focus_reconciliation_page.dart',
        'LegacyCloudSnapshotConverter',
        'legacy_cloud_snapshot.dart',
      ];
      final violations = <String>[];
      for (final file in _libSources()) {
        final path = relativePath(file);
        final source = file.readAsStringSync();
        for (final token in removed) {
          var index = source.indexOf(token);
          while (index >= 0) {
            violations.add('$path:${_lineOf(source, index)} -> $token');
            index = source.indexOf(token, index + token.length);
          }
        }
      }
      expect(violations, isEmpty, reason: '旧兼容死页已彻底删除，任何引用都会把读者带回已废弃路径。');
    });
  });

  group('Phase 5 内容契约', () {
    test('通知与设备权限页不再有仅本设备免责声明，机制说明留在行内 ⓘ', () {
      final source = File(
        'lib/src/notifications/focus_notification_settings_page.dart',
      ).readAsStringSync();
      expect(
        source.contains('这些提醒仅保存在本设备'),
        isFalse,
        reason: '页面底部的设备同步免责声明必须彻底删除，也不留只为它服务的间距',
      );
      expect(
        source.contains('national-focus-reminder-time-note'),
        isTrue,
        reason: '「不影响国策检查点」这类机制说明挂在行内 ⓘ 上',
      );
      expect(source.contains('不影响国策检查点'), isTrue);
      for (final removed in <String>[
        '直接向系统请求通知授权',
        '已允许；提醒按设定时刻送达',
        '系统可能限制后台运行',
        '默认关闭。',
      ]) {
        expect(
          source.contains(removed),
          isFalse,
          reason: '与状态胶囊重复的副标题必须删除：$removed',
        );
      }
      // 明确的可操作提示必须保留，不能被一起去冗余。
      expect(source.contains('未授予通知权限'), isTrue);
      expect(source.contains('桌面端保活运行，无需电池优化'), isTrue);
    });

    test('看板顶槽与计划日历的核心契约常量不被回退', () {
      final board = File(_boardCardSource).readAsStringSync();
      expect(
        board.contains('static const _pinnedSlotLimit = 2;'),
        isTrue,
        reason: '单栏顶槽最多展示 2 条置顶目标',
      );
      expect(
        board.contains('goals.take(_pinnedSlotLimit)'),
        isTrue,
        reason: '截断必须走同一个常量，第 3 条以后仍留给「查看全部 N 个」',
      );
      expect(
        _stringLiterals(board).where((value) => value == '国策记录'),
        isEmpty,
        reason: '顶部国策卡已经承担状态，底部不再有重复的「国策记录」区块',
      );

      final plan = File(_planCalendarSource).readAsStringSync();
      expect(plan.contains('centerTodayLabel: true'), isTrue);
      expect(plan.contains('reserveBottomSlot: true'), isTrue);
      expect(
        plan.contains('heat0Background'),
        isTrue,
        reason: '普通日必须取与看板热力月历一致的 heat0 中性底块',
      );
    });
  });

  group('Phase 6 死页回流守卫', () {
    test('已删除的管理员界面与旧 FocusStatisticsPage 不再回流到 lib/src', () {
      const removed = <String>[
        'FocusStatisticsPage',
        'AdminUsersPage',
        'AdminEligibilityCard',
        'AdminPasswordResetCard',
        'admin_password_reset_card.dart',
        'AdminUserLifecycleCard',
        'admin_user_lifecycle_card.dart',
      ];
      final violations = <String>[];
      for (final file in _libSources()) {
        final path = relativePath(file);
        final source = file.readAsStringSync();
        for (final token in removed) {
          if (path.contains(token)) violations.add('$path -> 路径包含 $token');
          for (final offset in _tokenOffsets(source, token)) {
            violations.add('$path:${_lineOf(source, offset)} -> $token');
          }
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            '管理员管理界面已整体迁出客户端，旧 FocusStatisticsPage 也已由 '
            'FocusHistoryPage 取代：任何回流都会把读者带回已删除的路径。'
            '违规：$violations',
      );
      expect(
        File('lib/src/auth/admin_password_reset_card.dart').existsSync(),
        isFalse,
        reason: '管理员重置密码界面必须彻底删除',
      );
      expect(
        File('lib/src/auth/admin_user_lifecycle_card.dart').existsSync(),
        isFalse,
        reason: '管理员用户停用恢复界面必须彻底删除',
      );
    });
  });

  group('Phase 7 机械守卫', () {
    test('Scaffold.body 里用 Center 包滚动正文的写法被全面拦截', () {
      final offenders = <String, List<int>>{};
      for (final file in _libSources()) {
        final lines = _centeredScrollViewLines(file.readAsStringSync());
        if (lines.isEmpty) continue;
        offenders[relativePath(file)] = lines;
      }
      // 白名单只有一个：登录卡片是明确垂直居中的单屏卡片，不是滚动正文页。
      expect(
        offenders.keys,
        ['lib/src/auth/auth_screen.dart'],
        reason:
            '20:9 全面屏下 Center 会把滚动正文压到页面中部，顶部掉出一大截'
            '空白；白名单之外任何一处都是回流。违规：$offenders',
      );

      // 正反例自证：违规构造必须被拦下，合规顶对齐放行。
      const violatingSource = '''
class Demo extends StatelessWidget {
  const Demo({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('演示')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: SingleChildScrollView(child: Text('正文')),
      ),
    ),
  );
}
''';
      const compliantSource = '''
class Demo extends StatelessWidget {
  const Demo({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('演示')),
    body: Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(child: Text('正文')),
    ),
  );
}
''';
      // 包一层 SafeArea 不能绕过：外壳剥掉之后仍是 Center 包滚动正文。
      const safeAreaWrappedSource = '''
class Demo extends StatelessWidget {
  const Demo({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('演示')),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(child: Text('正文')),
      ),
    ),
  );
}
''';
      expect(_centeredScrollViewLines(violatingSource), hasLength(1));
      expect(_centeredScrollViewLines(safeAreaWrappedSource), hasLength(1));
      expect(_centeredScrollViewLines(compliantSource), isEmpty);
      // Login card（Center 包卡片）不在本守卫的判定范围：它没有滚动正文页。
      const centeredCardSource = '''
class Demo extends StatelessWidget {
  const Demo({super.key});

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Card(child: Text('登录卡片'))));
}
''';
      expect(_centeredScrollViewLines(centeredCardSource), isEmpty);
    });

    test('菜单项子树内不覆写 textTheme 字阶', () {
      final offenders = <String>[];
      for (final file in _libSources()) {
        for (final line in _popupMenuTextThemeLines(file.readAsStringSync())) {
          offenders.add('${relativePath(file)}:$line');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason:
            '同组溢出菜单必须维持统一字阶（MenuItemButton 默认 labelLarge），'
            '危险项只允许在 PactaMenuItem 上标记 destructive：违规：$offenders',
      );

      const violatingSource = '''
Widget demo(BuildContext context) => MenuItemButton(
  child: Text(
    '判定为失败',
    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
      color: Theme.of(context).colorScheme.error,
    ),
  ),
);
''';
      const compliantSource = '''
Widget demo(BuildContext context) => MenuItemButton(
  style: ButtonStyle(
    foregroundColor: WidgetStatePropertyAll(
      Theme.of(context).colorScheme.error,
    ),
  ),
  child: Text('判定为失败'),
);
''';
      expect(_popupMenuTextThemeLines(violatingSource), hasLength(1));
      expect(_popupMenuTextThemeLines(compliantSource), isEmpty);
    });

    test('lib/src 禁止裸用 PopupMenuButton，统一走 PactaPopupMenuButton', () {
      final offenders = <String>[];
      for (final file in _libSources()) {
        final lines = file.readAsStringSync().split('\n');
        for (var index = 0; index < lines.length; index++) {
          // 匹配裸构造函数；`PactaPopupMenuButton(` 前缀不是词边界。
          if (RegExp(r'\bPopupMenuButton\s*\(').hasMatch(lines[index])) {
            offenders.add('${relativePath(file)}:${index + 1}');
          }
        }
      }
      expect(
        offenders,
        isEmpty,
        reason:
            '弹出菜单必须经 PactaPopupMenuButton 打开，才能保证菜单项圆角、'
            '外层裁切与键盘行为一致：违规：$offenders',
      );
    });

    test('Tooltip 只给不可见信息：禁止同文重复与嵌套气泡', () {
      final duplicates = <String>[];
      final nested = <String>[];
      for (final file in _libSources()) {
        final source = file.readAsStringSync();
        final visitor = _TooltipRedundancyVisitor();
        parseString(
          content: source,
          throwIfDiagnostics: false,
        ).unit.accept(visitor);
        for (final offset in visitor.duplicates) {
          duplicates.add('${relativePath(file)}:${_lineOf(source, offset)}');
        }
        for (final offset in visitor.nested) {
          nested.add('${relativePath(file)}:${_lineOf(source, offset)}');
        }
      }
      expect(
        duplicates,
        isEmpty,
        reason:
            'Tooltip 文案不得与子树里已可见的 Text 重复：按钮已显示文字时'
            '直接删掉 tooltip，而不是再弹一个同名单词：违规：$duplicates',
      );
      expect(
        nested,
        isEmpty,
        reason:
            'Tooltip 子树里不得再出现另一个 Tooltip（含 IconButton.tooltip）：'
            '嵌套气泡会叠出两层提示：违规：$nested',
      );
    });

    test('lib/src 字符串字面量禁止使用中圆点「·」拼接文案', () {
      final offenders = <String>[];
      for (final file in _libSources()) {
        final source = file.readAsStringSync();
        final visitor = _MiddotStringVisitor();
        parseString(
          content: source,
          throwIfDiagnostics: false,
        ).unit.accept(visitor);
        for (final offset in visitor.offsets) {
          offenders.add('${relativePath(file)}:${_lineOf(source, offset)}');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: '全项目 UI 文案禁止用中圆点「·」拼接并列字段，应使用自然中文标点、括号或结构化组件：$offenders',
      );
    });

    test('Android Kotlin 原生通知源码禁止使用中圆点「·」拼接文案', () {
      final dir = Directory('android/app/src/main/kotlin/com/rukani/pacta');
      final offenders = <String>[];
      for (final file
          in dir
              .listSync(recursive: true)
              .whereType<File>()
              .where((file) => relativePath(file).endsWith('.kt'))) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (line.trimLeft().startsWith('//') ||
              line.trimLeft().startsWith('*')) {
            continue;
          }
          if (line.contains('·')) {
            offenders.add('${relativePath(file)}:${i + 1}');
          }
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: 'Android 原生通知与前景服务同样禁用「·」拼接：$offenders',
      );
    });

    test('lib/src 禁止直接调用 Material showTimePicker（统一走 showPactaTimePicker）', () {
      final offenders = <String>[];
      for (final file in _libSources()) {
        for (final line in _bareShowTimePickerLines(file.readAsStringSync())) {
          offenders.add('${relativePath(file)}:$line');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: '全站时间选择必须复用 showPactaTimePicker，避免双环表盘 9/21 压穿：$offenders',
      );
    });

    test('lib/src 不写无参 OutlineInputBorder（会覆盖主题的 12dp 圆角）', () {
      // 无参构造的 OutlineInputBorder 圆角是 Flutter 默认的 4dp，一旦在
      // 单个 InputDecoration 里写出来就会盖掉 pactaTheme 里统一的 12dp，
      // 相邻输入框因此一尖一圆。需要描边时统一交给主题。
      final bare = RegExp(r'OutlineInputBorder\s*\(\s*\)');
      final offenders = <String>[];
      for (final file in _libSources()) {
        final source = file.readAsStringSync();
        for (final match in bare.allMatches(source)) {
          final line =
              '\n'.allMatches(source.substring(0, match.start)).length + 1;
          offenders.add('${relativePath(file)}:$line');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: '表单控件圆角必须来自主题，不得用无参 OutlineInputBorder 覆盖：$offenders',
      );
    });

    test(
      'showModalBottomSheet(isScrollControlled: true) 必须显式传 useSafeArea: true',
      () {
        final offenders = <String>[];
        for (final file in _libSources()) {
          for (final line in _scrollControlledSheetWithoutSafeAreaLines(
            file.readAsStringSync(),
          )) {
            offenders.add('${relativePath(file)}:$line');
          }
        }
        expect(
          offenders,
          isEmpty,
          reason:
              '可突破默认半屏高度的上拉抽屉（isScrollControlled: true）必须传 '
              'useSafeArea: true，避免全面屏下顶到系统状态栏。违规：$offenders',
        );

        // 正反例自证：漏掉 useSafeArea 或设为 false 必须被拦下，显式 true 或非滚控抽屉放行。
        const violatingMissingSource = '''
Future<void> demo(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => const SizedBox(),
);
''';
        const violatingFalseSource = '''
Future<void> demo(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: false,
  builder: (_) => const SizedBox(),
);
''';
        const compliantSource = '''
Future<void> demo(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => const SizedBox(),
);
''';
        const nonScrollControlledSource = '''
Future<void> demo(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  builder: (_) => const SizedBox(),
);
''';
        expect(
          _scrollControlledSheetWithoutSafeAreaLines(violatingMissingSource),
          hasLength(1),
        );
        expect(
          _scrollControlledSheetWithoutSafeAreaLines(violatingFalseSource),
          hasLength(1),
        );
        expect(
          _scrollControlledSheetWithoutSafeAreaLines(compliantSource),
          isEmpty,
        );
        expect(
          _scrollControlledSheetWithoutSafeAreaLines(nonScrollControlledSource),
          isEmpty,
        );
      },
    );
  });

  group('Phase 8 中文排版守卫', () {
    test('中文日期不带空格、纯中文计数括号全角、数字与中文单位留盘古空格', () {
      final dateOffenders = <String>[];
      final countParenOffenders = <String>[];
      final unitOffenders = <String>[];
      for (final file in _libSources()) {
        final path = relativePath(file);
        final source = file.readAsStringSync();
        final visitor = _ChineseTypographyVisitor();
        parseString(
          content: source,
          throwIfDiagnostics: false,
        ).unit.accept(visitor);
        for (final offset in visitor.dateOffsets) {
          dateOffenders.add('$path:${_lineOf(source, offset)}');
        }
        for (final offset in visitor.countParenOffsets) {
          countParenOffenders.add('$path:${_lineOf(source, offset)}');
        }
        // 专注热力图例的极窄刻度是唯一白名单：`0 / <30分 / <90分 /
        // <180分 / ≥3小时`，空间不足不能再塞盘古空格。
        if (file.uri.pathSegments.last != 'pacta_focus_heat_legend.dart') {
          for (final offset in visitor.unitOffsets) {
            unitOffenders.add('$path:${_lineOf(source, offset)}');
          }
        }
      }
      expect(
        dateOffenders,
        isEmpty,
        reason:
            '中文日期统一写成 `12月2日`，数字与「月 / 日」之间不留空格：'
            '违规：$dateOffenders',
      );
      expect(
        countParenOffenders,
        isEmpty,
        reason:
            '纯中文语境的计数统一用全角括号且无前导空格，如 `置顶目标（2）`、'
            '`全部确认（1）`：违规：$countParenOffenders',
      );
      expect(
        unitOffenders,
        isEmpty,
        reason:
            '数字与中文单位之间统一留盘古空格，如 `0 分钟`、`1 小时 30 分`、'
            '`2 项`；只有热力图例极窄刻度例外：违规：$unitOffenders',
      );
    });

    test('中文排版守卫正则本身正反例均有效', () {
      final offending = _ChineseTypographyVisitor();
      parseString(
        content:
            "const a = '12 月 2 日'; "
            "const b = '置顶目标 (2)'; "
            "const c = '25分钟';",
        throwIfDiagnostics: false,
      ).unit.accept(offending);
      expect(offending.dateOffsets, hasLength(1));
      expect(offending.countParenOffsets, hasLength(1));
      expect(offending.unitOffsets, hasLength(1));

      final clean = _ChineseTypographyVisitor();
      parseString(
        content:
            "const a = '12月2日'; "
            "const b = '置顶目标（2）'; "
            "const c = '25 分钟';",
        throwIfDiagnostics: false,
      ).unit.accept(clean);
      expect(clean.dateOffsets, isEmpty);
      expect(clean.countParenOffsets, isEmpty);
      expect(clean.unitOffsets, isEmpty);
    });

    test('看板状态卡不回流规则说教句、重复失败徽章与固定最小高度', () {
      final board = File(_boardCardSource).readAsStringSync();
      const banned = <String>[
        '有失败记录',
        '历史日期只显示实际有数据支持的记录',
        '没有记录时明确标记为未知',
        '未来日期还没有结算数据',
        '按账号时区归到这一天',
        '_statusCardMinHeight',
      ];
      for (final phrase in banned) {
        expect(
          board.contains(phrase),
          isFalse,
          reason: '看板状态卡不得回流旧文案或固定高度：$phrase',
        );
      }
      const required = <String>[
        '当天无失败记录，历史状态未知',
        '尚未到达结算时间',
        'AnimatedSize(',
        '展开其余 ',
        'board-status-history-info',
      ];
      for (final phrase in required) {
        expect(
          board.contains(phrase),
          isTrue,
          reason: '看板状态卡必须保留精简后的新契约：$phrase',
        );
      }
      expect(
        board.contains(r"'${failures.length} 条失败'"),
        isTrue,
        reason: '右上角徽章必须直接显示精确失败条数',
      );
    });

    test('主树填满视口、历史冻结树保持内容自适应', () {
      final treePage = File(
        'lib/src/national_focus/national_focus_tree_page.dart',
      ).readAsStringSync();
      for (final phrase in const <String>[
        'SliverLayoutBuilder(',
        'viewportMainAxisExtent',
        'fillViewport: true',
      ]) {
        expect(
          treePage.contains(phrase),
          isTrue,
          reason: '主树画布必须按剩余视口定高：$phrase',
        );
      }
      expect(
        File('lib/src/national_focus/national_focus_failure_pages.dart')
            .readAsStringSync()
            .contains('fitViewportToContent: true'),
        isTrue,
        reason: '历史只读冻结树必须继续按内容紧凑展示',
      );
    });
  });
}

// -----------------------------------------------------------------------------
// 源码扫描工具：守卫读真实 lib/src 源文件，而不是维护第二份“应该长什么样”。
// -----------------------------------------------------------------------------

/// 计划日历底部 8dp 指示槽里的完成勾：唯一允许的裸图标尺寸。
const _calendarIndicatorSlotSource = 'lib/src/plan/plan_calendar_view.dart';

/// 「今」微字：唯一允许的裸 fontSize。
const _todayLabelSource = 'lib/src/ui/pacta_calendar_day_cell.dart';

const _boardCardSource = 'lib/src/board/focus_national_calendar_card.dart';
const _planCalendarSource = 'lib/src/plan/plan_calendar_view.dart';
const _checkCircleSource = 'lib/src/ui/pacta_check_circle.dart';
const _iconSizesClass = 'PactaIconSizes';

/// lib/src 下所有视觉契约源码（生成代码同样不该出现裸尺寸）。
List<File> _libSources() =>
    Directory('lib/src')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => relativePath(file).endsWith('.dart'))
        .toList(growable: false);

/// 解析出源码里每一处显式 Icon(..., size: ...)。
List<_IconSize> _iconSizeEntries(String source) {
  final visitor = _IconSizeVisitor();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  return visitor.entries;
}

/// 解析出源码里每一处 fontSize: ...。
List<_FontSize> _fontSizeEntries(String source) {
  final visitor = _FontSizeVisitor();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  return visitor.entries;
}

/// 源码里所有不带插值的字符串字面量（插值串是另一段动态文本，不参与比较）。
List<String> _stringLiterals(String source) {
  final visitor = _StringLiteralVisitor();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  return visitor.values;
}

/// 按 Dart 标识符边界统计 token 出现位置。
///
/// 纯子串扫描会把仍在使用中的 NationalFocusStatisticsPage（国策统计明细）
/// 误判成已删除的 FocusStatisticsPage；边界判定既锁住回归，又不误伤同后缀的
/// 合法页面。
List<int> _tokenOffsets(String source, String token) {
  const identifierChars =
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_\$';
  final offsets = <int>[];
  var index = source.indexOf(token);
  while (index >= 0) {
    final before = index == 0 ? '' : source[index - 1];
    final afterIndex = index + token.length;
    final after = afterIndex >= source.length ? '' : source[afterIndex];
    final boundedBefore = before.isEmpty || !identifierChars.contains(before);
    final boundedAfter = after.isEmpty || !identifierChars.contains(after);
    if (boundedBefore && boundedAfter) offsets.add(index);
    index = source.indexOf(token, index + token.length);
  }
  return offsets;
}

int _lineOf(String source, int offset) =>
    '\n'.allMatches(source.substring(0, offset)).length + 1;

class _MiddotStringVisitor extends RecursiveAstVisitor<void> {
  final offsets = <int>[];

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    if (node.value.contains('·')) offsets.add(node.offset);
    super.visitSimpleStringLiteral(node);
  }

  @override
  void visitInterpolationString(InterpolationString node) {
    if (node.value.contains('·')) offsets.add(node.offset);
    super.visitInterpolationString(node);
  }
}

class _IconSize {
  _IconSize(this.offset, this.size, this.arguments);

  final int offset;
  final Expression? size;
  final String arguments;
}

class _IconSizeVisitor extends RecursiveAstVisitor<void> {
  final entries = <_IconSize>[];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == 'Icon') {
      _collect(node.argumentList);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    // 未解析的调用可能被解析成方法调用（非 const 上下文里的 Icon(...)）。
    if (node.methodName.name == 'Icon') _collect(node.argumentList);
    super.visitMethodInvocation(node);
  }

  void _collect(ArgumentList arguments) {
    for (final argument in arguments.arguments) {
      if (argument is! NamedArgument || argument.name.lexeme != 'size') {
        continue;
      }
      entries.add(
        _IconSize(
          argument.offset,
          argument.argumentExpression,
          arguments.toSource(),
        ),
      );
    }
  }
}

class _FontSize {
  _FontSize(this.offset, this.value);

  final int offset;
  final Expression value;
}

class _FontSizeVisitor extends RecursiveAstVisitor<void> {
  final entries = <_FontSize>[];

  @override
  void visitNamedArgument(NamedArgument node) {
    if (node.name.lexeme == 'fontSize') {
      entries.add(_FontSize(node.offset, node.argumentExpression));
    }
    super.visitNamedArgument(node);
  }
}

class _StringLiteralVisitor extends RecursiveAstVisitor<void> {
  final values = <String>[];

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    values.add(node.value);
    super.visitSimpleStringLiteral(node);
  }
}

/// 中文日期里数字与「月 / 日」之间出现空格（含 `${x} 月 $y 日` 这类插值）。
final RegExp _spacedChineseDate = RegExp(r'(\d|})\s+月|月\s+(\d|\$)|(\d|})\s+日');

/// 中文词后紧跟半角计数括号（如 `置顶目标 (1)`）。
final RegExp _chineseHalfWidthCount = RegExp(r'[一-鿿]\s*\(');

/// 数字或插值后直接贴中文单位（如 `25分钟`），漏掉盘古空格。
final RegExp _unspacedChineseUnit = RegExp(
  r'([0-9]|\})(分钟|小时|分|秒|项|个|天|次|条|张|级|份)',
);

/// 收集带空格的中文日期、半角计数括号与未盘古空格的数字单位。
class _ChineseTypographyVisitor extends RecursiveAstVisitor<void> {
  final dateOffsets = <int>[];
  final countParenOffsets = <int>[];
  final unitOffsets = <int>[];

  void _check(AstNode node) {
    final source = node.toSource();
    if (_spacedChineseDate.hasMatch(source)) dateOffsets.add(node.offset);
    if (_chineseHalfWidthCount.hasMatch(source)) {
      countParenOffsets.add(node.offset);
    }
    if (_unspacedChineseUnit.hasMatch(source)) unitOffsets.add(node.offset);
  }

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    _check(node);
    super.visitSimpleStringLiteral(node);
  }

  @override
  void visitStringInterpolation(StringInterpolation node) {
    _check(node);
    super.visitStringInterpolation(node);
  }
}

/// 源码里所有「Scaffold.body 是 Center，且其子树里有 SingleChildScrollView」
/// 的行号。
///
/// 20:9 全面屏下这种写法会把整段滚动正文压到页面垂直中线，顶部掉出一大截
/// 空白；16:9 模拟器几乎看不出来，所以必须机械锁定。
List<int> _centeredScrollViewLines(String source) {
  final visitor = _CenteredScrollViewVisitor();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  return [for (final offset in visitor.offsets) _lineOf(source, offset)];
}

/// 源码里所有「菜单项构造函数参数子树内读取 textTheme」的行号。
///
/// 同组溢出菜单必须统一字阶：危险项只能改 `foregroundColor`，
/// 一旦读 textTheme 就会把字号/字重改成与普通项不一致。
List<int> _popupMenuTextThemeLines(String source) {
  final visitor = _PopupMenuTextStyleVisitor();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  return [for (final offset in visitor.offsets) _lineOf(source, offset)];
}

List<int> _bareShowTimePickerLines(String source) {
  final visitor = _BareShowTimePickerVisitor();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  return [for (final offset in visitor.offsets) _lineOf(source, offset)];
}

class _BareShowTimePickerVisitor extends RecursiveAstVisitor<void> {
  final offsets = <int>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'showTimePicker') offsets.add(node.offset);
    super.visitMethodInvocation(node);
  }
}

/// 源码里所有「showModalBottomSheet(isScrollControlled: true) 未显式传
/// useSafeArea: true」的行号。
List<int> _scrollControlledSheetWithoutSafeAreaLines(String source) {
  final visitor = _ScrollControlledSheetVisitor();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  return [for (final offset in visitor.offsets) _lineOf(source, offset)];
}

class _ScrollControlledSheetVisitor extends RecursiveAstVisitor<void> {
  final offsets = <int>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'showModalBottomSheet') {
      var scrollControlled = false;
      var hasSafeArea = false;
      for (final argument in node.argumentList.arguments) {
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
        offsets.add(node.offset);
      }
    }
    super.visitMethodInvocation(node);
  }
}

class _CenteredScrollViewVisitor extends RecursiveAstVisitor<void> {
  final offsets = <int>[];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == 'Scaffold') {
      _collect(node.argumentList);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'Scaffold') _collect(node.argumentList);
    super.visitMethodInvocation(node);
  }

  void _collect(ArgumentList arguments) {
    for (final argument in arguments.arguments) {
      if (argument is! NamedArgument || argument.name.lexeme != 'body') {
        continue;
      }
      // 先剥掉 SafeArea 外壳：body 写成 SafeArea(child: Center(...)) 与直接
      // 写 Center 是同一种「正文垂直居中」缺陷，不能靠包一层 SafeArea 绕过。
      final body = _unwrapSafeArea(argument.argumentExpression);
      if (!_isCenterConstruction(body)) continue;
      final probe = _SingleChildScrollViewProbe();
      body.accept(probe);
      if (probe.found) offsets.add(argument.offset);
    }
  }

  /// 循环展开 SafeArea(child: ...)：登录卡片常见 SafeArea 包卡片，而 20:9
  /// 长屏的滚动正文页不允许任何一层 Center 残留。
  Expression _unwrapSafeArea(Expression expression) {
    var current = expression;
    // 上限只防手写死循环，正常页面嵌套不会超过两层。
    for (var depth = 0; depth < 8; depth++) {
      if (!_isSafeAreaConstruction(current)) return current;
      final arguments = _argumentsOf(current);
      if (arguments == null) return current;
      final child = _namedChild(arguments);
      if (child == null) return current;
      current = child;
    }
    return current;
  }

  ArgumentList? _argumentsOf(Expression expression) => switch (expression) {
    InstanceCreationExpression(:final argumentList) => argumentList,
    MethodInvocation(:final argumentList) => argumentList,
    _ => null,
  };

  Expression? _namedChild(ArgumentList arguments) {
    for (final argument in arguments.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == 'child') {
        return argument.argumentExpression;
      }
    }
    return null;
  }

  bool _isSafeAreaConstruction(Expression expression) =>
      _constructionName(expression) == 'SafeArea';

  bool _isCenterConstruction(Expression expression) =>
      _constructionName(expression) == 'Center';

  String? _constructionName(Expression expression) => switch (expression) {
    InstanceCreationExpression(:final constructorName) =>
      constructorName.type.name.lexeme,
    MethodInvocation(:final methodName) => methodName.name,
    _ => null,
  };
}

/// 子探测：Center 子树里是否出现滚动正文。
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

class _PopupMenuTextStyleVisitor extends RecursiveAstVisitor<void> {
  final offsets = <int>[];

  static const _menuItemConstructors = {
    'PopupMenuItem',
    'MenuItemButton',
    'SubmenuButton',
    'CheckboxMenuButton',
  };

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (_menuItemConstructors.contains(node.constructorName.type.name.lexeme)) {
      _collect(node.argumentList);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    // 只做语法解析时，未解析的 `MenuItemButton(...)` 会落在方法调用节点上。
    if (_menuItemConstructors.contains(node.methodName.name)) {
      _collect(node.argumentList);
    }
    super.visitMethodInvocation(node);
  }

  void _collect(ArgumentList arguments) {
    final probe = _TextThemeProbe();
    arguments.accept(probe);
    offsets.addAll(probe.offsets);
  }
}

/// 扫描 `Tooltip(message: 'X', child: …)`：
/// 1. 子树里出现同文 `Text('X')` → 重复提示；
/// 2. 子树里再出现 `Tooltip(` 或 `tooltip: `（IconButton 内建气泡）→ 嵌套。
class _TooltipRedundancyVisitor extends RecursiveAstVisitor<void> {
  final duplicates = <int>[];
  final nested = <int>[];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == 'Tooltip') {
      _inspect(node.argumentList, node.offset);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'Tooltip') {
      _inspect(node.argumentList, node.offset);
    }
    super.visitMethodInvocation(node);
  }

  void _inspect(ArgumentList arguments, int offset) {
    String? message;
    Expression? child;
    for (final argument in arguments.arguments) {
      if (argument is NamedArgument) {
        if (argument.name.lexeme == 'message') {
          message = _literal(argument.argumentExpression);
        }
        if (argument.name.lexeme == 'child') {
          child = argument.argumentExpression;
        }
      } else if (argument is Expression) {
        child = argument;
      }
    }
    if (child != null) {
      final probe = _TooltipChildProbe();
      child.accept(probe);
      if (message != null && probe.texts.contains(message)) {
        duplicates.add(offset);
      }
      if (probe.hasTooltip) nested.add(offset);
    }
  }

  static String? _literal(Expression expression) => switch (expression) {
    SimpleStringLiteral() => expression.value,
    AdjacentStrings() => expression.stringValue,
    _ => null,
  };
}

class _TooltipChildProbe extends RecursiveAstVisitor<void> {
  final texts = <String>{};
  bool hasTooltip = false;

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
      for (final argument in node.argumentList.arguments) {
        if (argument is Expression) {
          final literal = _TooltipRedundancyVisitor._literal(argument);
          if (literal != null) texts.add(literal);
        }
      }
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'Tooltip') hasTooltip = true;
    super.visitMethodInvocation(node);
  }
}

/// 子探测：一个子树里所有 `textTheme` 标识符位置。
class _TextThemeProbe extends RecursiveAstVisitor<void> {
  final offsets = <int>[];

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name == 'textTheme') offsets.add(node.offset);
    super.visitSimpleIdentifier(node);
  }
}
