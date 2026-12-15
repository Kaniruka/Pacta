import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';

/// 菜单分组分隔线占用的一档高度。
const double _menuDividerHeight = PactaSpacing.md;

/// 提交给 [PactaPopupMenuButton] 的一条菜单项。
///
/// 只暴露菜单需要的语义：值、文案、可用性和危险色。字阶由菜单统一取
/// `labelLarge`，调用点不能逐项覆写。
class PactaMenuItem<T> {
  const PactaMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.enabled = true,
    this.destructive = false,
    this.selected = false,
    this.dividerBefore = false,
    this.key,
  });

  final T value;
  final String label;

  /// 菜单项前置线性图标；为空时只展示文字。
  final IconData? icon;

  final bool enabled;
  final bool destructive;
  final bool selected;

  /// 在该项上方绘制一条细分隔线，用于把同组动作与底部独立入口分开。
  final bool dividerBefore;

  final Key? key;
}

/// 全站打开中的弹出菜单计数。
///
/// `MenuAnchor` 不使用路由，分页与全局快捷键守卫无法通过 `ModalRoute` 判断
/// 菜单是否盖在上方；这里登记打开的菜单，守卫据此让方向键先归菜单。
abstract final class PactaPopupMenus {
  static int _openCount = 0;

  static bool get isOpen => _openCount > 0;

  static void _register() => _openCount++;

  static void _unregister() {
    if (_openCount > 0) _openCount--;
  }
}

/// 全站统一的弹出菜单按钮：`MenuAnchor` + 12dp 圆角 `MenuItemButton`。
///
/// 两种触发器都是真实按钮，形状与同排按钮一致：
/// - 传 [label] 时用 `TextButton`（stadium 状态层、紧凑密度），适合带文字的入口；
/// - 否则用 `IconButton`（圆形状态层、48dp 命中区）。
/// 组件不再接受任意 `child`，避免裸 `InkWell` 的直角焦点层与超高视觉盒回流。
///
/// 鼠标打开、再关闭菜单后，触发器会主动释放键盘焦点：桌面传统高亮模式下
/// 焦点环会一直留在触发器上，与用户当前悬停的邻居按钮形成两个高亮。
/// 键盘打开则保留焦点环，方向键与 Esc 仍从触发器继续工作。
class PactaPopupMenuButton<T> extends StatefulWidget {
  const PactaPopupMenuButton({
    super.key,
    required this.items,
    required this.onSelected,
    this.label,
    this.labelLeading,
    this.labelTrailing,
    this.labelBackgroundColor,
    this.labelForegroundColor,
    this.icon,
    this.iconBackgroundColor,
    this.iconForegroundColor,
    this.tooltip,
    this.enabled = true,
    this.dense = false,
    this.showDropdownIcon = false,
    this.preferAbove = false,
  }) : assert(items.length > 0, 'A popup menu needs at least one item.');

  final List<PactaMenuItem<T>> items;
  final ValueChanged<T>? onSelected;

  /// 文字触发器；与图标触发器互斥。文字已可见时不再另挂同文 tooltip。
  final String? label;

  /// 文字触发器行首图标。
  final Widget? labelLeading;

  /// 文字触发器行尾图标（例如下拉箭头）。
  final Widget? labelTrailing;

  /// 文字触发器可选胶囊底色（非空时以柔和实底胶囊按钮呈现）。
  final Color? labelBackgroundColor;

  /// 文字触发器可选前景色；为空时默认取 `colorScheme.onSurface`。
  final Color? labelForegroundColor;

  /// 图标触发器的图标；为空时使用默认 `more_vert`。尺寸由调用点从
  /// `PactaIconSizes` 传入。
  final Widget? icon;

  /// 图标触发器的可选圆形底色，用于主操作锚点（例如工具栏 `+` 新建）。
  final Color? iconBackgroundColor;

  /// 图标触发器的可选前景色；为空时沿用图标自身颜色。
  final Color? iconForegroundColor;

  /// 图标触发器的 tooltip；文字触发器不使用（文字已可见）。
  final String? tooltip;

  /// 工具栏等密集行使用：图标触发器视觉盒收到 40dp（命中区仍由
  /// `MaterialTapTargetSize.padded` 撑到 48dp），避免窄屏工具栏折行。
  final bool dense;

  /// 文字触发器是否带下拉能指：轻 tonal 胶囊 + 尾部 `arrow_drop_down`。
  ///
  /// 开启后视觉权重与同排「卡片库」等带图标入口对齐，读者不必先点开
  /// 菜单才知道这是视图切换器；仅对 [label] 触发器生效。
  final bool showDropdownIcon;

  /// 菜单向上展开：底部横排工具胶囊里的「新建」不得盖住同排按钮。
  final bool preferAbove;

  final bool enabled;

  @override
  State<PactaPopupMenuButton<T>> createState() =>
      _PactaPopupMenuButtonState<T>();
}

class _PactaPopupMenuButtonState<T> extends State<PactaPopupMenuButton<T>> {
  final FocusNode _triggerFocusNode = FocusNode(
    debugLabel: 'pacta-menu-trigger',
  );
  bool _open = false;
  bool _openedByPointer = false;
  bool _pointerActivatesNextTap = false;

  @override
  void dispose() {
    if (_open) PactaPopupMenus._unregister();
    _triggerFocusNode.dispose();
    super.dispose();
  }

  void _handleOpen() {
    if (_open) return;
    _open = true;
    _openedByPointer = _pointerActivatesNextTap;
    _pointerActivatesNextTap = false;
    PactaPopupMenus._register();
  }

  void _handleClose() {
    if (!_open) return;
    _open = false;
    final releaseFocus = _openedByPointer;
    _openedByPointer = false;
    PactaPopupMenus._unregister();
    if (releaseFocus) {
      // 指针打开再关闭后，MenuAnchor 会把焦点还给触发器；桌面传统高亮
      // 模式下这圈焦点层会一直留着，与用户当前悬停的邻居按钮形成两个
      // 高亮。指针用户不需要焦点环，下一帧主动释放；键盘打开则保留。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _triggerFocusNode.unfocus();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final popupTheme = theme.popupMenuTheme;
    final itemWidth = _resolveItemWidth(context);
    // 菜单项高度随字号增长；按最小 48dp 与当前字阶估算，向上展开时
    // 让菜单底边贴住触发器上缘。
    final itemHeight = math.max(
      48.0,
      MediaQuery.textScalerOf(context).scale(20) + 24,
    );
    final dividerCount = widget.items
        .skip(1)
        .where((item) => item.dividerBefore)
        .length;
    final menuHeight =
        itemHeight * widget.items.length +
        dividerCount * _menuDividerHeight +
        PactaSpacing.xs * 2 +
        PactaSpacing.xxs;
    final popupShape = popupTheme.shape;
    final menuShape = popupShape is OutlinedBorder
        ? popupShape
        : RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PactaSpacing.cardRadius),
          );
    final menuStyle = MenuStyle(
      backgroundColor: WidgetStatePropertyAll<Color?>(
        popupTheme.color ?? theme.colorScheme.surfaceContainerHigh,
      ),
      elevation: WidgetStatePropertyAll<double?>(popupTheme.elevation ?? 3),
      surfaceTintColor: WidgetStatePropertyAll<Color?>(
        popupTheme.surfaceTintColor ?? Colors.transparent,
      ),
      padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
        popupTheme.menuPadding ?? const EdgeInsets.all(PactaSpacing.xs),
      ),
      shape: WidgetStatePropertyAll<OutlinedBorder>(menuShape),
      alignment: widget.preferAbove
          ? AlignmentDirectional.topCenter
          : AlignmentDirectional.bottomEnd,
    );
    final itemStyle = ButtonStyle(
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PactaSpacing.menuItemRadius),
        ),
      ),
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: PactaSpacing.sm),
      ),
      minimumSize: WidgetStatePropertyAll<Size>(Size(itemWidth, 48)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );

    return Listener(
      onPointerDown: (_) => _pointerActivatesNextTap = true,
      child: MenuAnchor(
        style: menuStyle,
        clipBehavior: Clip.antiAlias,
        alignmentOffset: widget.preferAbove
            ? Offset(-itemWidth / 2, -menuHeight)
            : const Offset(0, PactaSpacing.xs),
        childFocusNode: _triggerFocusNode,
        onOpen: _handleOpen,
        onClose: _handleClose,
        menuChildren: [
          for (var index = 0; index < widget.items.length; index++) ...[
            if (widget.items[index].dividerBefore && index > 0)
              const Divider(height: _menuDividerHeight),
            MenuItemButton(
              key: widget.items[index].key,
              onPressed:
                  widget.enabled &&
                      widget.items[index].enabled &&
                      widget.onSelected != null
                  ? () => widget.onSelected!(widget.items[index].value)
                  : null,
              style: itemStyle.copyWith(
                foregroundColor: widget.items[index].destructive
                    ? WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.disabled)) {
                          return theme.colorScheme.onSurface.withValues(
                            alpha: 0.38,
                          );
                        }
                        return theme.colorScheme.error;
                      })
                    : widget.items[index].selected
                    ? WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.disabled)) {
                          return theme.colorScheme.onSurface.withValues(
                            alpha: 0.38,
                          );
                        }
                        return theme.colorScheme.primary;
                      })
                    : null,
              ),
              leadingIcon: widget.items[index].icon == null
                  ? null
                  : Icon(widget.items[index].icon, size: PactaIconSizes.sm),
              trailingIcon: widget.items[index].selected
                  ? Icon(
                      Icons.check,
                      size: PactaIconSizes.sm,
                      color: theme.colorScheme.primary,
                    )
                  : null,
              clipBehavior: Clip.antiAlias,
              child: Text(
                widget.items[index].label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
        builder: (context, controller, _) => _buildTrigger(context, controller),
      ),
    );
  }

  Widget _buildTrigger(BuildContext context, MenuController controller) {
    void toggle() {
      // 键盘激活不会收到 pointer down；这里清掉标志，防上一轮指针状态残留。
      if (!_pointerActivatesNextTap) _openedByPointer = false;
      if (controller.isOpen) {
        controller.close();
      } else {
        controller.open();
      }
    }

    final label = widget.label;
    if (label != null) {
      final theme = Theme.of(context);
      final dropdown = widget.showDropdownIcon;
      final filledPill = widget.labelBackgroundColor != null;
      final scheme = theme.colorScheme;
      return TextButton(
        focusNode: _triggerFocusNode,
        style: TextButton.styleFrom(
          foregroundColor: widget.labelForegroundColor ?? scheme.onSurface,
          backgroundColor:
              widget.labelBackgroundColor ??
              (dropdown ? scheme.surfaceContainerHigh : null),
          side: !filledPill && dropdown
              ? BorderSide(color: scheme.outlineVariant)
              : null,
          shape: (filledPill || dropdown) ? const StadiumBorder() : null,
          padding: filledPill
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
              : dropdown
              ? const EdgeInsets.fromLTRB(
                  PactaSpacing.sm + 2,
                  0,
                  PactaSpacing.xs,
                  0,
                )
              : const EdgeInsets.symmetric(horizontal: PactaSpacing.xs),
          minimumSize: filledPill ? const Size(48, 36) : const Size(48, 48),
          tapTargetSize: filledPill
              ? MaterialTapTargetSize.padded
              : MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        onPressed: widget.enabled ? toggle : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.labelLeading case final leading?) ...[
              leading,
              const SizedBox(width: PactaSpacing.xs),
            ],
            Text(label),
            if (widget.labelTrailing case final trailing?) ...[
              const SizedBox(width: PactaSpacing.xxs),
              trailing,
            ] else if (dropdown)
              Icon(
                Icons.arrow_drop_down,
                size: PactaIconSizes.sm,
                color: widget.enabled
                    ? scheme.onSurfaceVariant
                    : scheme.onSurface.withValues(alpha: 0.38),
              ),
          ],
        ),
      );
    }
    final styled =
        widget.iconBackgroundColor != null ||
        widget.iconForegroundColor != null;
    return IconButton(
      focusNode: _triggerFocusNode,
      tooltip: widget.tooltip,
      visualDensity: widget.dense ? VisualDensity.compact : null,
      style: styled
          ? IconButton.styleFrom(
              backgroundColor: widget.iconBackgroundColor,
              foregroundColor: widget.iconForegroundColor,
              shape: const CircleBorder(),
            )
          : null,
      onPressed: widget.enabled ? toggle : null,
      icon: widget.icon ?? const Icon(Icons.more_vert),
    );
  }

  /// 菜单项统一等宽，圆角高亮铺满整行；宽度按 `labelLarge` 实测最长文案。
  double _resolveItemWidth(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge;
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    var widest = 0.0;
    var hasSelected = false;
    var hasLeadingIcon = false;
    for (final item in widget.items) {
      if (item.selected) hasSelected = true;
      if (item.icon != null) hasLeadingIcon = true;
      painter.text = TextSpan(text: item.label, style: style);
      painter.layout();
      widest = math.max(widest, painter.width);
    }
    painter.dispose();
    // 菜单左右各 4dp 内缘；条目自身左右各 8dp 内缘；带前置图标或勾选项
    // 再预留图标与间距。
    final leadingExtra = hasLeadingIcon
        ? PactaIconSizes.sm + PactaSpacing.md
        : 0;
    final trailingExtra = hasSelected ? PactaIconSizes.sm + PactaSpacing.sm : 0;
    return math.max(
      104.0,
      widest + PactaSpacing.sm * 2 + leadingExtra + trailingExtra,
    );
  }
}
