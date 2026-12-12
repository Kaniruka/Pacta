part of 'app_shell.dart';

extension _DestinationLayout on PactaDestination {
  /// 全幅画布与分页目的地自己处理阅读线；外壳不先裁一层。
  ///
  /// 数据沿用原看板的 960dp 阅读线：它的两栏分析面按容器宽度排版，页头
  /// 也要与计划/我的停在同一左缘。
  bool get allowsFullWidth => switch (this) {
    PactaDestination.plan || PactaDestination.practice => true,
    PactaDestination.data || PactaDestination.my => false,
  };
}

extension _AppShellPages on _AppShellState {
  List<Widget> _buildDestinationPages({
    required CloudAutoUploadCoordinator? autoUpload,
    required NationalFocusRepository nationalFocusRepository,
  }) {
    // 启动告警只出现在用户设定的启动目的地上，并且只在它确实是首屏时；
    // 践行里的全幅国策树保持铺满，告警只叠在专注链视图上方。
    final onStartupDestination =
        _startupResolved && _destination == _startupDestination;
    final planAlerts =
        onStartupDestination && _startupDestination == PactaDestination.plan;
    final practiceAlerts =
        onStartupDestination &&
        _startupDestination == PactaDestination.practice &&
        _practiceView == PracticeView.focus;
    final dataAlerts =
        onStartupDestination && _startupDestination == PactaDestination.data;

    Widget withAlerts({required bool show, required Widget child}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (show)
          // 只留左右页边距：上下间距由每张有内容的提醒自己承担，没有提醒
          // 时这一块高度为零，页头不会比其他目的地低一档。
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: PactaSpacing.gutterFor(
                MediaQuery.sizeOf(context).width,
              ),
            ),
            child: StartupAlertsHost(onOpenNationalFocus: _openNationalFocus),
          ),
        Expanded(child: child),
      ],
    );

    return [
      withAlerts(
        show: planAlerts,
        child: PlanPage(
          displayTimeZoneLoader: () => resolveAccountDisplayTimeZoneId(
            ref.read(profileRepositoryProvider),
          ),
          navigationTarget: _planTarget,
        ),
      ),
      withAlerts(
        show: practiceAlerts,
        child: PracticePage(
          selected: _practiceView,
          onSelected: _selectPracticeView,
          nationalFocus: NationalFocusTreePage(
            key: ValueKey(ref.watch(authRepositoryProvider).currentUserId),
            userId: ref.watch(authRepositoryProvider).currentUserId,
            repository: nationalFocusRepository,
            onOpenAiAnalysis: _openNationalFocusAiAnalysis,
            onTodayConfirmed: autoUpload?.enqueue,
            onNotificationCapabilityUse: () => unawaited(
              _focusNotificationService.ensureNotificationPermissionForUse(),
            ),
            // 展示用账号时区；国策结算检查点按账号显示时区 04:00（未设时回落 Asia/Shanghai）。
            displayTimeZoneLoader: () => resolveAccountDisplayTimeZoneId(
              ref.read(profileRepositoryProvider),
            ),
            scheduleRepository: ref.watch(scheduleRepositoryProvider),
            scheduleGoalsLoader: () =>
                ref.read(taskRepositoryProvider).getGoals(includeDeleted: true),
          ),
          focusChain: const FocusChainPage(),
        ),
      ),
      withAlerts(
        show: dataAlerts,
        child: DataPage(
          onOpenNationalFocus: _openNationalFocus,
          onOpenPlanDay: _openPlanDay,
        ),
      ),
      MyPage(
        startupDestination: _startupDestination,
        onStartupDestinationChanged: _applyStartupDestination,
      ),
    ];
  }
}

/// 启动提醒宿主：账号显示时区与国策检查点时区都从资料流解析。
///
/// 资料流未就绪时用统一 fallback，提醒仍可读取本机记录；等账号时区到位
/// 后自动按新时区重画。
class StartupAlertsHost extends ConsumerWidget {
  const StartupAlertsHost({super.key, required this.onOpenNationalFocus});

  final VoidCallback onOpenNationalFocus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileRepository = ref.watch(profileRepositoryProvider);
    return StreamBuilder<ProfileAccount>(
      stream: profileRepository.watchProfile(),
      builder: (context, snapshot) {
        final displayZone = snapshot.hasData
            ? AccountTimeZones.effectiveId(snapshot.data!.displayTimeZoneId)
            : AccountTimeZones.fallbackId;
        final checkpointZone = snapshot.hasData
            ? AccountTimeZones.checkpointTimeZoneId(
                snapshot.data!.displayTimeZoneId,
              )
            : AccountTimeZones.defaultNationalFocusTimeZoneId;
        return PactaStartupAlerts(
          focusRepository: ref.watch(focusRepositoryProvider),
          nationalFocusRepository: ref.watch(nationalFocusRepositoryProvider),
          displayTimeZoneId: displayZone,
          checkpointTimeZoneId: checkpointZone,
          onOpenNationalFocus: onOpenNationalFocus,
        );
      },
    );
  }
}
