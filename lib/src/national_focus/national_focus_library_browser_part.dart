part of 'national_focus_library_page.dart';

class NationalFocusCardLibraryPage extends StatefulWidget {
  const NationalFocusCardLibraryPage({
    super.key,
    required this.repository,
    this.selectCreatedCard = false,
    this.displayTimeZoneId,
    this.scheduleRepository,
    this.scheduleGoals = const [],
  });

  final NationalFocusRepository repository;
  final bool selectCreatedCard;
  final String? displayTimeZoneId;

  /// 日程仓储；为空时卡片详情页不显示「点亮计划」区。
  final ScheduleRepository? scheduleRepository;

  /// 新建点亮计划时的任务来源。
  final List<Goal> scheduleGoals;

  @override
  State<NationalFocusCardLibraryPage> createState() =>
      _NationalFocusCardLibraryPageState();
}

class _NationalFocusCardLibraryPageState
    extends State<NationalFocusCardLibraryPage>
    with SingleTickerProviderStateMixin {
  static const _pageTransition = Duration(milliseconds: 240);

  /// 页签与分页共用一套索引：点按 TabBar、横拖、触控板、滚轮与快捷键都落
  /// 到这里，指示条与页面永远指向同一页。
  late final TabController _tabController = TabController(
    length: 2,
    vsync: this,
  );
  late final PageController _pageController = PageController();

  int _activeIndex = 0;
  int? _animatingToIndex;
  bool _animatingTab = false;

  @override
  void dispose() {
    _tabController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  /// 程序化切页期间以目标页为准：跨页途中不能被中途页改写高亮。
  int get _settledIndex => _animatingTab && _animatingToIndex != null
      ? _animatingToIndex!
      : _activeIndex;

  void _selectTab(int index) {
    final int target = index.clamp(0, 1);
    if (_activeIndex != target) setState(() => _activeIndex = target);
    if (_tabController.index != target && !_tabController.indexIsChanging) {
      _tabController.animateTo(target);
    }
    final PageController controller = _pageController;
    if (!controller.hasClients) return;
    final double targetPage = target.toDouble();
    final double current = controller.page ?? targetPage;
    if ((current - targetPage).abs() < 0.001) return;
    _animatingToIndex = target;
    _animatingTab = true;
    unawaited(
      controller
          .animateToPage(
            target,
            duration: _pageTransition,
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            if (!mounted || _animatingToIndex != target) return;
            _animatingToIndex = null;
            _animatingTab = false;
          }),
    );
  }

  /// 滚轮/快捷键的一步切页：两端钳位，不循环。
  void _stepTab(int step) {
    final int next = (_settledIndex + step).clamp(0, 1);
    if (next == _settledIndex) return;
    _selectTab(next);
  }

  void _onPageChanged(int index) {
    if (_animatingTab) return;
    if (_activeIndex != index) setState(() => _activeIndex = index);
    if (_tabController.index != index && !_tabController.indexIsChanging) {
      _tabController.index = index;
    }
  }

  /// 拖动中让指示条 1:1 跟手：TabBar 的位置就是 index + offset。
  bool _syncIndicator(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final ScrollMetrics metrics = notification.metrics;
    if (metrics is! PageMetrics) return false;
    final double? page = metrics.page;
    if (page == null) return false;
    // TabController 自己在做页签切换动画时 offset 不可写。
    if (_tabController.indexIsChanging) return false;
    _tabController.offset = (page - _tabController.index).clamp(-1.0, 1.0);
    return false;
  }

  Future<void> _createCard(BuildContext context) async {
    final created = await Navigator.of(context).push<NationalFocusCard>(
      MaterialPageRoute<NationalFocusCard>(
        builder: (_) => NationalFocusCardEditorPage(
          repository: widget.repository,
          displayTimeZoneId: widget.displayTimeZoneId,
        ),
      ),
    );
    if (created != null && context.mounted && widget.selectCreatedCard) {
      Navigator.of(context).pop(created);
    }
  }

  Future<void> _deleteCard(NationalFocusCard card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除国策卡？'),
        content: const Text('失败历史快照引用的卡片会移入已删除列表，可恢复到卡片库；没有失败快照引用的卡片会永久删除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: pactaDestructiveFilledButtonStyle(context),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final result = await widget.repository.deleteCard(card.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result == NationalFocusCardDeletion.softDeleted
                ? '历史快照引用这张卡；已移入已删除列表，可恢复。'
                : '没有失败快照引用；已永久删除这张卡。',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(formatUserError(error))));
    }
  }

  Future<void> _restoreCard(NationalFocusCard card) async {
    try {
      await widget.repository.restoreDeletedCard(card.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已恢复到卡片库；树位置和点亮状态需要重新选择。')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(formatUserError(error))));
    }
  }

  @override
  Widget build(BuildContext context) =>
      PactaSurfaces.wrapIfMissing(context, Builder(builder: _buildPage));

  Widget _buildPage(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const PactaBackButton(),
      title: const Text('国策卡片库'),
      // 新建入口放在 AppBar，不再用浮层 FAB：卡片的主操作也在右下角，
      // 悬浮按钮会在滚动中途把它盖住。
      actions: _settledIndex == 0
          ? [
              IconButton(
                key: const ValueKey('national-focus-library-create'),
                tooltip: '新建国策卡',
                onPressed: () => _createCard(context),
                icon: const Icon(Icons.add),
              ),
            ]
          : null,
      bottom: TabBar(
        controller: _tabController,
        onTap: _selectTab,
        tabs: const [
          Tab(text: '卡片库'),
          Tab(text: '已删除'),
        ],
      ),
    ),
    // 分页作用域铺满整窗：横拖、触控板、Shift+滚轮与快捷键共用一套页签。
    body: PactaHorizontalPagerScope(
      pageCount: 2,
      currentPage: _settledIndex,
      onStepPage: _stepTab,
      child: ScrollConfiguration(
        // 桌面按住鼠标横拖也能切页；触控板与触控笔同权。
        behavior: const PactaScrollBehavior(),
        child: NotificationListener<ScrollNotification>(
          onNotification: _syncIndicator,
          child: PageView(
            key: const ValueKey('national-focus-library-pager'),
            controller: _pageController,
            // 吸附由 PactaPageScrollPhysics 承担，宽屏慢拖也翻页。
            pageSnapping: false,
            physics: const PactaPageScrollPhysics(),
            onPageChanged: _onPageChanged,
            children: [
              PactaPagerWheelCatcher(
                child: _LibraryCardList(
                  repository: widget.repository,
                  onPlace: (card) => Navigator.of(context).pop(card),
                  onDelete: _deleteCard,
                  displayTimeZoneId: widget.displayTimeZoneId,
                  scheduleRepository: widget.scheduleRepository,
                  scheduleGoals: widget.scheduleGoals,
                ),
              ),
              PactaPagerWheelCatcher(
                child: _DeletedNationalFocusCardList(
                  repository: widget.repository,
                  onRestore: _restoreCard,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _LibraryCardList extends StatelessWidget {
  const _LibraryCardList({
    required this.repository,
    required this.onPlace,
    required this.onDelete,
    this.displayTimeZoneId,
    this.scheduleRepository,
    this.scheduleGoals = const [],
  });

  final NationalFocusRepository repository;
  final ValueChanged<NationalFocusCard> onPlace;
  final ValueChanged<NationalFocusCard> onDelete;
  final String? displayTimeZoneId;
  final ScheduleRepository? scheduleRepository;
  final List<Goal> scheduleGoals;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<NationalFocusCard>>(
    stream: repository.watchLibraryCards(),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return NationalFocusTreeMessage(
          icon: Icons.error_outline,
          title: '无法读取卡片库',
          message: formatUserError(snapshot.error!),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final cards = snapshot.data!;
      if (cards.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: NationalFocusTreeMessage(
              icon: Icons.library_books_outlined,
              title: '卡片库还是空的',
              message: '新建国策卡，再放入国策树。',
            ),
          ),
        );
      }
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView.separated(
            // 新建入口已在 AppBar：列表只需普通页底距 + 手势条安全区，
            // 不再为浮层 FAB 预留一截空白。
            padding: PactaSpacing.pageInsets(
              context,
              bottom: PactaSpacing.xl + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: cards.length,
            separatorBuilder: (_, _) => const SizedBox(height: PactaSpacing.md),
            itemBuilder: (context, index) => _LibraryCard(
              card: cards[index],
              onDetails: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NationalFocusCardDetailPage(
                    repository: repository,
                    card: cards[index],
                    lightBlocked: false,
                    cascadeSourceLabel: null,
                    displayTimeZoneId: displayTimeZoneId,
                    scheduleRepository: scheduleRepository,
                    scheduleGoals: scheduleGoals,
                  ),
                ),
              ),
              onPlace: () => onPlace(cards[index]),
              onDelete: () => onDelete(cards[index]),
            ),
          ),
        ),
      );
    },
  );
}

class _DeletedNationalFocusCardList extends StatelessWidget {
  const _DeletedNationalFocusCardList({
    required this.repository,
    required this.onRestore,
  });

  final NationalFocusRepository repository;
  final ValueChanged<NationalFocusCard> onRestore;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<NationalFocusCard>>(
    stream: repository.watchDeletedCards(),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return NationalFocusTreeMessage(
          icon: Icons.error_outline,
          title: '无法读取已删除卡片',
          message: formatUserError(snapshot.error!),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final cards = snapshot.data!;
      if (cards.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: NationalFocusTreeMessage(
              icon: Icons.delete_outline,
              title: '没有可恢复的卡片',
              message: '有失败历史快照引用的卡片会保留在这里，可恢复到卡片库。',
            ),
          ),
        );
      }
      final theme = Theme.of(context);
      final insets = PactaSpacing.pageInsets(context);
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 恢复说明只在列表上方固定出现一次：它是这一页的共同前提，
              // 不应在每张卡片里重复，也不随列表滚走。
              Padding(
                padding: EdgeInsets.fromLTRB(
                  insets.left,
                  insets.top,
                  insets.right,
                  PactaSpacing.sm,
                ),
                child: Text(
                  '恢复后会回到卡片库；树位置和点亮状态需要重新选择。',
                  key: const ValueKey('national-focus-deleted-note'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  key: const ValueKey('national-focus-deleted-list'),
                  // 已删除页没有新建入口，列表底距使用普通页底距；手势条
                  // 安全区仍计入，最后一张卡可以完整滚进视口。顶部页内距由
                  // 上方固定说明承担，列表从说明下方直接开始。
                  padding: insets.copyWith(
                    top: 0,
                    bottom:
                        insets.bottom + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: cards.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: PactaSpacing.md),
                  itemBuilder: (context, index) => _DeletedLibraryCard(
                    card: cards[index],
                    onRestore: () => onRestore(cards[index]),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
