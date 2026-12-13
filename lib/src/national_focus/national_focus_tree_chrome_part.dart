part of 'national_focus_tree_page.dart';

/// 全幅国策树画布的轻量浮层：顶部状态/确认胶囊、右侧垂直工具坞与沉浸恢复
/// 按钮。画布本身不再被页头、工具栏、结算横幅或外框占用。
///
/// 所有浮层表面都是高不透明 `surfaceContainerHigh` + 发丝描边 + 轻投影，
/// Android 单指平移画布时不叠加持续 `BackdropFilter`，避免整帧模糊拖慢平移。
const double _canvasControlMinSize = 48;

/// 悬浮胶囊表面：高不透明、发丝描边、轻投影。
class _CanvasPillSurface extends StatelessWidget {
  const _CanvasPillSurface({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      elevation: 2,
      shadowColor: colors.shadow,
      clipBehavior: Clip.antiAlias,
      shape: StadiumBorder(side: BorderSide(color: colors.outlineVariant)),
      child: Padding(
        padding: padding ?? const EdgeInsets.symmetric(horizontal: 12),
        child: child,
      ),
    );
  }
}

/// 顶部左侧的结算状态胶囊：只保留「每日结算 04:00」这类瞬时信息。
class _CanvasStatusPill extends StatelessWidget {
  const _CanvasStatusPill({super.key, required this.summary});

  final String summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return _CanvasPillSurface(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _canvasControlMinSize),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.schedule,
              size: PactaIconSizes.sm,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: PactaSpacing.xs),
            Flexible(
              child: Text(
                summary,
                key: const ValueKey('national-focus-checkpoint-summary'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 顶部右侧的确认胶囊：有待确认节点时为高权重主色按钮，N == 0 时退成
/// 安静的「今日已确认」状态胶囊，不再以禁用主按钮占位。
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
    final colors = Theme.of(context).colorScheme;
    return KeyedSubtree(
      key: const ValueKey('national-focus-confirm-pill'),
      child: pendingCount == 0
          ? _CanvasPillSurface(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: _canvasControlMinSize,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: PactaIconSizes.sm,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: PactaSpacing.xs),
                    Text('今日已确认', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            )
          : FilledButton.icon(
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

/// 右侧垂直工具坞：简洁/详细、新建、卡片库、适应屏幕、更多（失败记录）、
/// 沉浸画布。沉浸切换内嵌在坞内，画布左下角不再出现任何游离胶囊。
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
    required this.onOpenAiAnalysis,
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
  final VoidCallback? onOpenAiAnalysis;
  final VoidCallback onImmersive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final iconColor = colors.onSurface;
    return _CanvasPillSurface(
      padding: const EdgeInsets.symmetric(vertical: PactaSpacing.xs),
      child: Column(
        key: const ValueKey('national-focus-tool-dock'),
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const ValueKey('national-focus-view-toggle'),
            tooltip: detailed ? '切到简洁视图' : '切到详细视图',
            constraints: const BoxConstraints(
              minWidth: _canvasControlMinSize,
              minHeight: _canvasControlMinSize,
            ),
            icon: Icon(
              detailed ? Icons.view_agenda : Icons.view_agenda_outlined,
              size: PactaIconSizes.md,
              color: iconColor,
            ),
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
          IconButton(
            key: const ValueKey('national-focus-library-entry'),
            tooltip: '卡片库',
            constraints: const BoxConstraints(
              minWidth: _canvasControlMinSize,
              minHeight: _canvasControlMinSize,
            ),
            icon: Icon(
              Icons.library_books_outlined,
              size: PactaIconSizes.md,
              color: iconColor,
            ),
            onPressed: onLibrary,
          ),
          IconButton(
            key: const ValueKey('national-focus-dock-fit'),
            tooltip: '适应屏幕',
            constraints: const BoxConstraints(
              minWidth: _canvasControlMinSize,
              minHeight: _canvasControlMinSize,
            ),
            icon: Icon(
              Icons.fit_screen,
              size: PactaIconSizes.md,
              color: iconColor,
            ),
            onPressed: onFit,
          ),
          PactaPopupMenuButton<String>(
            key: const ValueKey('national-focus-more-menu'),
            tooltip: '更多',
            icon: Icon(
              Icons.more_vert,
              size: PactaIconSizes.md,
              color: iconColor,
            ),
            onSelected: (value) {
              if (value == 'records') onOpenFailureRecords();
              if (value == 'ai') onOpenAiAnalysis?.call();
            },
            items: [
              const PactaMenuItem(value: 'records', label: '失败记录'),
              if (onOpenAiAnalysis != null)
                const PactaMenuItem(value: 'ai', label: '开放能力'),
            ],
          ),
          IconButton(
            key: const ValueKey('national-focus-immersive-toggle'),
            tooltip: '沉浸画布',
            constraints: const BoxConstraints(
              minWidth: _canvasControlMinSize,
              minHeight: _canvasControlMinSize,
            ),
            icon: Icon(
              Icons.visibility_off_outlined,
              size: PactaIconSizes.md,
              color: iconColor,
            ),
            onPressed: immersiveEnabled ? onImmersive : null,
          ),
        ],
      ),
    );
  }
}

/// 沉浸画布唯一保留的恢复入口：停在与工具坞相同的右缘中部。
class _CanvasImmersiveRestore extends StatelessWidget {
  const _CanvasImmersiveRestore({required this.onRestore});

  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) => _CanvasPillSurface(
    padding: EdgeInsets.zero,
    child: IconButton(
      key: const ValueKey('national-focus-immersive-restore'),
      tooltip: '显示画布控件',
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
