part of 'plan_page.dart';

extension _PlanPageBuild on _PlanPageState {
  Widget buildPlanPage(BuildContext context) {
    final taskRepository = ref.watch(taskRepositoryProvider);
    final scheduleRepository = ref.watch(scheduleRepositoryProvider);
    final profileRepository = ref.watch(profileRepositoryProvider);
    final focusRepository = ref.watch(focusRepositoryProvider);
    // 账号时区是页面唯一的显示来源：资料流更新（含另一台设备写入）后
    // 日历与目标卡立即按新时区重建；设备时区只在资料为空时提供固定 fallback。
    return FutureBuilder<String>(
      future: _fallbackDisplayTimeZoneId,
      builder: (context, fallbackSnapshot) => StreamBuilder<ProfileAccount>(
        stream: profileRepository.watchProfile(),
        builder: (context, profileSnapshot) {
          final displayTimeZoneId = profileSnapshot.hasData
              ? AccountTimeZones.effectiveId(
                  profileSnapshot.data!.displayTimeZoneId,
                )
              : (fallbackSnapshot.data ?? 'Etc/UTC');
          return StreamBuilder<List<Goal>>(
            stream: taskRepository.watchGoals(),
            initialData: const [],
            builder: (context, snapshot) {
              final goals = snapshot.data ?? const <Goal>[];
              // 页头始终从 16 起排，与其它目的地一致；日历页自己的左右
              // 内边距收到 12，360 宽下 7 列仍保有 ≥48×48 的命中区
              // （(360-24)/7 = 48）。头部不参与横向滑动。
              final width = MediaQuery.sizeOf(context).width;
              final gutter = PactaSpacing.gutterFor(width);
              // 日历在窄屏收到 12：360 宽下 7 列仍保有 ≥48 的命中区
              // （(360-24)/7 = 48），宽屏回到统一页边距。
              final calendarGutter = PactaSpacing.isWide(width)
                  ? gutter
                  : PactaSpacing.md;
              // 分页作用域铺满整个页面宽度：宽屏左右留白也能滚轮/快捷键切页。
              return PactaHorizontalPagerScope(
                pageCount: 2,
                currentPage: _pageOf(_view),
                onStepPage: _stepView,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 页头只在 960dp 阅读线内居中，正文与标题保持同一条左缘。
                    Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: PactaSpacing.maxContentWidth,
                        ),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            gutter,
                            PactaSpacing.lg,
                            gutter,
                            0,
                          ),
                          child: PactaPageHeader(
                            title: '计划',
                            trailing: SegmentedButton<_PlanView>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: _PlanView.goals,
                                  icon: Icon(Icons.flag_outlined),
                                  label: Text('目标'),
                                ),
                                ButtonSegment(
                                  value: _PlanView.calendar,
                                  icon: Icon(Icons.calendar_month_outlined),
                                  label: Text('日历'),
                                ),
                              ],
                              selected: {_view},
                              onSelectionChanged: (selection) =>
                                  _selectView(selection.first),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // 头部留在滑动区之外：分段控件与标题不随页面移动。
                    Expanded(
                      // 手势整层接管：鼠标、触控与触控板都能全窗宽跟手横滑。
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragStart: _onHorizontalDragStart,
                        onHorizontalDragUpdate: _onHorizontalDragUpdate,
                        onHorizontalDragCancel: _onHorizontalDragCancel,
                        onHorizontalDragEnd: _onHorizontalDragEnd,
                        // Listener 在识别器更深一层：同一帧先累计位移，
                        // 跟手更新随后才到，阈值与斜率判定因此都拿到完整位移。
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: _onPointerDown,
                          onPointerMove: _onPointerMove,
                          onPointerPanZoomStart: _onPointerPanZoomStart,
                          onPointerPanZoomUpdate: _onPointerPanZoomUpdate,
                          child: PageView.builder(
                            controller: _pageController,
                            // 拖动与吸附由本页接管：PageView 只做位置容器。
                            pageSnapping: false,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: 2,
                            onPageChanged: _onPageChanged,
                            itemBuilder: (context, page) => _PlanKeepAlive(
                              child: page == 0
                                  ? PactaPagerWheelCatcher(
                                      child: Align(
                                        alignment: Alignment.topCenter,
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth:
                                                PactaSpacing.maxContentWidth,
                                          ),
                                          // 整页只在这里订阅一次看板指标，再把
                                          // 结果分发给各目标卡；每卡一条订阅会
                                          // 让一次专注事件重算 N 遍。
                                          child: StreamBuilder<FocusDashboardMetrics>(
                                            stream: _dashboardMetrics(
                                              focusRepository,
                                              displayTimeZoneId,
                                            ),
                                            builder: (context, metrics) => ListView(
                                              // 列表可滚到悬浮胶囊上方：顶部间距
                                              // 由 PactaPageHeader.bottomGap 承担，
                                              // 底部留白由 pageInsets 统一兜底。
                                              padding: PactaSpacing.pageInsets(
                                                context,
                                                top: 0,
                                              ),
                                              children: _buildGoals(
                                                context,
                                                taskRepository,
                                                goals,
                                                displayTimeZoneId,
                                                metrics
                                                    .data
                                                    ?.focusProgressSecondsByTask,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    )
                                  // 宽屏下日历不跟着铺满 960：格宽过大时日期反而
                                  // 更难扫读，内容收在 720 以内并居中。
                                  : PactaPagerWheelCatcher(
                                      child: Align(
                                        alignment: Alignment.topCenter,
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 720,
                                          ),
                                          child: ListView(
                                            // 日历同样补一档底栏留白，最后一行
                                            // 日期详情不被胶囊遮住；顶部由页头
                                            // bottomGap 承担。
                                            padding: EdgeInsets.fromLTRB(
                                              calendarGutter,
                                              0,
                                              calendarGutter,
                                              PactaSpacing.scrollBottomPadding(
                                                context,
                                              ),
                                            ),
                                            children: [
                                              if (widget.startupAlerts != null)
                                                widget.startupAlerts!,
                                              _buildCalendar(
                                                context,
                                                taskRepository,
                                                scheduleRepository,
                                                goals,
                                                displayTimeZoneId,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// 目标页与日历页常驻：切页只移动 PageView，不销毁 State、重订阅数据源
/// 或重新显示加载指示器；日历选中日期与滚动位置也随之保留。
class _PlanKeepAlive extends StatefulWidget {
  const _PlanKeepAlive({required this.child});

  final Widget child;

  @override
  State<_PlanKeepAlive> createState() => _PlanKeepAliveState();
}

class _PlanKeepAliveState extends State<_PlanKeepAlive>
    with AutomaticKeepAliveClientMixin<_PlanKeepAlive> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
