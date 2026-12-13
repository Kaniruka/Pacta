part of 'app_shell.dart';

/// 自更新在外壳里的编排：冷启检查、提示节奏、强制锁屏与通知回跳安装。
///
/// 只做「何时弹什么」的决策；检查、下载与安装的状态机住在
/// `UpdateController`，外壳不复制任何一份状态。
extension _AppShellUpdateFlow on _AppShellState {
  /// 冷启动更新流程：先同步当前专注/预约状态再加载缓存清单，避免把进行中的
  /// 会话直接盖住；随后评估「本次更新内容」、读取云端策略并自动检查。
  Future<void> _startUpdateFlow() async {
    final controller = _updateController;
    if (controller == null) return;
    await _syncFocusStatus();
    if (!mounted) return;
    try {
      await controller.onColdStart();
    } catch (_) {
      // 更新是可选能力：任何异常都不能影响本地使用。
    }
    if (!mounted) return;
    _scheduleUpdateUi();
    await _consumePendingInstall();
  }

  void _onUpdateChanged() => _scheduleUpdateUi();

  /// 合并同一帧内的多次通知，只在可见状态真正变化时重建外壳。
  void _scheduleUpdateUi() {
    if (_updateUiScheduled || !mounted) return;
    _updateUiScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateUiScheduled = false;
      if (!mounted) return;
      final controller = _updateController;
      if (controller == null) return;
      final signature = [
        controller.checkPhase.name,
        controller.downloadPhase.name,
        controller.updateAvailable,
        controller.isForcedLocked,
        controller.isForcedDeferred,
        controller.whatsNewVisible,
      ].join(':');
      if (signature != _lastUpdateSignature) {
        _lastUpdateSignature = signature;
        _onUpdateVisibilityChanged();
      }
      _syncForcedDialog();
      unawaited(_maybeShowUpdatePrompt());
      unawaited(_maybeShowWhatsNew());
    });
  }

  /// 强制锁定以不可关闭的全屏弹层盖住所有路由，包括已经打开的上拉抽屉。
  void _syncForcedDialog() {
    final controller = _updateController;
    if (controller == null) return;
    if (controller.isForcedLocked && !_forcedDialogOpen) {
      _forcedDialogOpen = true;
      unawaited(
        showGeneralDialog<void>(
          context: context,
          barrierDismissible: false,
          barrierLabel: '需要更新',
          pageBuilder: (dialogContext, _, _) => ForcedUpdateOverlay(
            controller: controller,
            onOpenReleasePage: controller.openReleasePage,
            onOpenDownloadFolder: controller.openDownloadFolder,
          ),
        ).whenComplete(() {
          _forcedDialogOpen = false;
        }),
      );
    } else if (!controller.isForcedLocked && _forcedDialogOpen) {
      _forcedDialogOpen = false;
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  Future<void> _maybeShowUpdatePrompt() async {
    final controller = _updateController;
    if (controller == null || _updatePromptShown) return;
    if (controller.checkPhase != UpdateCheckPhase.updateAvailable) return;
    if (controller.isForcedLocked || controller.isForcedDeferred) return;
    if (controller.whatsNewVisible) return;
    if (!await controller.shouldPromptPreUpdate()) return;
    if (!mounted) return;
    _updatePromptShown = true;
    await showUpdatePromptSheet(context, controller);
  }

  Future<void> _maybeShowWhatsNew() async {
    final controller = _updateController;
    if (controller == null || _whatsNewShown) return;
    if (!controller.whatsNewVisible) return;
    // 等一次在线检查落定：能拿到 Release 正文时优先展示在线内容，离线或
    // 检查失败再由随包内容兜底。
    if (controller.checkPhase == UpdateCheckPhase.checking) return;
    _whatsNewShown = true;
    await showWhatsNewSheet(context, controller);
  }

  /// 用户从「下载完成」通知点回来时，安装包已经过校验，直接交给平台安装器。
  Future<void> _consumePendingInstall() async {
    final controller = _updateController;
    if (controller == null) return;
    try {
      await controller.consumePendingInstall();
    } catch (_) {
      // 安装交接失败时保留应用内「立即安装」入口。
    }
  }

  /// Windows 系统通知的点击路径：已完成下载就直接安装。
  Future<void> _installReadyUpdate() async {
    final controller = _updateController;
    if (controller == null) return;
    try {
      if (controller.readyToInstall) {
        await controller.installDownloaded();
      } else if (controller.isForcedLocked) {
        await controller.consumePendingInstall();
      }
    } catch (_) {
      // 安装被平台拒绝时保留应用内入口与回退链接。
    }
  }
}
