import 'dart:async';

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

/// 键相等的查询流只构造一次，页面重建时复用同一条订阅。
class _CachedStream<T> {
  Object? _key;
  Stream<T>? _stream;

  void clear() {
    _key = null;
    _stream = null;
  }

  Stream<T> resolve(Object key, Stream<T> Function() create) {
    final existing = _stream;
    if (existing != null && _key == key) return existing;
    _key = key;
    return _stream = create();
  }
}

/// 数据目的地：只读的分析与回溯页（ADR 0015）。
///
/// 顶部 KPI 摘要（本月有效专注、国策点亮/内化、链连击），中部纯专注热力
/// 月历（无安排点、无格内“今”字；金点=当天新点亮国策，珊瑚红点=国策失败），
/// 右侧/下方是所选日回溯与 7/30 天专注时长趋势。页面不写任何业务数据：
/// 月份切换、点选日期与下钻都只改变本地展示状态或打开只读页面。
class DataPage extends ConsumerStatefulWidget {
  const DataPage({super.key, this.isActive = true, this.startupAlerts});

  final bool isActive;
  final Widget? startupAlerts;

  @override
  ConsumerState<DataPage> createState() => _DataPageState();
}

class _DataPageState extends ConsumerState<DataPage> {
  var _projectionGeneration = 0;
  int _trendDays = 7;
  final GlobalKey _retrospectiveKey = GlobalKey();
  BoardCalendarController? _controller;
  Object? _controllerKey;
  final _monthStream = _CachedStream<FocusMonthMetrics>();
  final _cardsStream = _CachedStream<List<NationalFocusCard>>();

  FocusRepository? _sessionsRepo;
  int _sessionsGeneration = -1;
  StreamSubscription<List<FocusSession>>? _sessionsSub;
  List<FocusSession>? _sessions;
  bool _sessionsLoading = true;
  bool _sessionsFailed = false;
  AppointmentChainRecord? _appointmentRecord;

  @override
  void didUpdateWidget(covariant DataPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive && _sessionsRepo != null) {
      unawaited(_loadAppointmentRecord(_sessionsRepo!, _sessionsGeneration));
    }
  }

  @override
  void dispose() {
    unawaited(_sessionsSub?.cancel());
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
  ) => _monthStream.resolve((
    repository,
    timeZoneId,
    month.year,
    month.month,
    _projectionGeneration,
  ), () => repository.watchMonthMetrics(timeZoneId: timeZoneId, month: month));

  Stream<List<NationalFocusCard>> _cards(ProfileOverviewSource source) =>
      _cardsStream.resolve((source, _projectionGeneration), source.watchCards);

  void _ensureSessionsSubscription(FocusRepository repository) {
    if (identical(_sessionsRepo, repository) &&
        _sessionsGeneration == _projectionGeneration) {
      return;
    }
    unawaited(_sessionsSub?.cancel());
    _sessionsRepo = repository;
    final generation = _projectionGeneration;
    _sessionsGeneration = generation;
    _sessions = null;
    _sessionsLoading = true;
    _sessionsFailed = false;
    _appointmentRecord = null;
    _sessionsSub = repository.watchSessions().listen(
      (sessions) {
        if (!mounted ||
            !identical(_sessionsRepo, repository) ||
            _sessionsGeneration != generation) {
          return;
        }
        setState(() {
          _sessions = sessions;
          _sessionsLoading = false;
          _sessionsFailed = false;
        });
        if (widget.isActive) {
          unawaited(_loadAppointmentRecord(repository, generation));
        }
      },
      onError: (Object _) {
        if (!mounted ||
            !identical(_sessionsRepo, repository) ||
            _sessionsGeneration != generation) {
          return;
        }
        setState(() {
          _sessionsLoading = false;
          _sessionsFailed = true;
        });
      },
    );
  }

  Future<void> _loadAppointmentRecord(
    FocusRepository repository,
    int generation,
  ) async {
    try {
      final record = await repository.getAppointmentChainRecord();
      if (!mounted ||
          !identical(_sessionsRepo, repository) ||
          _sessionsGeneration != generation) {
        return;
      }
      setState(() => _appointmentRecord = record);
    } catch (_) {
      // 预约连击读取失败时保持可降级展示，不阻断整个数据页。
    }
  }

  @override
  Widget build(BuildContext context) {
    final focusRepository = ref.watch(focusRepositoryProvider);
    final nationalFocusRepository = ref.watch(nationalFocusRepositoryProvider);
    final profileRepository = ref.watch(profileRepositoryProvider);
    final lightingLogRepository = ref.watch(lightingLogRepositoryProvider);
    final overview = ref.watch(profileOverviewSourceProvider);
    _ensureSessionsSubscription(focusRepository);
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
        if (zoneId == null) {
          // 控制器重建或时区短暂归空时必须释放旧单订阅流引用，避免下次
          // 时区就绪后把已监听/已取消过的流再次交给 StreamBuilder。
          _monthStream.clear();
        }
        return StreamBuilder<List<NationalFocusCard>>(
          stream: _cards(overview),
          builder: (context, cardsSnapshot) => StreamBuilder<FocusMonthMetrics>(
            stream: zoneId == null
                ? null
                : _monthMetrics(focusRepository, zoneId, currentMonth),
            builder: (context, monthlySnapshot) => _buildContent(
              context,
              controller: controller,
              overview: overview,
              monthly: monthlySnapshot.data,
              monthlyLoading:
                  monthlySnapshot.connectionState == ConnectionState.waiting,
              monthlyFailed: monthlySnapshot.hasError,
              cards: cardsSnapshot.data,
              cardsLoading:
                  cardsSnapshot.connectionState == ConnectionState.waiting,
              cardsFailed: cardsSnapshot.hasError,
              sessions: _sessions,
              sessionsLoading: _sessionsLoading,
              sessionsFailed: _sessionsFailed,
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
      appointmentRecord: _appointmentRecord,
      onOpenFocusHistory: openFocusHistory,
      onOpenNationalFocusStats: openNationalFocusStats,
      onRetry: _retryProjection,
    );
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final split = viewportWidth >= PactaSpacing.navigationRailBreakpoint;
    final heatmap = Card(
      key: const ValueKey('data-heatmap-card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: PactaSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BoardHeatCalendarView(
              calendar: state,
              onShowMonth: controller.showMonth,
              onRetryProjection: _retryProjection,
              onSelectDay: (date) {
                controller.selectDay(date.day);
                if (!split) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    final target = _retrospectiveKey.currentContext;
                    if (target != null) {
                      unawaited(
                        Scrollable.ensureVisible(
                          target,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          alignment: 0.1,
                        ),
                      );
                    }
                  });
                }
              },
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
      anchorKey: _retrospectiveKey,
      calendar: state,
      cards: cards ?? const <NationalFocusCard>[],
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
    final Widget content = split
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: heatmap),
              const SizedBox(width: PactaSpacing.lg),
              Expanded(flex: 2, child: sideColumn),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heatmap,
              const SizedBox(height: PactaSpacing.md),
              retrospective,
              const SizedBox(height: PactaSpacing.md),
              trend,
            ],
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
        if (widget.startupAlerts != null) widget.startupAlerts!,
        kpiSection,
        const SizedBox(height: PactaSpacing.lg),
        content,
      ],
    );
  }

  Widget _buildTrend(List<FocusSession>? sessions, bool loading, bool failed) {
    if (failed) {
      return DataTrendPlaceholder(
        message: '暂时不能读取专注记录。',
        onRetry: _retryProjection,
      );
    }
    if (sessions == null) {
      return DataTrendPlaceholder(
        message: loading ? '正在读取专注记录…' : '暂时不能读取专注记录。',
        onRetry: loading ? null : _retryProjection,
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
