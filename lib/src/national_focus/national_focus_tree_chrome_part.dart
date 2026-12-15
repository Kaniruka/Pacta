part of 'national_focus_tree_page.dart';

/// 全幅国策树画布的轻量浮层：顶部确认胶囊（N > 0 时出现）、右侧垂直工具坞
/// 与沉浸恢复按钮。画布本身不再被页头、工具栏、结算时间胶囊或外框占用。
///
/// 移动端底部工具胶囊只保留「更多 / 适应屏幕 / 卡片库 / 新建」四枚入口，
/// 视图、隐藏控件与历史收进「更多」向上展开的 M3 菜单。亮色浮层取纯白卡片
/// 表面配柔和投影，暗色沿用 `surfaceContainerHigh` + 发丝描边；Android 单指
/// 平移画布时不叠加持续 `BackdropFilter`，避免整帧模糊拖慢平移。
const double _canvasControlMinSize = 48;

/// 移动端底部工具胶囊的单枚按钮边长。
const double _canvasMobileActionExtent = 44;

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

/// 顶部右侧的确认胶囊：有待确认节点时展示主色确认钮；N == 0 时完全隐藏，
/// 不再用禁用按钮或「今日已确认」占位打扰画布。
class _CanvasConfirmPill extends StatelessWidget {
  const _CanvasConfirmPill({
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
    return KeyedSubtree(
      key: const ValueKey('national-focus-confirm-pill'),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, _canvasControlMinSize),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: const StadiumBorder(),
        ),
        onPressed: enabled && !confirming ? onConfirm : null,
        icon: const Icon(Icons.done_all, size: PactaIconSizes.sm),
        label: Text('确认（$pendingCount）'),
      ),
    );
  }
}

/// 移动端底部居中短胶囊：只保留更多菜单、适应屏幕、卡片库与主操作 `+` 新建。
class _CanvasMobileToolDock extends StatelessWidget {
  const _CanvasMobileToolDock({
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
    return _CanvasPillSurface(
      key: const ValueKey('national-focus-tool-dock'),
      padding: const EdgeInsets.all(PactaSpacing.xs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: _canvasMobileActionExtent,
            height: _canvasMobileActionExtent,
            child: PactaPopupMenuButton<String>(
              key: const ValueKey('national-focus-more-menu'),
              tooltip: '更多',
              dense: true,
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
                  dividerBefore: true,
                ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey('national-focus-dock-fit'),
            tooltip: '适应屏幕',
            constraints: const BoxConstraints.tightFor(
              width: _canvasMobileActionExtent,
              height: _canvasMobileActionExtent,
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
              width: _canvasMobileActionExtent,
              height: _canvasMobileActionExtent,
            ),
            padding: EdgeInsets.zero,
            icon: Icon(
              LucideIcons.layoutList,
              size: PactaIconSizes.md,
              color: onLibrary == null ? disabledIconColor : iconColor,
            ),
            onPressed: onLibrary,
          ),
          SizedBox(
            width: _canvasMobileActionExtent,
            height: _canvasMobileActionExtent,
            child: PactaPopupMenuButton<String>(
              key: const ValueKey('national-focus-create-menu'),
              enabled: createEnabled,
              tooltip: '新建',
              dense: true,
              preferAbove: true,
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
        ],
      ),
    );
  }
}

/// 右侧垂直工具坞（桌面）：简洁/详细、新建、卡片库、适应屏幕、失败记录、
/// 沉浸画布。移动端使用 [_CanvasMobileToolDock]。
class _CanvasToolDock extends StatelessWidget {
  const _CanvasToolDock({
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
    Widget action({
      required Key key,
      required String tooltip,
      required IconData icon,
      required VoidCallback? onPressed,
    }) => IconButton(
      key: key,
      tooltip: tooltip,
      constraints: const BoxConstraints(
        minWidth: _canvasControlMinSize,
        minHeight: _canvasControlMinSize,
      ),
      icon: Icon(icon, size: PactaIconSizes.md, color: iconColor),
      onPressed: onPressed,
    );

    final controls = <Widget>[
      action(
        key: const ValueKey('national-focus-view-toggle'),
        tooltip: detailed ? '切到简洁视图' : '切到详细视图',
        icon: detailed ? Icons.view_agenda : Icons.view_agenda_outlined,
        onPressed: viewEnabled ? () => onToggleView(!detailed) : null,
      ),
      PactaPopupMenuButton<String>(
        key: const ValueKey('national-focus-create-menu'),
        enabled: createEnabled,
        tooltip: '新建',
        icon: Icon(Icons.add, size: PactaIconSizes.md, color: iconColor),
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
      action(
        key: const ValueKey('national-focus-library-entry'),
        tooltip: '卡片库',
        icon: Icons.library_books_outlined,
        onPressed: onLibrary,
      ),
      action(
        key: const ValueKey('national-focus-dock-fit'),
        tooltip: '适应屏幕',
        icon: Icons.fit_screen,
        onPressed: onFit,
      ),
      action(
        key: const ValueKey('national-focus-failures-entry'),
        tooltip: '失败记录',
        icon: LucideIcons.history,
        onPressed: onOpenFailureRecords,
      ),
      action(
        key: const ValueKey('national-focus-immersive-toggle'),
        tooltip: '沉浸画布',
        icon: Icons.visibility_off_outlined,
        onPressed: immersiveEnabled ? onImmersive : null,
      ),
    ];

    return _CanvasPillSurface(
      key: const ValueKey('national-focus-tool-dock'),
      padding: const EdgeInsets.symmetric(vertical: PactaSpacing.xs),
      child: Column(mainAxisSize: MainAxisSize.min, children: controls),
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
