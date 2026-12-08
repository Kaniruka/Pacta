part of 'national_focus_tree_page.dart';

extension _NationalFocusTreeSnapshotSection on _NationalFocusTreePageState {
  Stream<_NationalFocusTreeSnapshot> get _treeSnapshotStream =>
      _treeSnapshotStreamCache ??= _buildTreeSnapshotStream();

  Stream<_NationalFocusTreeSnapshot> _buildTreeSnapshotStream() {
    _subscribeTree();
    // 广播流不重放：先把最近一份快照补给新的订阅者，再转发后续更新。
    // 否则 StreamBuilder 刚挂载、首个事件已经发出时会白屏到下一次写库。
    return Stream<_NationalFocusTreeSnapshot>.multi((controller) {
      final latest = _latestSnapshot;
      if (latest != null) controller.add(latest);
      final subscription = _treeController.stream.listen(
        controller.add,
        onError: controller.addError,
        onDone: controller.close,
      );
      controller.onCancel = subscription.cancel;
    });
  }

  void _subscribeTree() {
    _cardSubscription ??= widget.repository.watchTreeCards().listen((cards) {
      _treeCards = cards;
      _cardsReady = true;
      _emitTreeSnapshot();
    }, onError: _emitTreeError);
    _librarySubscription ??= widget.repository.watchLibraryCards().listen((
      cards,
    ) {
      _libraryCards = cards;
      _emitTreeSnapshot();
    }, onError: _emitTreeError);
    _groupSubscription ??= widget.repository.watchTreeGroups().listen((groups) {
      _treeGroups = groups;
      _groupsReady = true;
      _emitTreeSnapshot();
    }, onError: _emitTreeError);
  }

  void _resubscribeTree() {
    _treeSnapshotStreamCache = null;
    unawaited(_cardSubscription?.cancel());
    unawaited(_groupSubscription?.cancel());
    unawaited(_librarySubscription?.cancel());
    _cardSubscription = null;
    _groupSubscription = null;
    _librarySubscription = null;
    _cardsReady = false;
    _groupsReady = false;
    _treeCards = const [];
    _treeGroups = const [];
    _libraryCards = const [];
    _treeStreamError = null;
    _cachedStructure = null;
    _latestSnapshot = null;
    _subscribeTree();
  }

  void _emitTreeError(Object error, StackTrace stackTrace) {
    _treeStreamError = error;
    if (!_treeController.isClosed) {
      _treeController.addError(error, stackTrace);
    }
  }

  void _emitTreeSnapshot() {
    if (_treeStreamError != null) return;
    if (!_cardsReady || !_groupsReady) return;
    final snapshot = _NationalFocusTreeSnapshot(
      cards: _treeCards,
      groups: _treeGroups,
      structure: _structure(),
    );
    _latestSnapshot = snapshot;
    if (!_treeController.isClosed) _treeController.add(snapshot);
  }

  /// 结构索引只在卡片或组真正变化时重建：画布每次 setState 都会重排，
  /// 但索引本身是纯推导，没必要跟着每帧重算。
  NationalFocusTreeStructure _structure() {
    final key = Object.hash(
      Object.hashAll([
        for (final card in _treeCards)
          Object.hash(
            card.id,
            card.state,
            card.name,
            card.iconKey,
            card.groupId,
            card.parentId,
            card.parentGroupId,
            card.isInTree,
            card.updatedAt,
          ),
      ]),
      Object.hashAll([
        for (final card in _libraryCards)
          Object.hash(card.id, card.state, card.name, card.updatedAt),
      ]),
      Object.hashAll([
        for (final group in _treeGroups)
          Object.hash(
            group.id,
            group.name,
            group.iconKey,
            group.parentCardId,
            group.parentGroupId,
            group.allowedFailures,
            group.updatedAt,
          ),
      ]),
    );
    if (_cachedStructure == null || key != _cachedStructureKey) {
      _cachedStructure = NationalFocusTreeStructure(
        cards: _treeCards,
        groups: _treeGroups,
        libraryCards: _libraryCards,
      );
      _cachedStructureKey = key;
    }
    return _cachedStructure!;
  }
}
