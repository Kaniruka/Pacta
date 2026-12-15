part of 'app_shell.dart';

/// 外壳顶层布局块：桌面导航栏、阅读线约束与沉浸恢复浮钮。
extension _AppShellChrome on _AppShellState {
  Widget _buildShellBody(
    BuildContext context, {
    required bool wide,
    required Widget content,
  }) => Row(
    children: [
      if (wide) ...[
        SafeArea(
          child: NavigationRail(
            selectedIndex: _destination.index,
            labelType: NavigationRailLabelType.all,
            // 四个目的地垂直居中：桌面首屏不再在左上角挤成一列。
            groupAlignment: 0.0,
            onDestinationSelected: (value) =>
                _selectDestination(pactaDestinations[value]),
            destinations: [
              for (final item in pactaDestinations)
                NavigationRailDestination(
                  icon: item == PactaDestination.my
                      ? PactaNavAvatar(
                          bytes: _profileAvatarBytes,
                          selected: false,
                        )
                      : Icon(item.icon),
                  selectedIcon: item == PactaDestination.my
                      ? PactaNavAvatar(
                          bytes: _profileAvatarBytes,
                          selected: true,
                        )
                      : Icon(item.selectedIcon),
                  label: Text(item.label),
                ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
      ],
      Expanded(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              // 国策树、计划与数据自己按阅读线内居中：外壳不再先裁一层，
              // 分页视图才能铺满整窗宽度接住鼠标横拖与触控板横滑。
              maxWidth: _destination.allowsFullWidth
                  ? double.infinity
                  : PactaSpacing.maxContentWidth,
            ),
            child: content,
          ),
        ),
      ),
    ],
  );
}

/// 滚动页面底部的渐隐遮罩：压住从悬浮胶囊四角与两侧露出的卡片边缘，
/// 同时保留胶囊上方的滚动内容通透可见。
class _BottomNavScrim extends StatelessWidget {
  const _BottomNavScrim({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      key: const ValueKey('bottom-nav-scrim'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0),
            color.withValues(alpha: 0.55),
            color,
          ],
          stops: const [0, 0.55, 1],
        ),
      ),
    ),
  );
}

/// 沉浸画布唯一保留的恢复入口：右下角 40dp 圆形静默浮钮。
class _ImmersiveRestoreButton extends StatelessWidget {
  const _ImmersiveRestoreButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      elevation: 2,
      shadowColor: colors.shadow,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        key: const ValueKey('national-focus-immersive-restore'),
        tooltip: '恢复控件',
        constraints: const BoxConstraints.tightFor(width: 40, height: 40),
        padding: EdgeInsets.zero,
        icon: Icon(
          Icons.visibility_outlined,
          size: PactaIconSizes.compact,
          color: colors.onSurface,
        ),
        onPressed: onPressed,
      ),
    );
  }
}
