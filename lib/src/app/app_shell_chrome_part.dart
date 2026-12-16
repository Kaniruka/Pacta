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

/// 账号停用横幅：新业务与同步暂停，本机流程按原时间线继续。
///
/// 自带顶部 `SafeArea`：全幅画布目的地放开外壳的安全区后，横幅仍需
/// 从状态栏下方开始。
class _SuspendedUserBanner extends StatelessWidget {
  const _SuspendedUserBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SafeArea(
      bottom: false,
      child: Material(
        color: colors.errorContainer,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: PactaSpacing.gutterFor(
              MediaQuery.sizeOf(context).width,
            ),
            vertical: PactaSpacing.md,
          ),
          child: Row(
            children: [
              Icon(Icons.pause_circle_outline, color: colors.onErrorContainer),
              const SizedBox(width: PactaSpacing.md),
              Expanded(
                child: Text(
                  '此用户已停用。新业务操作和同步已暂停；本机保留的流程仍按原时间线继续，恢复后再同步。',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 沉浸画布唯一保留的恢复入口：右下角 40dp 圆形静默浮钮。
class _ImmersiveRestoreButton extends StatelessWidget {
  const _ImmersiveRestoreButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => PactaCircleIconButton(
    key: const ValueKey('national-focus-immersive-restore'),
    tooltip: '恢复控件',
    icon: Icons.visibility_outlined,
    onPressed: onPressed,
  );
}
