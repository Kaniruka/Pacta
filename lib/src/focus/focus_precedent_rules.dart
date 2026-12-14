import 'dart:async';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_circle_icon_button.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_modal_sheet.dart';
import '../ui/pacta_popup_menu_button.dart';
import 'focus_chain_overview.dart';
import 'focus_flow_helpers.dart';
import 'focus_models.dart';

/// Full 下必为例 manager, opened from the Focus Chain first screen.
///
/// M3 Expressive 二级页：标题只在 AppBar 出现一次，规则说明收进右上角
/// 单层 `Tooltip` 的 ⓘ；正文只有 `PactaSectionHeader` + `PactaGroupedList`
/// 的分段白卡，新建动作独立成右下角扩展 FAB，不再和列表挤在同一张卡片里。
class PrecedentRulesPage extends StatefulWidget {
  const PrecedentRulesPage({super.key});

  @override
  State<PrecedentRulesPage> createState() => _PrecedentRulesPageState();
}

class _PrecedentRulesPageState extends State<PrecedentRulesPage> {
  final _cardKey = GlobalKey<PrecedentRulesCardState>();
  final _infoTooltipKey = GlobalKey<TooltipState>();

  @override
  Widget build(BuildContext context) {
    return PactaSurfaces.wrapIfMissing(
      context,
      Scaffold(
        appBar: AppBar(
          leading: const PactaBackButton(),
          title: const Text('下必为例'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: PactaSpacing.sm),
              // 只有一层 Tooltip：IconButton 不再自带第二个命名气泡；
              // Semantics 保留可读名称，读屏仍知道这是说明按钮。
              child: Semantics(
                label: '下必为例说明',
                button: true,
                child: Tooltip(
                  key: _infoTooltipKey,
                  triggerMode: TooltipTriggerMode.tap,
                  message: '专注中断时可直接选择或新建；规则含义由你自己判断。',
                  child: IconButton(
                    key: const ValueKey('precedent-rules-info'),
                    onPressed: () =>
                        _infoTooltipKey.currentState?.ensureTooltipVisible(),
                    icon: const Icon(
                      Icons.info_outline,
                      size: PactaIconSizes.md,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        // 推入式二级页统一顶对齐并限制正文宽度：桌面宽屏下与页面级卡片
        // 同一阅读节奏，不再横向撑满整块画布；20:9 长屏也不会被垂直居中
        // 压到页面中部。
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              padding: PactaSpacing.pageInsets(
                context,
                top: PactaSpacing.sm,
                bottom: 100,
              ),
              // 页面本身已有 AppBar 标题「下必为例」，卡片改称「共享规则」。
              children: [
                PrecedentRulesCard(
                  key: _cardKey,
                  showTitle: false,
                  showCreateButton: false,
                ),
              ],
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          key: const ValueKey('precedent-rules-create'),
          onPressed: () => _cardKey.currentState?.createRule(),
          icon: const Icon(Icons.add, size: PactaIconSizes.sm),
          label: const Text('新建规则'),
        ),
      ),
    );
  }
}

class PrecedentRulesCard extends ConsumerStatefulWidget {
  const PrecedentRulesCard({
    super.key,
    this.showTitle = true,
    this.showCreateButton = true,
  });

  /// 独立页已有 AppBar 标题时关掉卡片标题，避免同屏重复两次「下必为例」。
  final bool showTitle;

  /// 独立嵌入（没有页面级 FAB）时在分组末段提供一条设置式新建入口。
  final bool showCreateButton;

  @override
  ConsumerState<PrecedentRulesCard> createState() => PrecedentRulesCardState();
}

/// 规则卡状态：页面把「新建规则」FAB 的动作委托给这张卡，避免两处各写一遍
/// 编辑器调用与刷新逻辑。
class PrecedentRulesCardState extends ConsumerState<PrecedentRulesCard> {
  List<PrecedentRule> _rules = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rules = await ref.read(focusRepositoryProvider).getPrecedentRules();
      if (!mounted) return;
      setState(() {
        _rules = rules;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = formatUserError(error);
      });
    }
  }

  /// 供页面级 FAB 调用：与卡片内嵌的「新建规则」入口走同一条路径。
  Future<void> createRule() => _create();

  Future<void> _create() async {
    final text = await showTextEditor(
      context,
      title: '新建下必为例',
      label: '下必为例',
      initial: '',
      required: true,
    );
    if (text == null || !mounted) return;
    await _run(() async {
      await ref.read(focusRepositoryProvider).createPrecedentRule(text: text);
    });
  }

  Future<void> _edit(PrecedentRule rule) async {
    final text = await showTextEditor(
      context,
      title: '编辑下必为例',
      label: '下必为例',
      initial: rule.text,
      required: true,
    );
    if (text == null || !mounted) return;
    await _run(() async {
      await ref
          .read(focusRepositoryProvider)
          .updatePrecedentRule(ruleId: rule.id, text: text);
    });
  }

  Future<void> _delete(PrecedentRule rule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除下必为例？'),
        content: const Text('删除后不会再出现在新的中断操作中，已经确认的记录保留原文字。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: pactaDestructiveFilledButtonStyle(context),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(
      () => ref.read(focusRepositoryProvider).deletePrecedentRule(rule.id),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = formatUserError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      // 卡片可能被独立嵌进裸 MaterialApp 宿主（测试或预览）：补一层表面
      // 令牌，分段列表的卡片底色始终有定义。
      PactaSurfaces.wrapIfMissing(context, Builder(builder: _buildCard));

  Widget _buildCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PactaSectionHeader(
          title: widget.showTitle ? '下必为例' : '共享规则',
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          trailing: Text(
            '${_rules.length} 条',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ),
        ..._body(context, theme, colors),
      ],
    );
  }

  List<Widget> _body(
    BuildContext context,
    ThemeData theme,
    ColorScheme colors,
  ) {
    if (_loading) {
      return [
        // 加载态也走分段分组卡：与规则行、新建行保持同一张卡片语法，
        // 不再在卡外单独铺一段转圈区域。
        PactaGroupedList(
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: PactaSpacing.lg,
              ),
              horizontalTitleGap: PactaSpacing.md,
              minLeadingWidth: 32,
              leading: const SizedBox(
                width: 32,
                height: 32,
                child: Padding(
                  padding: EdgeInsets.all(PactaSpacing.sm),
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
              title: const Text('正在读取共享规则…'),
            ),
          ],
        ),
      ];
    }
    if (_rules.isEmpty) {
      // 空态与错误都收进分段卡：页面底部不再裸铺一段文字。
      return [
        PactaGroupedList(
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: PactaSpacing.lg,
              ),
              horizontalTitleGap: PactaSpacing.md,
              minLeadingWidth: 32,
              leading: focusChainIconWell(
                context,
                Icons.rule_outlined,
                emphasised: false,
              ),
              title: Text(
                _error ?? '还没有共享规则。',
                style: _error == null
                    ? theme.textTheme.bodyMedium
                    : theme.textTheme.bodyMedium?.copyWith(color: colors.error),
              ),
            ),
            if (widget.showCreateButton) _createTile(context),
          ],
        ),
      ];
    }
    return [
      PactaGroupedList(
        key: const ValueKey('precedent-rules-list'),
        children: [
          for (final rule in _rules) _ruleRow(context, theme, rule),
          if (widget.showCreateButton) _createTile(context),
        ],
      ),
      if (_error != null) ...[
        const SizedBox(height: PactaSpacing.sm),
        Text(
          _error!,
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.error),
        ),
      ],
    ];
  }

  /// 一条规则：整行点击编辑，右侧只留一颗溢出菜单。
  ///
  /// 与上方链记录、信号行共用 32dp 圆底图标井；文字左缘由统一的
  /// 32dp 井宽 + 12dp 间距决定，和新建行严格对齐。
  Widget _ruleRow(BuildContext context, ThemeData theme, PrecedentRule rule) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: PactaSpacing.lg),
        horizontalTitleGap: PactaSpacing.md,
        minLeadingWidth: 32,
        leading: focusChainIconWell(
          context,
          Icons.rule_outlined,
          emphasised: false,
        ),
        title: Text(rule.text, style: theme.textTheme.bodyLarge),
        trailing: PactaPopupMenuButton<String>(
          tooltip: '规则操作',
          icon: const Icon(Icons.more_vert, size: PactaIconSizes.compact),
          onSelected: (value) {
            switch (value) {
              case 'edit':
                unawaited(_edit(rule));
              case 'delete':
                unawaited(_delete(rule));
            }
          },
          items: const [
            PactaMenuItem(value: 'edit', label: '编辑'),
            PactaMenuItem(value: 'delete', label: '删除', destructive: true),
          ],
        ),
        onTap: _busy ? null : () => _edit(rule),
      );

  /// 独立嵌入时的设置式新建入口：与规则条目同属一个分段组，左缘与
  /// 规则行文字完全对齐，而不是靠 ListTile 默认的 40dp 前导宽另起一列。
  Widget _createTile(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: PactaSpacing.lg),
    horizontalTitleGap: PactaSpacing.md,
    minLeadingWidth: 32,
    leading: focusChainIconWell(context, Icons.add, emphasised: true),
    title: const Text('新建规则'),
    onTap: _busy ? null : _create,
  );
}
