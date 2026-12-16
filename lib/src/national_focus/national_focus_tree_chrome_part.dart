part of 'national_focus_tree_page.dart';

/// 全幅国策树画布的轻量浮层：顶部待确认横幅（N > 0 时出现）、右侧垂直工具坞
/// 与沉浸恢复按钮。画布本身不再被页头、工具栏、结算时间胶囊或外框占用。
///
/// 移动端底部与桌面右侧共用同一组工具入口、顺序与图标：只保留「更多 /
/// 适应屏幕 / 卡片库 / 新建」四枚入口，视图、隐藏控件与历史收进「更多」向上
/// 展开的 M3 菜单。亮色浮层取纯白卡片表面配柔和投影，暗色沿用
/// `surfaceContainerHigh` + 发丝描边；Android 单指平移画布时不叠加持续
/// `BackdropFilter`，避免整帧模糊拖慢平移。
const double _canvasDockActionExtent = 44;

/// 纵排工具坞的胶囊宽度：按钮加四周内边距，供画布取景扣除右侧占用。
const double _canvasDockSurfaceExtent =
    _canvasDockActionExtent + 2 * PactaSpacing.xs;

/// 确认横幅单行高度，供画布安全取景扣除顶部浮层占用。
const double _canvasConfirmBannerHeight = 56;

/// 悬浮胶囊表面：亮色纯白配单层柔和投影，暗色高不透明表面配发丝描边。
class _CanvasPillSurface extends StatelessWidget {
  const _CanvasPillSurface({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Material(
      color: dark ? colors.surfaceContainerHigh : colors.surface,
      elevation: 2,
      shadowColor: dark
          ? PactaSurfaces.glassShadowFarDark
          : PactaSurfaces.glassShadowFarLight,
      clipBehavior: Clip.antiAlias,
      shape: StadiumBorder(
        side: dark ? BorderSide(color: colors.outlineVariant) : BorderSide.none,
      ),
      child: Padding(
        padding: padding ?? const EdgeInsets.symmetric(horizontal: 12),
        child: child,
      ),
    );
  }
}

/// 顶部的确认横幅：与计划页待确认提醒同款的白卡单行，点击直接执行
/// 「一键确认今日」；N == 0 时完全隐藏，不用禁用按钮或「今日已确认」占位。
class _CanvasConfirmBanner extends StatelessWidget {
  const _CanvasConfirmBanner({
    required this.pendingCount,
    required this.confirming,
    required this.enabled,
    required this.onConfirm,
  });

  final int pendingCount;
  final bool confirming;
  final bool enabled;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    if (pendingCount == 0) {
      return const SizedBox.shrink();
    }
    return PactaSurfaces.wrapIfMissing(
      context,
      PactaGroupedList(
        children: [
          PactaDailyConfirmationTile(
            key: const ValueKey('national-focus-confirm-banner'),
            pendingCount: pendingCount,
            onTap: enabled && !confirming ? onConfirm : null,
          ),
        ],
      ),
    );
  }
}

/// 画布工具坞：移动端底部横排、桌面右侧纵排，两端共用同一组入口、顺序与
/// Lucide 线性图标——更多 `⋮` / 适应屏幕 / 卡片库 / 主操作 `+` 新建。视图、
/// 隐藏控件与历史收进「更多」向上展开的 M3 菜单，不在表面另占按钮。
class _CanvasToolDock extends StatelessWidget {
  const _CanvasToolDock({
    required this.vertical,
    required this.detailed,
    required this.viewEnabled,
    required this.createEnabled,
    required this.immersiveEnabled,
    required this.onToggleView,
    required this.onCreateCard,
    required this.onCreateGroup,
    required this.onLibrary,
    required this.onFit,
    required this.onOpenFailureRecords,
    required this.onImmersive,
  });

  /// 纵排（桌面右侧）；横排（移动端底部）。
  final bool vertical;
  final bool detailed;
  final bool viewEnabled;
  final bool createEnabled;
  final bool immersiveEnabled;
  final ValueChanged<bool> onToggleView;
  final VoidCallback onCreateCard;
  final VoidCallback onCreateGroup;
  final VoidCallback? onLibrary;
  final VoidCallback onFit;
  final VoidCallback onOpenFailureRecords;
  final VoidCallback onImmersive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final iconColor = colors.onSurface;
    final disabledIconColor = colors.onSurface.withValues(alpha: 0.38);
    Widget actionBox(Widget child) => SizedBox(
      width: _canvasDockActionExtent,
      height: _canvasDockActionExtent,
      child: child,
    );

    final controls = <Widget>[
      actionBox(
        PactaPopupMenuButton<String>(
          key: const ValueKey('national-focus-more-menu'),
          tooltip: '更多',
          dense: true,
          // 更多是横排左端、纵排顶端的首个入口；菜单向上展开，不遮挡
          // 同一工具坞里的其余按钮。
          preferAbove: true,
          icon: Icon(
            LucideIcons.moreVertical,
            size: PactaIconSizes.md,
            color: iconColor,
          ),
          onSelected: (value) {
            switch (value) {
              case 'view':
                onToggleView(!detailed);
              case 'immersive':
                onImmersive();
              case 'failures':
                onOpenFailureRecords();
            }
          },
          items: [
            PactaMenuItem(
              key: const ValueKey('national-focus-view-toggle'),
              value: 'view',
              label: '简约视图',
              icon: LucideIcons.layoutTemplate,
              enabled: viewEnabled,
              selected: !detailed,
            ),
            PactaMenuItem(
              key: const ValueKey('national-focus-immersive-toggle'),
              value: 'immersive',
              label: '隐藏控件',
              icon: LucideIcons.eyeOff,
              enabled: immersiveEnabled,
            ),
            const PactaMenuItem(
              key: ValueKey('national-focus-failures-entry'),
              value: 'failures',
              label: '历史',
              icon: LucideIcons.history,
            ),
          ],
        ),
      ),
      IconButton(
        key: const ValueKey('national-focus-dock-fit'),
        tooltip: '适应屏幕',
        constraints: const BoxConstraints.tightFor(
          width: _canvasDockActionExtent,
          height: _canvasDockActionExtent,
        ),
        padding: EdgeInsets.zero,
        icon: Icon(
          LucideIcons.maximize,
          size: PactaIconSizes.md,
          color: iconColor,
        ),
        onPressed: onFit,
      ),
      IconButton(
        key: const ValueKey('national-focus-library-entry'),
        tooltip: '卡片库',
        constraints: const BoxConstraints.tightFor(
          width: _canvasDockActionExtent,
          height: _canvasDockActionExtent,
        ),
        padding: EdgeInsets.zero,
        icon: Icon(
          LucideIcons.layoutList,
          size: PactaIconSizes.md,
          color: onLibrary == null ? disabledIconColor : iconColor,
        ),
        onPressed: onLibrary,
      ),
      actionBox(
        PactaPopupMenuButton<String>(
          key: const ValueKey('national-focus-create-menu'),
          enabled: createEnabled,
          tooltip: '新建',
          dense: true,
          // 新建是横排右端、纵排底端的末尾入口：横排向上、纵排向下展开，
          // 两种方向都不会盖住同一工具坞里的其余按钮。
          preferAbove: !vertical,
          iconBackgroundColor: createEnabled
              ? colors.primaryContainer
              : colors.surfaceContainerHighest,
          iconForegroundColor: createEnabled
              ? colors.onPrimaryContainer
              : disabledIconColor,
          icon: Icon(
            LucideIcons.plus,
            size: PactaIconSizes.md,
            color: createEnabled
                ? colors.onPrimaryContainer
                : disabledIconColor,
          ),
          onSelected: (value) {
            if (value == 'card') onCreateCard();
            if (value == 'group') onCreateGroup();
          },
          items: [
            PactaMenuItem(
              key: const ValueKey('national-focus-create-card-option'),
              value: 'card',
              label: '新建卡片',
              enabled: createEnabled,
            ),
            PactaMenuItem(
              key: const ValueKey('national-focus-create-group-option'),
              value: 'group',
              label: '新建国策组',
              enabled: createEnabled,
            ),
          ],
        ),
      ),
    ];

    return _CanvasPillSurface(
      key: const ValueKey('national-focus-tool-dock'),
      padding: const EdgeInsets.all(PactaSpacing.xs),
      child: Flex(
        direction: vertical ? Axis.vertical : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        children: controls,
      ),
    );
  }
}

/// 独立树页的沉浸恢复入口；嵌入外壳时由外壳在右下角绘制。
class _CanvasImmersiveRestore extends StatelessWidget {
  const _CanvasImmersiveRestore({required this.onRestore});

  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) => _CanvasPillSurface(
    padding: EdgeInsets.zero,
    child: IconButton(
      key: const ValueKey('national-focus-immersive-restore'),
      tooltip: '恢复控件',
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: Icon(
        Icons.visibility_outlined,
        size: PactaIconSizes.md,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      onPressed: onRestore,
    ),
  );
}

/// 放置模式提示：悬浮在顶部胶囊下方，不占用画布布局，并直接给出顶层位置。
class _CanvasPlacementBanner extends StatelessWidget {
  const _CanvasPlacementBanner({
    required this.cardName,
    required this.onPlaceTop,
    required this.onCancel,
  });

  final String cardName;
  final VoidCallback onPlaceTop;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return _CanvasPillSurface(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Icon(
              Icons.touch_app_outlined,
              size: PactaIconSizes.md,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: PactaSpacing.sm),
            Expanded(
              child: Text(
                '为「$cardName」选择位置：点顶层或一个节点。',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ),
            TextButton(
              key: const ValueKey('national-focus-place-top'),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: onPlaceTop,
              child: const Text('放到顶层'),
            ),
            IconButton(
              tooltip: '取消选择位置',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: onCancel,
              icon: const Icon(Icons.close, size: PactaIconSizes.md),
            ),
          ],
        ),
      ),
    );
  }
}

/// 轻量状态/错误提示：视图读写失败或事务错误只占一条悬浮胶囊，不推挤画布。
class _CanvasNotice extends StatelessWidget {
  const _CanvasNotice({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _CanvasPillSurface(
    padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: child,
    ),
  );
}
