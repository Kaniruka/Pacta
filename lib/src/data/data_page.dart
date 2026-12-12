import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../board/board_calendar_controller.dart';
import '../board/board_heat_calendar_view.dart';
import '../focus/focus_chain_page.dart' show FocusHistoryPage;
import '../focus/focus_models.dart';
import '../focus/focus_repository.dart';
import '../national_focus/national_focus_lighting_log_repository.dart';
import '../national_focus/national_focus_models.dart';
import '../national_focus/national_focus_repository.dart';
import '../profile/profile_overview.dart';
import '../profile/profile_repository.dart';
import '../profile/profile_statistics_pages.dart';
import '../tasks/task_repository.dart';
import '../theme/pacta_spacing.dart';
import '../time/account_time_zone.dart';
import '../ui/pacta_focus_heat_legend.dart';
import '../ui/pacta_page_header.dart';
import 'data_day_retrospective.dart';
import 'data_summary_cards.dart';
import 'data_trend.dart';

/// 数据目的地：只读的分析与回溯页（ADR 0015）。
///
/// 顶部 KPI 摘要（本月有效专注、国策点亮/内化、链连击），中部纯专注热力
/// 月历（无安排点、无格内“今”字；金点=当天新点亮国策，珊瑚红点=国策失败），
/// 右侧/下方是所选日回溯与 7/30 天专注时长趋势。页面不写任何业务数据：
/// 月份切换、点选日期与下钻都只改变本地展示状态或打开只读页面。
class DataPage extends ConsumerStatefulWidget {
  const DataPage({super.key});

  @override
  ConsumerState<DataPage> createState() => _DataPageState();
}

class _DataPageState extends ConsumerState<DataPage> {
  var _projectionGeneration = 0;
  int _trendDays = 7;
  BoardCalendarController? _controller;
  Object? _controllerKey;
  Stream<FocusMonthMetrics>? _monthStream;
  Object? _monthStreamKey;
  Stream<List<NationalFocusCard>>? _cardsStream;
  Object? _cardsStreamKey;
  Stream<List<FocusSession>>? _sessionsStream;
  Object? _sessionsStreamKey;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _retryProjection() {
    if (!mounted) return;
    setState(() => _projectionGeneration += 1);
  }

  BoardCalendarController _controllerFor({
    required ProfileRepository profileRepository,
    required FocusRepository focusRepository,
    required NationalFocusRepository nationalFocusRepository,
    required NationalFocusLightingLogRepository? lightingLogRepository,
  }) {
    final key = (
      profileRepository,
      focusRepository,
      nationalFocusRepository,
      lightingLogRepository,
      _projectionGeneration,
    );
    final existing = _controller;
    if (existing != null && key == _controllerKey) return existing;
    existing?.dispose();
    final controller = BoardCalendarController(
      profileRepository: profileRepository,
      taskRepository: _unavailableTasks,
      focusRepository: focusRepository,
      nationalFocusRepository: nationalFocusRepository,
      scheduleRepository: null,
      lightingLogRepository: lightingLogRepository,
      now: ref.read(displayClockProvider),
    );
    _controller = controller;
    _controllerKey = key;
    return controller;
  }

  Stream<FocusMonthMetrics> _monthMetrics(
    FocusRepository repository,
    String timeZoneId,
    DateTime month,
  ) {
    final key = (repository, timeZoneId, month.year, month.month);
    if (_monthStreamKey == key) return _monthStream!;
    _monthStreamKey = key;
    _monthStream = repository.watchMonthMetrics(
      timeZoneId: timeZoneId,
      month: month,
    );
    return _monthStream!;
  }

  Stream<List<NationalFocusCard>> _cards(ProfileOverviewSource source) {
    if (identical(_cardsStreamKey, source)) return _cardsStream!;
    _cardsStreamKey = source;
    // asBroadcastStream：每次重建页面都可能重新监听；暂停而不是取消底层
    // 订阅，避免反复重算整棵卡片投影。
    _cardsStream = source.watchCards().asBroadcastStream(
      onCancel: (subscription) => subscription.resume(),
    );
    return _cardsStream!;
  }

  Stream<List<FocusSession>> _sessions(FocusRepository repository) {
    if (identical(_sessionsStreamKey, repository)) return _sessionsStream!;
    _sessionsStreamKey = repository;
    _sessionsStream = repository.watchSessions().asBroadcastStream(
      onCancel: (subscription) => subscription.resume(),
    );
    return _sessionsStream!;
  }

  @override
  Widget build(BuildContext context) {
    final focusRepository = ref.watch(focusRepositoryProvider);
    final nationalFocusRepository = ref.watch(nationalFocusRepositoryProvider);
    final profileRepository = ref.watch(profileRepositoryProvider);
    final lightingLogRepository = ref.watch(lightingLogRepositoryProvider);
    final overview = ref.watch(profileOverviewSourceProvider);
    final controller = _controllerFor(
      profileRepository: profileRepository,
      focusRepository: focusRepository,
      nationalFocusRepository: nationalFocusRepository,
      lightingLogRepository: lightingLogRepository,
    );
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        final zoneId = state.displayTimeZoneId;
        final currentMonth = state.currentMonthInZone;
        return StreamBuilder<List<FocusSession>>(
          stream: _sessions(focusRepository),
          builder: (context, sessionsSnapshot) =>
              StreamBuilder<List<NationalFocusCard>>(
                stream: _cards(overview),
                builder: (context, cardsSnapshot) =>
                    StreamBuilder<FocusMonthMetrics>(
                      stream: zoneId == null
                          ? null
                          : _monthMetrics(
                              focusRepository,
                              zoneId,
                              currentMonth,
                            ),
                      builder: (context, monthlySnapshot) => _buildContent(
                        context,
                        controller: controller,
                        overview: overview,
                        nationalFocusRepository: nationalFocusRepository,
                        monthly: monthlySnapshot.data,
                        monthlyLoading:
                            monthlySnapshot.connectionState ==
                            ConnectionState.waiting,
                        monthlyFailed: monthlySnapshot.hasError,
                        cards: cardsSnapshot.data,
                        cardsLoading:
                            cardsSnapshot.connectionState ==
                            ConnectionState.waiting,
                        cardsFailed: cardsSnapshot.hasError,
                        sessions: sessionsSnapshot.data,
                        sessionsLoading:
                            sessionsSnapshot.connectionState ==
                            ConnectionState.waiting,
                        sessionsFailed: sessionsSnapshot.hasError,
                      ),
                    ),
              ),
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required BoardCalendarController controller,
    required ProfileOverviewSource overview,
    required NationalFocusRepository nationalFocusRepository,
    required FocusMonthMetrics? monthly,
    required bool monthlyLoading,
    required bool monthlyFailed,
    required List<NationalFocusCard>? cards,
    required bool cardsLoading,
    required bool cardsFailed,
    required List<FocusSession>? sessions,
    required bool sessionsLoading,
    required bool sessionsFailed,
  }) {
    final state = controller.state;
    final gutter = PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width);
    final bottomPadding =
        PactaSpacing.xl +
        PactaSpacing.xs +
        MediaQuery.paddingOf(context).bottom;
    void openFocusHistory() => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FocusHistoryPage()));
    void openNationalFocusStats() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NationalFocusStatisticsPage(overview: overview),
      ),
    );
    final kpiSection = DataKpiSection(
      monthly: monthly,
      monthlyLoading: monthlyLoading,
      monthlyFailed: monthlyFailed,
      cards: cards,
      cardsLoading: cardsLoading,
      cardsFailed: cardsFailed,
      sessions: sessions,
      sessionsLoading: sessionsLoading,
      sessionsFailed: sessionsFailed,
      onOpenFocusHistory: openFocusHistory,
      onOpenNationalFocusStats: openNationalFocusStats,
    );
    final heatmap = Card(
      key: const ValueKey('data-heatmap-card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.only(top: PactaSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BoardHeatCalendarView(
              calendar: state,
              onShowMonth: controller.showMonth,
              onRetryProjection: _retryProjection,
              onSelectDay: (date) => controller.selectDay(date.day),
            ),
            const SizedBox(height: PactaSpacing.md),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: PactaSpacing.lg),
              child: const PactaFocusHeatLegend(),
            ),
          ],
        ),
      ),
    );
    final retrospective = DataDayRetrospective(
      calendar: state,
      cards: cards ?? const <NationalFocusCard>[],
      nationalFocusRepository: nationalFocusRepository,
      now: ref.read(displayClockProvider),
    );
    final trend = DataTrendCard(
      child: _buildTrend(sessions, sessionsLoading, sessionsFailed),
    );
    final sideColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        retrospective,
        const SizedBox(height: PactaSpacing.md),
        trend,
      ],
    );
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final split = constraints.maxWidth >= 880;
        if (!split) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heatmap,
              const SizedBox(height: PactaSpacing.md),
              retrospective,
              const SizedBox(height: PactaSpacing.md),
              trend,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: heatmap),
            const SizedBox(width: PactaSpacing.lg),
            Expanded(flex: 2, child: sideColumn),
          ],
        );
      },
    );
    return ListView(
      key: const ValueKey('data-page'),
      padding: EdgeInsets.fromLTRB(
        gutter,
        PactaSpacing.lg,
        gutter,
        bottomPadding,
      ),
      children: [
        const PactaPageHeader(title: '数据'),
        kpiSection,
        const SizedBox(height: PactaSpacing.lg),
        content,
      ],
    );
  }

  Widget _buildTrend(List<FocusSession>? sessions, bool loading, bool failed) {
    if (failed) return const DataTrendPlaceholder(message: '暂时不能读取专注记录。');
    if (sessions == null) {
      return DataTrendPlaceholder(
        message: loading ? '正在读取专注记录…' : '暂时不能读取专注记录。',
      );
    }
    final zoneId =
        _controller?.state.displayTimeZoneId ?? AccountTimeZones.fallbackId;
    final now = ref.read(displayClockProvider)();
    final bars = computeDataTrendBars(
      sessions: sessions,
      timeZoneId: zoneId,
      nowUtc: now.toUtc(),
      days: _trendDays,
    );
    return DataTrendBars(
      bars: bars,
      days: _trendDays,
      onDaysChanged: (days) => setState(() => _trendDays = days),
    );
  }
}

const _unavailableTasks = UnavailableTaskRepository();
