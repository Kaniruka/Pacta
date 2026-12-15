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
    required NationalFocusRepository nationalFocusRepository,
  }) {
    // 启动告警只出现在用户设定的启动目的地上，并且只在它确实是首屏时。
    // 践行默认落在国策树，告警因此叠在践行目的地顶部（树或专注链都一样），
    // 有告警时画布让出这一条高度，没有告警时整块高度为零。
    final onStartupDestination =
        _startupResolved && _destination == _startupDestination;
    final planAlerts =
        onStartupDestination && _startupDestination == PactaDestination.plan;
    final practiceAlerts =
        onStartupDestination &&
        _startupDestination == PactaDestination.practice;
    final dataAlerts =
        onStartupDestination && _startupDestination == PactaDestination.data;

    Widget startupAlerts(
      bool show, {
      double bottomSpacing = PactaSpacing.md,
      bool showDailyConfirmation = true,
    }) => show
        ? StartupAlertsHost(
            onOpenNationalFocus: _openNationalFocus,
            bottomSpacing: bottomSpacing,
            showDailyConfirmation: showDailyConfirmation,
          )
        : const SizedBox.shrink();

    return [
      PlanPage(
        displayTimeZoneLoader: () => resolveAccountDisplayTimeZoneId(
          ref.read(profileRepositoryProvider),
        ),
        navigationTarget: _planTarget,
        startupAlerts: planAlerts ? startupAlerts(true) : null,
      ),
      PracticePage(
        selected: _practiceView,
        onSelected: _selectPracticeView,
        immersive: _canvasImmersive,
        nationalFocus: NationalFocusTreePage(
          key: ValueKey(ref.watch(authRepositoryProvider).currentUserId),
          userId: ref.watch(authRepositoryProvider).currentUserId,
          repository: nationalFocusRepository,
          onNotificationCapabilityUse: () => unawaited(
            _focusNotificationService.ensureNotificationPermissionForUse(),
          ),
          // 展示用账号时区；国策结算检查点按账号显示时区 04:00（未设时回落 Asia/Shanghai）。
          displayTimeZoneLoader: () => resolveAccountDisplayTimeZoneId(
            ref.read(profileRepositoryProvider),
          ),
          scheduleRepository: ref.watch(scheduleRepositoryProvider),
          // R7 手动点亮日志：只在用户手动新点亮/复亮时追加，数据页据此画金点。
          lightingLogRepository: ref.watch(lightingLogRepositoryProvider),
          scheduleGoalsLoader: () =>
              ref.read(taskRepositoryProvider).getGoals(includeDeleted: true),
          startupAlerts: practiceAlerts
              ? startupAlerts(
                  true,
                  bottomSpacing: 0,
                  showDailyConfirmation: false,
                )
              : null,
        ),
        focusChain: FocusChainPage(
          startupAlerts: practiceAlerts ? startupAlerts(true) : null,
        ),
      ),
      DataPage(
        isActive: _destination == PactaDestination.data,
        startupAlerts: dataAlerts ? startupAlerts(true) : null,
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
  const StartupAlertsHost({
    super.key,
    required this.onOpenNationalFocus,
    this.bottomSpacing = PactaSpacing.md,
    this.showDailyConfirmation = true,
  });

  final VoidCallback onOpenNationalFocus;
  final double bottomSpacing;
  final bool showDailyConfirmation;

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
          bottomSpacing: bottomSpacing,
          showDailyConfirmation: showDailyConfirmation,
        );
      },
    );
  }
}
